import Foundation
import Darwin

struct ServerLaunchConfig {
    var remoteOrigin: URL?
    var inviteToken: String = ""
    var hostKey: String = ""
    var username: String = ""
    var loginKey: String = ""
    var dprMode: Double = 3.0
    var targetFPS: Int = 32
    var aspectMode: String = "5:3"
}

final class LocalAssetServer {
    static let shared = LocalAssetServer()

    private let lock = NSLock()
    private var config = ServerLaunchConfig()
    private var listenFd: Int32 = -1
    private(set) var port: UInt16 = 0

    private let acceptQueue = DispatchQueue(label: "gunny.localhttp.accept", qos: .userInitiated)
    private let clientQueue = DispatchQueue(label: "gunny.localhttp.client", qos: .userInitiated, attributes: .concurrent)
    private let proxySession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 25
        cfg.timeoutIntervalForResource = 45
        cfg.httpShouldSetCookies = false
        return URLSession(configuration: cfg)
    }()

    private init() {
        signal(SIGPIPE, SIG_IGN)
    }

    func configure(_ block: (inout ServerLaunchConfig) -> Void) {
        lock.lock()
        block(&config)
        lock.unlock()
    }

    func snapshotConfig() -> ServerLaunchConfig {
        lock.lock()
        defer { lock.unlock() }
        return config
    }

    @discardableResult
    func startIfNeeded() -> UInt16 {
        lock.lock()
        if listenFd >= 0, port > 0 {
            let p = port
            lock.unlock()
            return p
        }
        lock.unlock()

        for candidate in UInt16(19880)...UInt16(19889) {
            let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
            guard fd >= 0 else { continue }
            var yes: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = candidate.bigEndian
            addr.sin_addr.s_addr = UInt32(0x7F000001).bigEndian // 127.0.0.1

            let bound = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            if bound == 0, Darwin.listen(fd, 128) == 0 {
                lock.lock()
                listenFd = fd
                port = candidate
                lock.unlock()
                acceptQueue.async { [weak self] in self?.acceptLoop(fd: fd) }
                return candidate
            }
            Darwin.close(fd)
        }
        return 0
    }

    private func acceptLoop(fd: Int32) {
        while true {
            var addr = sockaddr_in()
            var len = socklen_t(MemoryLayout<sockaddr_in>.size)
            let clientFd = withUnsafeMutablePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.accept(fd, $0, &len)
                }
            }
            if clientFd < 0 {
                if errno == EINTR { continue }
                break
            }
            var yes: Int32 = 1
            setsockopt(clientFd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
            clientQueue.async { [weak self] in
                self?.handleClient(clientFd)
            }
        }
    }

    private func handleClient(_ fd: Int32) {
        defer { Darwin.close(fd) }
        guard let req = readRequest(fd: fd) else { return }

        if req.method == "OPTIONS" {
            sendResponse(fd: fd, status: 204, contentType: "text/plain", body: Data(), isHead: false)
            return
        }

        let isHead = (req.method == "HEAD")
        let lowerPath = req.path.lowercased()

        if lowerPath == "/play" {
            let html = buildPlayHtml(cfg: snapshotConfig(), localPort: port)
            sendResponse(fd: fd, status: 200, contentType: "text/html; charset=utf-8",
                         body: Data(html.utf8), cache: "no-store", isHead: isHead)
            return
        }

        if lowerPath == "/flash/config.xml" || lowerPath == "/flash-native/config.xml" || lowerPath == "/flash-native-32/config.xml" {
            if let xmlData = buildConfigXml(cfg: snapshotConfig(), localPort: port) {
                sendResponse(fd: fd, status: 200, contentType: "application/xml; charset=utf-8",
                             body: xmlData, cache: "no-store", isHead: isHead)
                return
            }
        }

        if lowerPath.hasPrefix("/request/") {
            if lowerPath.hasSuffix(".xml"), let hit = PakArchive.shared.resolve(req.path) {
                sendResponse(fd: fd, status: 200, contentType: PakArchive.shared.mimeType(for: hit.path),
                             body: hit.data, cache: "public, max-age=86400", isHead: isHead)
                return
            }
            proxyToRemote(fd: fd, req: req, isHead: isHead)
            return
        }

        let staticPrefixes = ["/ruffle/", "/flash/", "/flash-native/", "/flash-native-32/", "/resource/", "/script/", "/images/", "/cdn.ashx/"]
        if staticPrefixes.contains(where: { lowerPath.hasPrefix($0) }) {
            if let hit = PakArchive.shared.resolve(req.path) {
                let noStore = lowerPath.hasSuffix(".swf") && (lowerPath.contains("loading") || lowerPath.contains("config"))
                let cacheHdr = noStore ? "no-cache" : "public, max-age=86400"
                sendResponse(fd: fd, status: 200, contentType: PakArchive.shared.mimeType(for: hit.path),
                             body: hit.data, cache: cacheHdr, isHead: isHead)
                return
            }
        }

        if lowerPath.hasPrefix("/api/") || lowerPath.hasPrefix("/__gunny_") || lowerPath.hasPrefix("/script/") {
            proxyToRemote(fd: fd, req: req, isHead: isHead)
            return
        }

        proxyToRemote(fd: fd, req: req, isHead: isHead)
    }

    private struct HTTPReq {
        let method: String
        let target: String
        let path: String
        let query: String
        let contentType: String
        let body: Data
    }

    private func readRequest(fd: Int32) -> HTTPReq? {
        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 8192)
        let sep = Data([13, 10, 13, 10]) // \r\n\r\n
        var headerEnd: Range<Data.Index>?

        while headerEnd == nil, buffer.count < 65536 {
            let n = Darwin.recv(fd, &chunk, chunk.count, 0)
            if n <= 0 { break }
            buffer.append(chunk, count: n)
            headerEnd = buffer.range(of: sep)
        }
        guard let hRange = headerEnd,
              let headerStr = String(data: buffer[..<hRange.lowerBound], encoding: .utf8) else { return nil }

        let lines = headerStr.components(separatedBy: "\r\n")
        guard let first = lines.first else { return nil }
        let parts = first.split(separator: " ", maxSplits: 2).map(String.init)
        guard parts.count >= 2 else { return nil }
        let method = parts[0].uppercased()
        let target = parts[1]

        var path = target
        var query = ""
        if let qIdx = target.firstIndex(of: "?") {
            path = String(target[..<qIdx])
            query = String(target[target.index(after: qIdx)...])
        }

        var contentLength = 0
        var contentType = ""
        for line in lines.dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                let k = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let v = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                if k == "content-length" { contentLength = min(Int(v) ?? 0, 8 * 1024 * 1024) }
                else if k == "content-type" { contentType = v }
            }
        }

        var body = Data(buffer[hRange.upperBound...])
        while body.count < contentLength {
            let n = Darwin.recv(fd, &chunk, chunk.count, 0)
            if n <= 0 { break }
            body.append(chunk, count: n)
        }
        if body.count > contentLength { body = body.prefix(contentLength) }
        return HTTPReq(method: method, target: target, path: path, query: query, contentType: contentType, body: body)
    }

    private func proxyToRemote(fd: Int32, req: HTTPReq, isHead: Bool) {
        let cfg = snapshotConfig()
        guard let origin = cfg.remoteOrigin,
              var comp = URLComponents(url: origin, resolvingAgainstBaseURL: false) else {
            sendResponse(fd: fd, status: 404, contentType: "text/plain; charset=utf-8",
                         body: Data("Not Found".utf8), isHead: isHead)
            return
        }
        comp.path = req.path
        comp.percentEncodedQuery = req.query.isEmpty ? nil : req.query
        guard let remoteUrl = comp.url else {
            sendResponse(fd: fd, status: 400, contentType: "text/plain", body: Data(), isHead: isHead)
            return
        }

        var urlReq = URLRequest(url: remoteUrl, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        urlReq.httpMethod = req.method
        if !req.body.isEmpty {
            urlReq.httpBody = req.body
            if !req.contentType.isEmpty { urlReq.setValue(req.contentType, forHTTPHeaderField: "Content-Type") }
        }
        if !cfg.inviteToken.isEmpty { urlReq.setValue(cfg.inviteToken, forHTTPHeaderField: "X-Gunny-Invite") }
        if !cfg.hostKey.isEmpty { urlReq.setValue(cfg.hostKey, forHTTPHeaderField: "X-Gunny-Host-Key") }
        var cookies: [String] = []
        if !cfg.inviteToken.isEmpty { cookies.append("gunny_invite=\(cfg.inviteToken)") }
        if !cfg.hostKey.isEmpty { cookies.append("gunny_host_key=\(cfg.hostKey)") }
        if !cookies.isEmpty { urlReq.setValue(cookies.joined(separator: "; "), forHTTPHeaderField: "Cookie") }

        let sem = DispatchSemaphore(value: 0)
        var status = 502
        var ctype = "application/octet-stream"
        var outData = Data()

        proxySession.dataTask(with: urlReq) { data, resp, err in
            defer { sem.signal() }
            if let err = err {
                outData = Data("Proxy Error: \(err.localizedDescription)".utf8)
                ctype = "text/plain; charset=utf-8"
                return
            }
            if let http = resp as? HTTPURLResponse {
                status = http.statusCode
                ctype = (http.value(forHTTPHeaderField: "Content-Type")) ?? "application/octet-stream"
            }
            outData = data ?? Data()
        }.resume()
        _ = sem.wait(timeout: .now() + 28)

        let lower = req.path.lowercased()
        if status == 200, !lower.contains("serverlist"),
           (ctype.lowercased().contains("xml") || ctype.lowercased().contains("html")),
           var text = String(data: outData, encoding: .utf8) {
            let localBase = "http://127.0.0.1:\(port)"
            text = text
                .replacingOccurrences(of: "http://127.0.0.1:19080", with: localBase)
                .replacingOccurrences(of: "http://localhost:19080", with: localBase)
                .replacingOccurrences(of: "http://127.0.0.1:19082", with: localBase)
                .replacingOccurrences(of: "http://127.0.0.1/cdn.ashx/", with: "\(localBase)/cdn.ashx/")
                .replacingOccurrences(of: "http://127.0.0.1/flash/", with: "\(localBase)/flash/")
                .replacingOccurrences(of: "http://127.0.0.1/Request/", with: "\(localBase)/request/")
                .replacingOccurrences(of: "http://127.0.0.1/request/", with: "\(localBase)/request/")
            outData = Data(text.utf8)
        }
        sendResponse(fd: fd, status: status, contentType: ctype, body: outData, cache: "no-store", isHead: isHead)
    }

    private func buildConfigXml(cfg: ServerLaunchConfig, localPort: UInt16) -> Data? {
        let key = (cfg.targetFPS == 32 && PakArchive.shared.contains("flash_native/config_32fps.xml"))
            ? "flash_native/config_32fps.xml" : "flash/config.xml"
        guard let raw = PakArchive.shared.resolve(key)?.data,
              var text = String(data: raw, encoding: .utf8) else { return nil }

        let base = "http://127.0.0.1:\(localPort)"
        let flashSite = (cfg.targetFPS == 32) ? "\(base)/flash-native-32/" : "\(base)/flash/"
        let tagTargets: [(String, String)] = [
            ("FLASHSITE", flashSite),
            ("BACKUP_FLASHSITE", flashSite),
            ("WEEKLYSITE", "\(base)/flash/"),
            ("SITE", "\(base)/cdn.ashx/"),
            ("FIRSTPAGE", "\(base)/"),
            ("REGISTER", "\(base)/"),
            ("REQUEST_PATH", "\(base)/request/"),
            ("LOGIN_PATH", "\(base)/"),
            ("FILL_PATH", "\(base)/"),
            ("COUNT_PATH", "\(base)/")
        ]
        for (tag, val) in tagTargets {
            text = text.replacingOccurrences(
                of: "(<\(tag)\\b[^>]*\\bvalue=\")[^\"]*(\")",
                with: "$1\(val)$2",
                options: .regularExpression
            )
        }
        text = text.replacingOccurrences(
            of: "(<file\\b[^>]*\\bvalue=\")[^\"]*crossdomain\\.xml(\")",
            with: "$1\(base)/flash/crossdomain.xml$2",
            options: .regularExpression
        )
        text = text
            .replacingOccurrences(of: "<STATISTIC value=\"true\"", with: "<STATISTIC value=\"false\"")
            .replacingOccurrences(of: "<STATISTICS enable=\"true\"", with: "<STATISTICS enable=\"false\"")
        text = text.replacingOccurrences(
            of: #"(<EXTERNAL_INTERFACE_360[^>]*enable=")true(")"#,
            with: "$1false$2",
            options: .regularExpression
        )
        return Data(text.utf8)
    }

    private func buildPlayHtml(cfg: ServerLaunchConfig, localPort: UInt16) -> String {
        let base = "http://127.0.0.1:\(localPort)"
        let wsBase = buildWsOrigin(cfg.remoteOrigin) ?? "ws://127.0.0.1:\(localPort)"
        var wsQueryParts: [String] = []
        if !cfg.inviteToken.isEmpty, let inv = cfg.inviteToken.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            wsQueryParts.append("invite=\(inv)")
        }
        if !cfg.hostKey.isEmpty, let hk = cfg.hostKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            wsQueryParts.append("host_key=\(hk)")
        }
        let wsSuffix = wsQueryParts.isEmpty ? "" : "?" + wsQueryParts.joined(separator: "&")
        let remoteHost = cfg.remoteOrigin?.host ?? "127.0.0.1"

        let flashFolder = (cfg.targetFPS == 32) ? "flash-native-32" : "flash"
        let uEnc = cfg.username.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let kEnc = cfg.loginKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let cfgEnc = "\(base)/flash/config.xml".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let swfUrl = "\(base)/\(flashFolder)/Loading.swf?user=\(uEnc)&key=\(kEnc)&config=\(cfgEnc)"

        let scaleMode = (cfg.aspectMode == "stretch") ? "exactFit" : "showAll"
        let stageCss = (cfg.aspectMode == "stretch")
            ? "width:100vw;height:100vh;"
            : "width:min(100vw,calc(100vh*5/3));height:min(100vh,calc(100vw*3/5));"
        let isOwnerJs = cfg.hostKey.isEmpty ? "false" : "true"

        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width,initial-scale=1.0,maximum-scale=1.0,user-scalable=no,viewport-fit=cover">
        <meta name="apple-mobile-web-app-capable" content="yes">
        <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
        <title>Gunny 3.0 Full Offline</title>
        <script>
        (function(){
          window.__GUNNY_DPR = \(String(format: "%.2f", cfg.dprMode));
          window.__GUNNY_HOST_AUTHORIZED = \(isOwnerJs);
          try {
            Object.defineProperty(window, 'devicePixelRatio', {
              get: function(){ return window.__GUNNY_DPR || 3.0; },
              configurable: true
            });
          } catch(e) {}
          try {
            if (window.localStorage && localStorage.getItem('gunny_sol_clean_v33') !== '1') {
              localStorage.clear();
              localStorage.setItem('gunny_sol_clean_v33', '1');
            }
          } catch(e) {}
          window.RufflePlayer = window.RufflePlayer || {};
          window.RufflePlayer.config = {
            publicPath: "\(base)/ruffle/",
            preferredRenderer: "webgl",
            quality: "high",
            autoplay: "on",
            unmuteOverlay: "hidden",
            contextMenu: "off",
            preloader: true,
            warnOnUnsupportedContent: false,
            logLevel: "warn",
            maxExecutionDuration: 60,
            playerVersion: 32,
            allowScriptAccess: true,
            allowNetworking: "all",
            wmode: "direct",
            letterbox: "off",
            scale: "\(scaleMode)",
            forceScale: true,
            frameRate: \(cfg.targetFPS),
            fontSources: ["\(base)/ruffle/arial.ttf", "\(base)/ruffle/arialbd.ttf"],
            defaultFonts: { sans: ["Arial"], serif: ["Arial"], mono: ["Arial"] },
            socketProxy: [
              { host: "127.0.0.1", port: 843,  proxyUrl: "\(wsBase)/ws-policy\(wsSuffix)" },
              { host: "127.0.0.1", port: 9500, proxyUrl: "\(wsBase)/ws-game\(wsSuffix)" },
              { host: "127.0.0.1", port: 9431, proxyUrl: "\(wsBase)/ws-game\(wsSuffix)" },
              { host: "localhost", port: 843,  proxyUrl: "\(wsBase)/ws-policy\(wsSuffix)" },
              { host: "localhost", port: 9500, proxyUrl: "\(wsBase)/ws-game\(wsSuffix)" },
              { host: "localhost", port: 9431, proxyUrl: "\(wsBase)/ws-game\(wsSuffix)" },
              { host: "\(remoteHost)", port: 843,  proxyUrl: "\(wsBase)/ws-policy\(wsSuffix)" },
              { host: "\(remoteHost)", port: 9500, proxyUrl: "\(wsBase)/ws-game\(wsSuffix)" },
              { host: "\(remoteHost)", port: 9431, proxyUrl: "\(wsBase)/ws-game\(wsSuffix)" }
            ]
          };
        })();
        </script>
        <script src="\(base)/ruffle/ruffle.js"></script>
        <script src="\(base)/script/mobile_touch_gamepad.js?v=1"></script>
        <style>
        html,body{margin:0;padding:0;width:100%;height:100%;overflow:hidden;background:#060912;display:flex;align-items:center;justify-content:center;-webkit-user-select:none;user-select:none;touch-action:none;}
        #stage{position:relative;\(stageCss)background:#000;}
        #stage ruffle-object,#stage ruffle-embed,#stage embed{width:100%!important;height:100%!important;display:block;}
        </style>
        </head>
        <body>
        <div id="stage">
          <object id="7road-ddt-game" name="Main" width="1000" height="600">
            <param name="movie" value="\(swfUrl)">
            <param name="quality" value="high">
            <param name="allowScriptAccess" value="always">
            <param name="wmode" value="direct">
            <embed id="Main" name="Main" src="\(swfUrl)" width="1000" height="600" quality="high" allowScriptAccess="always" wmode="direct" type="application/x-shockwave-flash">
          </object>
        </div>
        </body>
        </html>
        """
    }

    private func buildWsOrigin(_ url: URL?) -> String? {
        guard let u = url, let host = u.host else { return nil }
        let scheme = (u.scheme?.lowercased() == "https") ? "wss" : "ws"
        if let p = u.port { return "\(scheme)://\(host):\(p)" }
        return "\(scheme)://\(host)"
    }

    private func sendResponse(fd: Int32, status: Int, contentType: String, body: Data, cache: String = "no-store", isHead: Bool) {
        let reason: String
        switch status {
        case 200: reason = "OK"
        case 204: reason = "No Content"
        case 400: reason = "Bad Request"
        case 404: reason = "Not Found"
        default: reason = "Error"
        }
        let header = "HTTP/1.1 \(status) \(reason)\r\n" +
            "Content-Type: \(contentType)\r\n" +
            "Content-Length: \(body.count)\r\n" +
            "Cache-Control: \(cache)\r\n" +
            "Access-Control-Allow-Origin: *\r\n" +
            "Access-Control-Allow-Methods: GET, POST, OPTIONS, HEAD\r\n" +
            "Access-Control-Allow-Headers: *\r\n" +
            "Connection: close\r\n\r\n"
        writeAll(fd: fd, data: Data(header.utf8))
        if !isHead, !body.isEmpty {
            writeAll(fd: fd, data: body)
        }
    }

    private func writeAll(fd: Int32, data: Data) {
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var sent = 0
            let total = data.count
            while sent < total {
                let n = Darwin.send(fd, base.advanced(by: sent), total - sent, 0)
                if n <= 0 {
                    if n < 0, errno == EINTR { continue }
                    break
                }
                sent += n
            }
        }
    }
}
