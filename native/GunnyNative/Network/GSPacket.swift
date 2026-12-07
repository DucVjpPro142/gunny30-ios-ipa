import Foundation
import Compression

struct GSPacketIn {
    static let headerSize = 20
    static let headerMagic: Int16 = 29099

    private(set) var bytes: [UInt8]
    var position: Int = 20

    let length: Int
    let checksum: Int16
    let code: Int16
    let clientId: Int32
    let extend1: Int32
    let extend2: Int32

    init?(decryptedData: Data) {
        guard decryptedData.count >= Self.headerSize else { return nil }
        let raw = [UInt8](decryptedData)
        let magic = Int16(bitPattern: (UInt16(raw[0]) << 8) | UInt16(raw[1]))
        guard magic == Self.headerMagic else { return nil }

        self.bytes = raw
        self.length = Int((UInt16(raw[2]) << 8) | UInt16(raw[3]))
        self.checksum = Int16(bitPattern: (UInt16(raw[4]) << 8) | UInt16(raw[5]))
        self.code = Int16(bitPattern: (UInt16(raw[6]) << 8) | UInt16(raw[7]))
        self.clientId = Self.decodeInt32(raw, at: 8)
        self.extend1 = Self.decodeInt32(raw, at: 12)
        self.extend2 = Self.decodeInt32(raw, at: 16)

        var sum = 119
        for i in 6..<raw.count {
            sum += Int(raw[i])
        }
        let expected = Int16(sum & 0x7F7F)
        guard expected == self.checksum else { return nil }
    }

    var bytesAvailable: Int {
        max(0, bytes.count - position)
    }

    mutating func readBoolean() -> Bool {
        readUInt8() != 0
    }

    mutating func readByte() -> Int8 {
        Int8(bitPattern: readUInt8())
    }

    mutating func readUInt8() -> UInt8 {
        guard position < bytes.count else { return 0 }
        let v = bytes[position]
        position += 1
        return v
    }

    mutating func readShort() -> Int16 {
        guard position + 2 <= bytes.count else { position = bytes.count; return 0 }
        let hi = UInt16(bytes[position])
        let lo = UInt16(bytes[position + 1])
        position += 2
        return Int16(bitPattern: (hi << 8) | lo)
    }

    mutating func readUInt16() -> UInt16 {
        UInt16(bitPattern: readShort())
    }

    mutating func readInt() -> Int32 {
        guard position + 4 <= bytes.count else { position = bytes.count; return 0 }
        let v = Self.decodeInt32(bytes, at: position)
        position += 4
        return v
    }

    mutating func readUTF() -> String {
        let len = Int(readUInt16())
        guard len > 0, position + len <= bytes.count else {
            if len > 0 { position = min(bytes.count, position + len) }
            return ""
        }
        let slice = bytes[position..<(position + len)]
        position += len
        return String(decoding: slice, as: UTF8.self)
    }

    mutating func readDateString() -> String {
        let y = Int(readShort())
        let m = Int(readUInt8())
        let d = Int(readUInt8())
        let hh = Int(readUInt8())
        let mm = Int(readUInt8())
        let ss = Int(readUInt8())
        return String(format: "%04d-%02d-%02d %02d:%02d:%02d", y, m, d, hh, mm, ss)
    }

    mutating func skipDate() {
        _ = readDateString()
    }

    mutating func decompressBody() {
        guard bytes.count > Self.headerSize else { return }
        let compressed = Array(bytes[Self.headerSize..<bytes.count])
        // Zlib header (2 bytes) + raw deflate stream
        let dropHeader = compressed.count > 2 ? Array(compressed.dropFirst(2)) : compressed
        var dstCapacity = max(8192, dropHeader.count * 8)
        for _ in 0..<4 {
            var dst = [UInt8](repeating: 0, count: dstCapacity)
            let written = dropHeader.withUnsafeBytes { srcPtr -> Int in
                guard let base = srcPtr.baseAddress else { return 0 }
                return compression_decode_buffer(&dst, dstCapacity, base.assumingMemoryBound(to: UInt8.self), dropHeader.count, nil, COMPRESSION_ZLIB)
            }
            if written > 0 && written < dstCapacity {
                bytes = Array(bytes.prefix(Self.headerSize)) + dst.prefix(written)
                position = Self.headerSize
                return
            }
            dstCapacity *= 4
        }
    }

    private static func decodeInt32(_ arr: [UInt8], at idx: Int) -> Int32 {
        let b0 = UInt32(arr[idx]) << 24
        let b1 = UInt32(arr[idx + 1]) << 16
        let b2 = UInt32(arr[idx + 2]) << 8
        let b3 = UInt32(arr[idx + 3])
        return Int32(bitPattern: b0 | b1 | b2 | b3)
    }
}

struct GSPacketOut {
    private var buf: [UInt8] = []

    init(code: Int16, clientId: Int32 = 0, extend1: Int32 = 0, extend2: Int32 = 0) {
        buf.reserveCapacity(64)
        writeShort(GSPacketIn.headerMagic)
        writeShort(0) // length placeholder
        writeShort(0) // checksum placeholder
        writeShort(code)
        writeInt(clientId)
        writeInt(extend1)
        writeInt(extend2)
    }

    mutating func writeBoolean(_ v: Bool) {
        buf.append(v ? 1 : 0)
    }

    mutating func writeByte(_ v: Int) {
        buf.append(UInt8(truncatingIfNeeded: v))
    }

    mutating func writeShort(_ v: Int16) {
        let u = UInt16(bitPattern: v)
        buf.append(UInt8((u >> 8) & 0xFF))
        buf.append(UInt8(u & 0xFF))
    }

    mutating func writeUInt16(_ v: UInt16) {
        buf.append(UInt8((v >> 8) & 0xFF))
        buf.append(UInt8(v & 0xFF))
    }

    mutating func writeInt(_ v: Int32) {
        let u = UInt32(bitPattern: v)
        buf.append(UInt8((u >> 24) & 0xFF))
        buf.append(UInt8((u >> 16) & 0xFF))
        buf.append(UInt8((u >> 8) & 0xFF))
        buf.append(UInt8(u & 0xFF))
    }

    mutating func writeUTF(_ s: String) {
        let utf8 = Array(s.utf8)
        let len = min(65535, utf8.count)
        writeUInt16(UInt16(len))
        buf.append(contentsOf: utf8.prefix(len))
    }

    mutating func writeRawBytes(_ data: Data) {
        buf.append(contentsOf: data)
    }

    func pack() -> Data {
        var copy = buf
        let totalLen = UInt16(copy.count)
        copy[2] = UInt8((totalLen >> 8) & 0xFF)
        copy[3] = UInt8(totalLen & 0xFF)
        var sum = 119
        if copy.count > 6 {
            for i in 6..<copy.count {
                sum += Int(copy[i])
            }
        }
        let csum = UInt16(sum & 0x7F7F)
        copy[4] = UInt8((csum >> 8) & 0xFF)
        copy[5] = UInt8(csum & 0xFF)
        return Data(copy)
    }
}
