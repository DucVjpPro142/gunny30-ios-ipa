import Foundation
import Darwin

final class PakArchive {
    static let shared = PakArchive()

    private struct Entry {
        let offset: UInt64
        let length: UInt64
    }

    private var mappedPtr: UnsafeMutableRawPointer?
    private var mappedSize: Int = 0
    private var index: [String: Entry] = [:]

    private(set) var isLoaded: Bool = false
    private(set) var fileSizeMB: Double = 0
    var entryCount: Int { index.count }

    private static let armLeadRegex = try! NSRegularExpression(pattern: "^[sb]+", options: [])
    private static let armTailRegex = try! NSRegularExpression(pattern: "\\d+$", options: [])

    private init() {
        loadFromBundle()
    }

    deinit {
        if let ptr = mappedPtr, mappedSize > 0 {
            munmap(ptr, mappedSize)
        }
    }

    private func loadFromBundle() {
        guard let path = Bundle.main.path(forResource: "GameAssets", ofType: "pak") else { return }
        let fd = open(path, O_RDONLY)
        guard fd >= 0 else { return }
        defer { close(fd) }

        var st = stat()
        guard fstat(fd, &st) == 0, st.st_size > 16 else { return }
        let size = Int(st.st_size)

        guard let raw = mmap(nil, size, PROT_READ, MAP_PRIVATE, fd, 0), raw != MAP_FAILED else { return }
        let bytes = raw.assumingMemoryBound(to: UInt8.self)

        // Header: "GPAK" (4) + version UInt32 LE (4) + indexLen UInt64 LE (8)
        guard bytes[0] == 0x47, bytes[1] == 0x50, bytes[2] == 0x41, bytes[3] == 0x4B else {
            munmap(raw, size)
            return
        }
        let version = readUInt32LE(bytes, at: 4)
        let indexLen = readUInt64LE(bytes, at: 8)
        guard version == 1, indexLen > 0, Int(indexLen) <= size - 16 else {
            munmap(raw, size)
            return
        }

        let jsonData = Data(bytes: raw.advanced(by: 16), count: Int(indexLen))
        guard let parsed = try? JSONSerialization.jsonObject(with: jsonData) as? [String: [Any]] else {
            munmap(raw, size)
            return
        }

        let dataStart = 16 + indexLen
        var map: [String: Entry] = [:]
        map.reserveCapacity(parsed.count)
        for (key, pair) in parsed where pair.count >= 2 {
            guard let offNum = pair[0] as? NSNumber, let lenNum = pair[1] as? NSNumber else { continue }
            let off = offNum.uint64Value
            let len = lenNum.uint64Value
            if off >= dataStart, off <= UInt64(size), len <= UInt64(size) - off {
                map[key.lowercased()] = Entry(offset: off, length: len)
            }
        }

        mappedPtr = raw
        mappedSize = size
        index = map
        fileSizeMB = Double(size) / (1024.0 * 1024.0)
        isLoaded = !map.isEmpty
    }

    private func readUInt32LE(_ ptr: UnsafePointer<UInt8>, at i: Int) -> UInt32 {
        UInt32(ptr[i]) | (UInt32(ptr[i + 1]) << 8) | (UInt32(ptr[i + 2]) << 16) | (UInt32(ptr[i + 3]) << 24)
    }

    private func readUInt64LE(_ ptr: UnsafePointer<UInt8>, at i: Int) -> UInt64 {
        var val: UInt64 = 0
        for shift in 0..<8 {
            val |= UInt64(ptr[i + shift]) << UInt64(shift * 8)
        }
        return val
    }

    private func lookup(_ key: String) -> (path: String, data: Data)? {
        guard let ptr = mappedPtr, let entry = index[key] else { return nil }
        let data = Data(bytes: ptr.advanced(by: Int(entry.offset)), count: Int(entry.length))
        return (key, data)
    }

    func contains(_ rawPath: String) -> Bool {
        let norm = normalize(rawPath)
        return index[norm] != nil
    }

    func resolve(_ rawPath: String) -> (path: String, data: Data)? {
        let norm = normalize(rawPath)
        guard !norm.isEmpty else { return nil }

        if let hit = lookup(norm) { return hit }

        if norm.hasPrefix("cdn.ashx/") {
            let rel = String(norm.dropFirst("cdn.ashx/".count))
            if let hit = lookup("resource/v1.1/" + rel) { return hit }
            if let hit = lookup(rel) { return hit }
            if let fb = resolveCdnFallback(rel) { return fb }
        } else if norm.hasPrefix("resource/v1.1/") {
            let rel = String(norm.dropFirst("resource/v1.1/".count))
            if let fb = resolveCdnFallback(rel) { return fb }
        } else if norm.hasPrefix("flash-native-32/") {
            let rel = String(norm.dropFirst("flash-native-32/".count))
            let mapped = map32FpsName(rel)
            if let hit = lookup("flash_native/" + mapped) { return hit }
            if let hit = lookup("flash_native/" + rel) { return hit }
            if let hit = lookup("flash/" + rel) { return hit }
        } else if norm.hasPrefix("flash-native/") {
            let rel = String(norm.dropFirst("flash-native/".count))
            if let hit = lookup("flash_native/" + rel) { return hit }
            if let hit = lookup("flash/" + rel) { return hit }
        } else if norm.hasPrefix("request/"), norm.hasSuffix(".xml") {
            let fileName = (norm as NSString).lastPathComponent
            if let hit = lookup("request/" + fileName) { return hit }
        }
        return nil
    }

    private func map32FpsName(_ rel: String) -> String {
        switch rel {
        case "loading.swf": return "loading_32fps.swf"
        case "ddt_loading.swf": return "ddt_loading_32fps.swf"
        case "config.xml": return "config_32fps.xml"
        default: return rel
        }
    }

    private func resolveCdnFallback(_ rel: String) -> (path: String, data: Data)? {
        let fileName = (rel as NSString).lastPathComponent

        // Weapon enhancement fallback (matches Tank.Flash/cdn.ashx)
        if rel.hasPrefix("image/arm/"), rel.hasSuffix(".png") {
            let parts = rel.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
            if parts.count >= 4 {
                let rawPic = parts[2]
                let tail = parts.dropFirst(3).joined(separator: "/")
                if fileName == "icon.png", let own = lookup("resource/v1.1/image/arm/\(rawPic)/00.png") {
                    return own
                }
                let r1 = NSRange(location: 0, length: rawPic.utf16.count)
                var stripped = Self.armLeadRegex.stringByReplacingMatches(in: rawPic, range: r1, withTemplate: "")
                let r2 = NSRange(location: 0, length: stripped.utf16.count)
                stripped = Self.armTailRegex.stringByReplacingMatches(in: stripped, range: r2, withTemplate: "")
                for cand in [stripped, "s" + stripped, "dart", "brick"] where !cand.isEmpty {
                    if let hit = lookup("resource/v1.1/image/arm/\(cand)/\(tail)") {
                        return hit
                    }
                }
            }
        }

        // Dungeon stage splash fallback
        if rel.hasPrefix("image/map/"), fileName.hasPrefix("show"),
           (rel.hasSuffix(".jpg") || rel.hasSuffix(".png")) {
            let dir = (rel as NSString).deletingLastPathComponent
            let candidates = [
                "\(dir)/show1.jpg",
                "\(dir)/show.jpg",
                "image/map/1/show2.jpg",
                "image/map/1/show1.jpg",
                "image/map/10000/show1.jpg"
            ]
            for c in candidates {
                if let hit = lookup("resource/v1.1/" + c) { return hit }
            }
        }
        return nil
    }

    private func normalize(_ raw: String) -> String {
        var s = raw
        if let qIdx = s.firstIndex(of: "?") { s = String(s[..<qIdx]) }
        if let decoded = s.removingPercentEncoding { s = decoded }
        s = s.replacingOccurrences(of: "\\", with: "/")
        while s.hasPrefix("/") { s.removeFirst() }
        return s.lowercased()
    }

    func mimeType(for path: String) -> String {
        let ext = (path as NSString).pathExtension.lowercased()
        switch ext {
        case "wasm": return "application/wasm"
        case "js": return "application/javascript; charset=utf-8"
        case "swf": return "application/x-shockwave-flash"
        case "xml": return "application/xml; charset=utf-8"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "mp3": return "audio/mpeg"
        case "ogg": return "audio/ogg"
        case "wav": return "audio/wav"
        case "css": return "text/css; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "html", "htm": return "text/html; charset=utf-8"
        case "ttf": return "font/ttf"
        case "ui", "txt": return "text/plain; charset=utf-8"
        default: return "application/octet-stream"
        }
    }
}
