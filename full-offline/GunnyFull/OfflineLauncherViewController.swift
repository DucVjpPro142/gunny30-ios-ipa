import UIKit

final class OfflineLauncherViewController: UIViewController {
    private enum Keys {
        static let serverUrl = "gunny_full_server_url"
        static let invite = "gunny_full_invite"
        static let hostKey = "gunny_full_host_key"
        static let username = "gunny_full_username"
        static let password = "gunny_full_password"
        static let dprIdx = "gunny_full_dpr_idx"
        static let fpsIdx = "gunny_full_fps_idx"
        static let aspectIdx = "gunny_full_aspect_idx"
    }

    private let scanner = LANServerScanner()
    private let serverField = UITextField()
    private let userField = UITextField()
    private let passField = UITextField()
    private let discoveredStack = UIStackView()
    private let statusLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let scanButton = UIButton(type: .system)

    private let dprSeg = UISegmentedControl(items: ["Full HD+ (3x)", "HD (2x)", "Nhẹ (1.25x)"])
    private let fpsSeg = UISegmentedControl(items: ["32 FPS", "25 FPS"])
    private let aspectSeg = UISegmentedControl(items: ["5:3 Chuẩn + Phím", "Tràn viền"])

    private var inviteToken = UserDefaults.standard.string(forKey: Keys.invite) ?? ""
    private var hostKey = UserDefaults.standard.string(forKey: Keys.hostKey) ?? ""
    private var hasAutoScanned = false

    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 1.0)
        buildLayout()
        restoreSavedState()
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !hasAutoScanned {
            hasAutoScanned = true
            rescanLanTapped()
        }
    }

    private func buildLayout() {
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsVerticalScrollIndicator = false
        view.addSubview(scroll)

        let card = UIView()
        card.backgroundColor = UIColor(red: 0.08, green: 0.11, blue: 0.20, alpha: 0.96)
        card.layer.cornerRadius = 16
        card.layer.borderWidth = 1.2
        card.layer.borderColor = UIColor(red: 0.96, green: 0.76, blue: 0.14, alpha: 0.48).cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(card)

        // Header
        let titleLbl = UILabel()
        titleLbl.text = "GUNNY 3.0 FULL OFFLINE"
        titleLbl.textColor = UIColor(red: 0.98, green: 0.82, blue: 0.18, alpha: 1.0)
        titleLbl.font = .boldSystemFont(ofSize: 18)

        let pakBadge = UILabel()
        let pak = PakArchive.shared
        if pak.isLoaded {
            pakBadge.text = "📦 \(pak.entryCount) tài nguyên nhúng sẵn (~\(Int(pak.fileSizeMB.rounded())) MB)"
            pakBadge.textColor = UIColor(red: 0.45, green: 0.94, blue: 0.62, alpha: 1.0)
            pakBadge.backgroundColor = UIColor(red: 0.06, green: 0.30, blue: 0.18, alpha: 0.85)
        } else {
            pakBadge.text = "⚠️ Chưa có GameAssets.pak (Proxy Mode)"
            pakBadge.textColor = UIColor(red: 0.99, green: 0.80, blue: 0.40, alpha: 1.0)
            pakBadge.backgroundColor = UIColor(red: 0.36, green: 0.22, blue: 0.05, alpha: 0.85)
        }
        pakBadge.font = .systemFont(ofSize: 11.5, weight: .semibold)
        pakBadge.textAlignment = .center
        pakBadge.layer.cornerRadius = 8
        pakBadge.clipsToBounds = true
        pakBadge.setContentHuggingPriority(.required, for: .horizontal)

        let headerRow = UIStackView(arrangedSubviews: [titleLbl, pakBadge])
        headerRow.axis = .horizontal
        headerRow.spacing = 10
        headerRow.alignment = .center

        // Discovered LAN servers row
        discoveredStack.axis = .horizontal
        discoveredStack.spacing = 8
        discoveredStack.alignment = .center
        let discScroll = UIScrollView()
        discScroll.showsHorizontalScrollIndicator = false
        discScroll.addSubview(discoveredStack)
        discoveredStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            discoveredStack.topAnchor.constraint(equalTo: discScroll.topAnchor),
            discoveredStack.bottomAnchor.constraint(equalTo: discScroll.bottomAnchor),
            discoveredStack.leadingAnchor.constraint(equalTo: discScroll.leadingAnchor),
            discoveredStack.trailingAnchor.constraint(equalTo: discScroll.trailingAnchor),
            discoveredStack.heightAnchor.constraint(equalTo: discScroll.heightAnchor)
        ])

        // Server input + buttons
        styleField(serverField, placeholder: "IP:19082 hoặc link Cloudflare https://...")
        serverField.keyboardType = .URL
        scanButton.setTitle("🔍 Tìm lại", for: .normal)
        styleMiniBtn(scanButton, bg: UIColor(red: 0.08, green: 0.42, blue: 0.46, alpha: 1.0), action: #selector(rescanLanTapped))
        let qrBtn = UIButton(type: .system)
        qrBtn.setTitle("📷 Quét QR (4G)", for: .normal)
        styleMiniBtn(qrBtn, bg: UIColor(red: 0.06, green: 0.44, blue: 0.74, alpha: 1.0), action: #selector(scanQrTapped))

        let serverRow = UIStackView(arrangedSubviews: [serverField, scanButton, qrBtn])
        serverRow.axis = .horizontal
        serverRow.spacing = 8
        scanButton.widthAnchor.constraint(equalToConstant: 96).isActive = true
        qrBtn.widthAnchor.constraint(equalToConstant: 126).isActive = true

        // Account row
        styleField(userField, placeholder: "Tài khoản")
        styleField(passField, placeholder: "Mật khẩu")
        passField.isSecureTextEntry = true
        let authRow = UIStackView(arrangedSubviews: [userField, passField])
        authRow.axis = .horizontal
        authRow.distribution = .fillEqually
        authRow.spacing = 10

        // Graphics & Layout selectors
        for seg in [dprSeg, fpsSeg, aspectSeg] {
            seg.backgroundColor = UIColor(white: 1.0, alpha: 0.08)
            seg.selectedSegmentTintColor = UIColor(red: 0.90, green: 0.66, blue: 0.08, alpha: 1.0)
            seg.setTitleTextAttributes([.foregroundColor: UIColor.lightGray, .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold)], for: .normal)
            seg.setTitleTextAttributes([.foregroundColor: UIColor.black, .font: UIFont.boldSystemFont(ofSize: 11.5)], for: .selected)
        }
        let segRow = UIStackView(arrangedSubviews: [dprSeg, fpsSeg, aspectSeg])
        segRow.axis = .horizontal
        segRow.spacing = 8
        fpsSeg.widthAnchor.constraint(equalToConstant: 126).isActive = true
        aspectSeg.widthAnchor.constraint(equalToConstant: 210).isActive = true

        // CTA & status
        playButton.setTitle("▶ VÀO GAME NGAY", for: .normal)
        playButton.setTitleColor(.black, for: .normal)
        playButton.titleLabel?.font = .boldSystemFont(ofSize: 15.5)
        playButton.backgroundColor = UIColor(red: 0.96, green: 0.74, blue: 0.10, alpha: 1.0)
        playButton.layer.cornerRadius = 11
        playButton.addTarget(self, action: #selector(launchTapped), for: .touchUpInside)

        statusLabel.textColor = UIColor(white: 0.80, alpha: 1.0)
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 2
        statusLabel.text = "Đang tìm máy chủ Gunny 3.0 trong mạng LAN/Hotspot..."

        let mainStack = UIStackView(arrangedSubviews: [headerRow, discScroll, serverRow, authRow, segRow, playButton, statusLabel])
        mainStack.axis = .vertical
        mainStack.spacing = 9
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(mainStack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),

            card.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 10),
            card.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -10),
            card.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
            card.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, multiplier: 0.92),

            pakBadge.heightAnchor.constraint(equalToConstant: 26),
            pakBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 230),
            discScroll.heightAnchor.constraint(equalToConstant: 32),
            serverRow.heightAnchor.constraint(equalToConstant: 36),
            authRow.heightAnchor.constraint(equalToConstant: 36),
            segRow.heightAnchor.constraint(equalToConstant: 32),
            playButton.heightAnchor.constraint(equalToConstant: 42),

            mainStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            mainStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            mainStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            mainStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
    }

    private func styleField(_ tf: UITextField, placeholder: String) {
        tf.placeholder = placeholder
        tf.attributedPlaceholder = NSAttributedString(string: placeholder, attributes: [.foregroundColor: UIColor(white: 0.55, alpha: 1)])
        tf.backgroundColor = UIColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 1.0)
        tf.textColor = UIColor(red: 0.98, green: 0.90, blue: 0.52, alpha: 1.0)
        tf.font = .monospacedSystemFont(ofSize: 13, weight: .semibold)
        tf.layer.cornerRadius = 9
        tf.layer.borderWidth = 1
        tf.layer.borderColor = UIColor(white: 1.0, alpha: 0.18).cgColor
        tf.autocapitalizationType = .none
        tf.autocorrectionType = .no
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 36))
        tf.leftViewMode = .always
    }

    private func styleMiniBtn(_ btn: UIButton, bg: UIColor, action: Selector) {
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = .boldSystemFont(ofSize: 12.5)
        btn.backgroundColor = bg
        btn.layer.cornerRadius = 9
        btn.addTarget(self, action: action, for: .touchUpInside)
    }

    private func restoreSavedState() {
        let ud = UserDefaults.standard
        serverField.text = ud.string(forKey: Keys.serverUrl) ?? ""
        userField.text = ud.string(forKey: Keys.username) ?? ""
        passField.text = ud.string(forKey: Keys.password) ?? ""
        dprSeg.selectedSegmentIndex = ud.object(forKey: Keys.dprIdx) as? Int ?? 0
        fpsSeg.selectedSegmentIndex = ud.object(forKey: Keys.fpsIdx) as? Int ?? 0
        aspectSeg.selectedSegmentIndex = ud.object(forKey: Keys.aspectIdx) as? Int ?? 0
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    @objc private func rescanLanTapped() {
        scanButton.isEnabled = false
        statusLabel.textColor = UIColor(white: 0.80, alpha: 1.0)
        statusLabel.text = "⏳ Đang quét LAN / Hotspot (UDP 19083)..."
        scanner.discover(timeout: 1.5) { [weak self] servers in
            guard let self = self else { return }
            self.scanButton.isEnabled = true
            self.renderDiscovered(servers)
        }
    }

    private func renderDiscovered(_ servers: [DiscoveredServer]) {
        discoveredStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if servers.isEmpty {
            let lbl = UILabel()
            lbl.text = "Không thấy PC tự động — hãy nhập IP:19082 hoặc bấm Quét QR (4G)"
            lbl.textColor = UIColor(white: 0.65, alpha: 1.0)
            lbl.font = .systemFont(ofSize: 12)
            discoveredStack.addArrangedSubview(lbl)
            statusLabel.textColor = UIColor(red: 0.99, green: 0.78, blue: 0.35, alpha: 1.0)
            statusLabel.text = "Chưa thấy máy chủ LAN. Nếu chơi qua 4G, bấm Quét QR (4G)."
            return
        }

        for srv in servers {
            let pill = UIButton(type: .system)
            pill.setTitle("⚡ \(srv.name) (\(srv.ip):\(srv.port))", for: .normal)
            pill.setTitleColor(.white, for: .normal)
            pill.titleLabel?.font = .boldSystemFont(ofSize: 12)
            pill.backgroundColor = UIColor(red: 0.08, green: 0.45, blue: 0.28, alpha: 1.0)
            pill.layer.cornerRadius = 8
            pill.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
            pill.addAction(UIAction { [weak self] _ in
                self?.applyDiscovered(srv)
            }, for: .touchUpInside)
            discoveredStack.addArrangedSubview(pill)
        }

        if (serverField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let first = servers.first {
            applyDiscovered(first)
        } else {
            statusLabel.textColor = UIColor(red: 0.35, green: 0.90, blue: 0.55, alpha: 1.0)
            statusLabel.text = "✅ Tìm thấy \(servers.count) máy chủ LAN — chạm vào tên máy chủ để chọn nhanh!"
        }
    }

    private func applyDiscovered(_ srv: DiscoveredServer) {
        serverField.text = srv.urlString
        if !srv.invite.isEmpty { inviteToken = srv.invite }
        if !srv.hostKey.isEmpty { hostKey = srv.hostKey }
        statusLabel.textColor = UIColor(red: 0.35, green: 0.90, blue: 0.55, alpha: 1.0)
        statusLabel.text = "✅ Đã chọn \(srv.ip):\(srv.port). Nhập tài khoản rồi bấm VÀO GAME NGAY!"
    }

    @objc private func scanQrTapped() {
        view.endEditing(true)
        let qr = QRScannerViewController()
        qr.modalPresentationStyle = .fullScreen
        qr.onScannedUrl = { [weak self] scanned in
            guard let self = self else { return }
            self.serverField.text = scanned
            self.parseEndpoint(from: scanned)
            self.statusLabel.textColor = UIColor(red: 0.35, green: 0.90, blue: 0.55, alpha: 1.0)
            self.statusLabel.text = "✅ Đã nhận link từ QR! Nhập tài khoản rồi bấm VÀO GAME NGAY."
        }
        present(qr, animated: true)
    }

    private func parseEndpoint(from rawInput: String) -> URL? {
        var raw = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        if !raw.lowercased().hasPrefix("http://") && !raw.lowercased().hasPrefix("https://") {
            if !raw.contains(":") && !raw.contains(".trycloudflare.com") { raw += ":19082" }
            raw = (raw.contains(".trycloudflare.com") ? "https://" : "http://") + raw
        }
        guard var comp = URLComponents(string: raw) else { return nil }
        for item in comp.queryItems ?? [] {
            if item.name == "invite", let v = item.value, !v.isEmpty { inviteToken = v }
            if item.name == "host_key", let v = item.value, !v.isEmpty { hostKey = v }
        }
        comp.path = ""
        comp.query = nil
        comp.fragment = nil
        return comp.url
    }

    @objc private func launchTapped() {
        view.endEditing(true)
        let rawServer = serverField.text ?? ""
        guard let origin = parseEndpoint(from: rawServer) else {
            statusLabel.textColor = .systemRed
            statusLabel.text = "⚠️ Vui lòng chọn máy chủ LAN hoặc nhập IP / quét QR trước!"
            return
        }
        let user = (userField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let pass = passField.text ?? ""
        guard !user.isEmpty, !pass.isEmpty else {
            statusLabel.textColor = .systemRed
            statusLabel.text = "⚠️ Vui lòng nhập đầy đủ Tài khoản và Mật khẩu!"
            return
        }

        let ud = UserDefaults.standard
        ud.set(origin.absoluteString, forKey: Keys.serverUrl)
        ud.set(inviteToken, forKey: Keys.invite)
        ud.set(hostKey, forKey: Keys.hostKey)
        ud.set(user, forKey: Keys.username)
        ud.set(pass, forKey: Keys.password)
        ud.set(dprSeg.selectedSegmentIndex, forKey: Keys.dprIdx)
        ud.set(fpsSeg.selectedSegmentIndex, forKey: Keys.fpsIdx)
        ud.set(aspectSeg.selectedSegmentIndex, forKey: Keys.aspectIdx)

        playButton.isEnabled = false
        statusLabel.textColor = UIColor(white: 0.85, alpha: 1.0)
        statusLabel.text = "⏳ Đang đăng nhập \(user) tới \(origin.host ?? "")..."

        var comp = URLComponents(url: origin, resolvingAgainstBaseURL: false)
        comp?.path = "/api/nativeMeta.ashx"
        comp?.queryItems = [
            URLQueryItem(name: "action", value: "web_key"),
            URLQueryItem(name: "username", value: user),
            URLQueryItem(name: "password", value: pass)
        ]
        guard let apiUrl = comp?.url else {
            playButton.isEnabled = true
            return
        }

        var req = URLRequest(url: apiUrl, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        if !inviteToken.isEmpty { req.setValue(inviteToken, forHTTPHeaderField: "X-Gunny-Invite") }
        if !hostKey.isEmpty { req.setValue(hostKey, forHTTPHeaderField: "X-Gunny-Host-Key") }

        URLSession.shared.dataTask(with: req) { [weak self] data, _, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.playButton.isEnabled = true
                if let err = err {
                    self.statusLabel.textColor = UIColor(red: 0.98, green: 0.45, blue: 0.45, alpha: 1.0)
                    self.statusLabel.text = "⚠️ Lỗi kết nối: \(err.localizedDescription)"
                    return
                }
                guard let data = data,
                      let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                      (json["ok"] as? Bool) == true,
                      let canonicalUser = json["user"] as? String,
                      let webKey = json["key"] as? String else {
                    let msg = (data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }?["error"] as? String)
                        ?? "Đăng nhập thất bại (kiểm tra tài khoản/mật khẩu hoặc mã mời)."
                    self.statusLabel.textColor = UIColor(red: 0.98, green: 0.45, blue: 0.45, alpha: 1.0)
                    self.statusLabel.text = "⚠️ \(msg)"
                    return
                }

                let dprValues = [3.0, 2.0, 1.25]
                let dpr = dprValues[max(0, min(2, self.dprSeg.selectedSegmentIndex))]
                let fps = (self.fpsSeg.selectedSegmentIndex == 1) ? 25 : 32
                let aspect = (self.aspectSeg.selectedSegmentIndex == 1) ? "stretch" : "5:3"

                let localPort = LocalAssetServer.shared.startIfNeeded()
                LocalAssetServer.shared.configure { cfg in
                    cfg.remoteOrigin = origin
                    cfg.inviteToken = self.inviteToken
                    cfg.hostKey = self.hostKey
                    cfg.username = canonicalUser
                    cfg.loginKey = webKey
                    cfg.dprMode = dpr
                    cfg.targetFPS = fps
                    cfg.aspectMode = aspect
                }

                guard localPort > 0, let playUrl = URL(string: "http://127.0.0.1:\(localPort)/play") else {
                    self.statusLabel.textColor = .systemRed
                    self.statusLabel.text = "⚠️ Không khởi tạo được máy chủ tài nguyên cục bộ."
                    return
                }
                self.statusLabel.textColor = UIColor(red: 0.35, green: 0.90, blue: 0.55, alpha: 1.0)
                self.statusLabel.text = "✅ Đăng nhập thành công! Đang vào Gunny 3.0 Full HD..."
                self.present(OfflineGameViewController(playUrl: playUrl), animated: true)
            }
        }.resume()
    }
}
