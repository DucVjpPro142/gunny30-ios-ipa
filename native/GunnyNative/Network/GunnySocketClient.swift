import Foundation

protocol GunnySocketDelegate: AnyObject {
    func socketDidConnect(_ client: GunnySocketClient)
    func socket(_ client: GunnySocketClient, didDisconnectWith error: String?)
    func socket(_ client: GunnySocketClient, didReceive packet: GSPacketIn)
}

final class GunnySocketClient: NSObject, URLSessionWebSocketDelegate {
    weak var delegate: GunnySocketDelegate?

    private let ioQueue = DispatchQueue(label: "com.ducvjppro.gunnynative.socket")
    private let cipher = GunnyCipher()
    private var urlSession: URLSession?
    private var wsTask: URLSessionWebSocketTask?
    private var rxBuffer = Data()
    private var pingTimer: DispatchSourceTimer?
    private(set) var isConnected = false

    func connect(endpoint: ServerEndpointConfig) {
        disconnect()
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            self.cipher.reset()
            self.rxBuffer.removeAll(keepingCapacity: true)

            let cfg = URLSessionConfiguration.default
            cfg.timeoutIntervalForRequest = 30
            cfg.waitsForConnectivity = false
            let session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
            self.urlSession = session

            guard let wsURL = endpoint.buildWebSocketURL() else {
                DispatchQueue.main.async {
                    self.delegate?.socket(self, didDisconnectWith: "URL WebSocket không hợp lệ")
                }
                return
            }

            var req = URLRequest(url: wsURL)
            if !endpoint.inviteToken.isEmpty {
                req.setValue(endpoint.inviteToken, forHTTPHeaderField: "X-Gunny-Invite")
            }
            if !endpoint.hostKey.isEmpty {
                req.setValue(endpoint.hostKey, forHTTPHeaderField: "X-Gunny-Host-Key")
            }

            let task = session.webSocketTask(with: req)
            self.wsTask = task
            task.resume()
            self.listenNextMessage()
        }
    }

    func disconnect() {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            self.stopPingTimer()
            self.isConnected = false
            self.wsTask?.cancel(with: .goingAway, reason: nil)
            self.wsTask = nil
            self.urlSession?.invalidateAndCancel()
            self.urlSession = nil
        }
    }

    func sendLoginPacket(username: String, tempPassword: String, versionBuild: Int32, modulus: String, exponent: String) {
        ioQueue.async { [weak self] in
            guard let self = self, let task = self.wsTask else { return }
            self.cipher.reset()
            var newKey = [UInt8](repeating: 0, count: 8)
            for i in 0..<8 {
                newKey[i] = UInt8.random(in: 1...255)
            }
            guard let rsaBytes = GunnyRSA.buildSocketLoginCipher(
                username: username,
                tempPassword: tempPassword,
                newKey8: newKey,
                modulusBase64: modulus,
                exponentBase64: exponent
            ) else {
                DispatchQueue.main.async {
                    self.delegate?.socket(self, didDisconnectWith: "Lỗi mã hoá RSA đăng nhập")
                }
                return
            }

            var pkt = GSPacketOut(code: 1)
            pkt.writeInt(versionBuild)
            pkt.writeInt(0)
            pkt.writeRawBytes(rsaBytes)
            let encrypted = self.cipher.encryptPacket(pkt.pack())
            self.cipher.updateKeys(newKey)
            task.send(.data(encrypted)) { _ in }
        }
    }

    func send(_ packet: GSPacketOut) {
        ioQueue.async { [weak self] in
            guard let self = self, self.isConnected, let task = self.wsTask else { return }
            let encrypted = self.cipher.encryptPacket(packet.pack())
            task.send(.data(encrypted)) { _ in }
        }
    }

    private func listenNextMessage() {
        wsTask?.receive { [weak self] result in
            guard let self = self else { return }
            self.ioQueue.async {
                switch result {
                case .success(let msg):
                    switch msg {
                    case .data(let data):
                        self.consumeIncomingBytes(data)
                    case .string(let str):
                        if let d = str.data(using: .isoLatin1) {
                            self.consumeIncomingBytes(d)
                        }
                    @unknown default:
                        break
                    }
                    if self.isConnected {
                        self.listenNextMessage()
                    }
                case .failure(let err):
                    let wasOpen = self.isConnected
                    self.isConnected = false
                    self.stopPingTimer()
                    if wasOpen {
                        DispatchQueue.main.async {
                            self.delegate?.socket(self, didDisconnectWith: err.localizedDescription)
                        }
                    }
                }
            }
        }
    }

    private func consumeIncomingBytes(_ data: Data) {
        guard !data.isEmpty else { return }
        rxBuffer.append(data)

        var offset = 0
        while rxBuffer.count - offset >= GSPacketIn.headerSize {
            guard let pktLen = cipher.peekPacketLength(in: rxBuffer, offset: offset) else {
                offset += 1
                continue
            }
            if rxBuffer.count - offset < pktLen {
                break
            }
            let slice = rxBuffer.subdata(in: offset..<(offset + pktLen))
            offset += pktLen
            let plain = cipher.decryptPacket(slice)
            if let pkg = GSPacketIn(decryptedData: plain) {
                if pkg.code == 4 {
                    var pong = GSPacketOut(code: 4)
                    let enc = cipher.encryptPacket(pong.pack())
                    wsTask?.send(.data(enc)) { _ in }
                }
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.delegate?.socket(self, didReceive: pkg)
                }
            }
        }

        if offset > 0 {
            if offset >= rxBuffer.count {
                rxBuffer.removeAll(keepingCapacity: true)
            } else {
                rxBuffer.removeSubrange(0..<offset)
            }
        }
    }

    private func startPingTimer() {
        stopPingTimer()
        let timer = DispatchSource.makeTimerSource(queue: ioQueue)
        timer.schedule(deadline: .now() + 20, repeating: 20)
        timer.setEventHandler { [weak self] in
            guard let self = self, self.isConnected, let task = self.wsTask else { return }
            let pingPkt = GSPacketOut(code: 4)
            let enc = self.cipher.encryptPacket(pingPkt.pack())
            task.send(.data(enc)) { _ in }
        }
        timer.resume()
        pingTimer = timer
    }

    private func stopPingTimer() {
        pingTimer?.cancel()
        pingTimer = nil
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            self.isConnected = true
            self.startPingTimer()
            DispatchQueue.main.async {
                self.delegate?.socketDidConnect(self)
            }
        }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            let wasOpen = self.isConnected
            self.isConnected = false
            self.stopPingTimer()
            if wasOpen {
                DispatchQueue.main.async {
                    self.delegate?.socket(self, didDisconnectWith: "Máy chủ đã đóng kết nối")
                }
            }
        }
    }
}
