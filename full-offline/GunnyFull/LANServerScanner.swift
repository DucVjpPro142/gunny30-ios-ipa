import Foundation
import Darwin

struct DiscoveredServer: Equatable {
    let name: String
    let ip: String
    let port: Int
    let invite: String
    let hostKey: String

    var urlString: String {
        "http://\(ip):\(port)"
    }
}

final class LANServerScanner {
    static let discoveryPort: UInt16 = 19083
    private static let probePayload = Data("GUNNY30_DISCOVER".utf8)

    func discover(timeout: TimeInterval = 1.5, completion: @escaping ([DiscoveredServer]) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let results = self.scanSync(timeout: timeout)
            DispatchQueue.main.async {
                completion(results)
            }
        }
    }

    private func scanSync(timeout: TimeInterval) -> [DiscoveredServer] {
        let sock = Darwin.socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard sock >= 0 else { return [] }
        defer { Darwin.close(sock) }

        var yes: Int32 = 1
        setsockopt(sock, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))
        let flags = fcntl(sock, F_GETFL, 0)
        if flags >= 0 {
            _ = fcntl(sock, F_SETFL, flags | O_NONBLOCK)
        }

        var bindAddr = sockaddr_in()
        bindAddr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        bindAddr.sin_family = sa_family_t(AF_INET)
        bindAddr.sin_port = 0
        bindAddr.sin_addr.s_addr = INADDR_ANY
        withUnsafePointer(to: &bindAddr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                _ = Darwin.bind(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        let targets = buildProbeTargets()
        for ipHostOrder in targets {
            sendProbe(sock: sock, ipv4HostOrder: ipHostOrder)
        }

        var found: [String: DiscoveredServer] = [:]
        let deadline = Date().addingTimeInterval(timeout)
        var buf = [UInt8](repeating: 0, count: 4096)

        while Date() < deadline {
            let remainMs = max(10, Int32(deadline.timeIntervalSinceNow * 1000))
            var pfd = pollfd(fd: sock, events: Int16(POLLIN), revents: 0)
            let ready = Darwin.poll(&pfd, 1, min(remainMs, 150))
            if ready <= 0 { continue }

            while true {
                var sender = sockaddr_in()
                var senderLen = socklen_t(MemoryLayout<sockaddr_in>.size)
                let n = withUnsafeMutablePointer(to: &sender) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                        Darwin.recvfrom(sock, &buf, buf.count, 0, saPtr, &senderLen)
                    }
                }
                if n <= 0 { break }
                let data = Data(buf[0..<n])
                let senderIp = String(cString: inet_ntoa(sender.sin_addr))
                if let srv = parseReply(data, fallbackIp: senderIp) {
                    found["\(srv.ip):\(srv.port)"] = srv
                }
            }
        }

        return found.values.sorted { $0.ip < $1.ip }
    }

    private func sendProbe(sock: Int32, ipv4HostOrder: UInt32) {
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = Self.discoveryPort.bigEndian
        addr.sin_addr.s_addr = ipv4HostOrder.bigEndian

        Self.probePayload.withUnsafeBytes { raw in
            guard let ptr = raw.baseAddress else { return }
            withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                    _ = Darwin.sendto(sock, ptr, Self.probePayload.count, 0, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
    }

    private func buildProbeTargets() -> [UInt32] {
        var targets: [UInt32] = [0xFFFFFFFF] // 255.255.255.255
        var seen = Set<UInt32>(targets)

        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return targets }
        defer { freeifaddrs(first) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            defer { ptr = cur.pointee.ifa_next }
            let flags = Int32(cur.pointee.ifa_flags)
            guard (flags & IFF_UP) != 0, (flags & IFF_LOOPBACK) == 0,
                  let sa = cur.pointee.ifa_addr, sa.pointee.sa_family == UInt8(AF_INET) else { continue }

            let ipAddr = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                UInt32(bigEndian: $0.pointee.sin_addr.s_addr)
            }
            guard isPrivateLAN(ipAddr) else { continue }

            if let nm = cur.pointee.ifa_netmask, nm.pointee.sa_family == UInt8(AF_INET) {
                let mask = nm.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                    UInt32(bigEndian: $0.pointee.sin_addr.s_addr)
                }
                let bcast = (ipAddr & mask) | (~mask)
                if seen.insert(bcast).inserted { targets.append(bcast) }
            }

            // Sweep active /24 subnet (critical for iPhone Personal Hotspot bridge100)
            let prefix24 = ipAddr & 0xFFFFFF00
            for host in UInt32(1)...UInt32(254) {
                let cand = prefix24 | host
                if cand != ipAddr, seen.insert(cand).inserted {
                    targets.append(cand)
                }
            }
        }
        return targets
    }

    private func isPrivateLAN(_ ip: UInt32) -> Bool {
        let a = (ip >> 24) & 0xFF
        let b = (ip >> 16) & 0xFF
        return a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168)
    }

    private func parseReply(_ data: Data, fallbackIp: String) -> DiscoveredServer? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (obj["ok"] as? Bool) == true else { return nil }
        let ip = (obj["ip"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? fallbackIp
        let port = obj["port"] as? Int ?? 19082
        let name = (obj["name"] as? String) ?? "Gunny 3.0 PC Server"
        let invite = (obj["invite"] as? String) ?? ""
        let hostKey = (obj["host_key"] as? String) ?? ""
        return DiscoveredServer(name: name, ip: ip, port: port, invite: invite, hostKey: hostKey)
    }
}
