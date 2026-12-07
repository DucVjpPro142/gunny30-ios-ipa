import UIKit

final class LauncherViewController: UIViewController {
    private let bgImageView = UIImageView()
    private let maleCharacterView = UIImageView()
    private let femaleCharacterView = UIImageView()
    private let card = GunnyTheme.makePanel(corner: 20, borderGold: true)

    private let serverField = UITextField()
    private let usernameField = UITextField()
    private let passwordField = UITextField()
    private let statusLabel = UILabel()
    private let backOfflineBtn = GunnyTheme.makeActionButton(title: "◀ Chơi Offline trên iPhone", bg: GunnyTheme.emerald, fontSize: 12)
    private let loginButton = GunnyTheme.makeActionButton(title: "🚀 ĐĂNG NHẬP NATIVE 120FPS", bg: GunnyTheme.amber, fontSize: 16)

    private let kSavedServer = "gunny_native_server_url"
    private let kSavedUser = "gunny_native_username"
    private let kSavedPass = "gunny_native_password"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = GunnyTheme.bgDeep
        buildUI()
        loadSavedDefaults()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safeWidth = view.safeAreaLayoutGuide.layoutFrame.width
        let sideMargin = (safeWidth - card.frame.width) * 0.5
        let showCharacters = sideMargin >= 96
        maleCharacterView.isHidden = !showCharacters
        femaleCharacterView.isHidden = !showCharacters
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide

        bgImageView.translatesAutoresizingMaskIntoConstraints = false
        bgImageView.contentMode = .scaleAspectFill
        bgImageView.clipsToBounds = true
        bgImageView.image = AssetManager.shared.bundledUIImage(named: "active")
        view.addSubview(bgImageView)

        let darkOverlay = UIView()
        darkOverlay.translatesAutoresizingMaskIntoConstraints = false
        darkOverlay.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.68)
        view.addSubview(darkOverlay)

        maleCharacterView.translatesAutoresizingMaskIntoConstraints = false
        maleCharacterView.contentMode = .scaleAspectFit
        maleCharacterView.alpha = 0.88
        maleCharacterView.isUserInteractionEnabled = false
        maleCharacterView.image = AssetManager.shared.bundledUIImage(named: "male")
        view.addSubview(maleCharacterView)

        femaleCharacterView.translatesAutoresizingMaskIntoConstraints = false
        femaleCharacterView.contentMode = .scaleAspectFit
        femaleCharacterView.alpha = 0.88
        femaleCharacterView.isUserInteractionEnabled = false
        femaleCharacterView.image = AssetManager.shared.bundledUIImage(named: "female")
        view.addSubview(femaleCharacterView)

        view.addSubview(card)

        backOfflineBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 12, bottom: 7, right: 12)
        backOfflineBtn.addTarget(self, action: #selector(tapBackToOffline), for: .touchUpInside)
        view.addSubview(backOfflineBtn)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "🎯 GUNNY 3.0 NATIVE iOS • v3.2.0"
        titleLbl.font = .systemFont(ofSize: 23, weight: .black)
        titleLbl.textColor = GunnyTheme.gold
        titleLbl.textAlignment = .center
        titleLbl.adjustsFontSizeToFitWidth = true
        titleLbl.minimumScaleFactor = 0.78

        let subLbl = UILabel()
        subLbl.translatesAutoresizingMaskIntoConstraints = false
        subLbl.text = "100% Swift + SpriteKit Metal • 0% Ruffle • Chơi chung Server PC"
        subLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        subLbl.textColor = GunnyTheme.textMuted
        subLbl.textAlignment = .center

        styleInput(serverField, placeholder: "Link QR hoặc IP máy chủ (VD: http://192.168.1.10:19082/?invite=...)")
        serverField.keyboardType = .URL
        serverField.autocapitalizationType = .none

        let qrBtn = GunnyTheme.makeActionButton(title: "📷 Quét QR", bg: GunnyTheme.sky)
        qrBtn.addTarget(self, action: #selector(tapScanQR), for: .touchUpInside)

        let serverRow = UIStackView(arrangedSubviews: [serverField, qrBtn])
        serverRow.translatesAutoresizingMaskIntoConstraints = false
        serverRow.axis = .horizontal
        serverRow.spacing = 8
        qrBtn.setContentHuggingPriority(.required, for: .horizontal)

        styleInput(usernameField, placeholder: "Tài khoản (VD: DucVjpPro142)")
        usernameField.autocapitalizationType = .none

        styleInput(passwordField, placeholder: "Mật khẩu")
        passwordField.isSecureTextEntry = true

        let credRow = UIStackView(arrangedSubviews: [usernameField, passwordField])
        credRow.translatesAutoresizingMaskIntoConstraints = false
        credRow.axis = .horizontal
        credRow.distribution = .fillEqually
        credRow.spacing = 10

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .systemFont(ofSize: 12, weight: .medium)
        statusLabel.textColor = GunnyTheme.sky
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 2
        statusLabel.text = "Mẹo: Bấm nút [📱 iPhone] trên GunnyClient PC rồi quét mã QR để tự điền cả Khoá Chủ Phòng!"

        loginButton.addTarget(self, action: #selector(tapLogin), for: .touchUpInside)

        for v in [titleLbl, subLbl, serverRow, credRow, statusLabel, loginButton] {
            card.addSubview(v)
        }

        let cardWidthRel = card.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.76)
        cardWidthRel.priority = .defaultHigh
        let cardCenterY = card.centerYAnchor.constraint(equalTo: safe.centerYAnchor)
        cardCenterY.priority = .defaultHigh

        NSLayoutConstraint.activate([
            backOfflineBtn.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            backOfflineBtn.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 14),

            bgImageView.topAnchor.constraint(equalTo: view.topAnchor),
            bgImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bgImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bgImageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            darkOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            darkOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            darkOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            darkOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            card.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            cardCenterY,
            card.topAnchor.constraint(greaterThanOrEqualTo: backOfflineBtn.bottomAnchor, constant: 6),
            cardWidthRel,
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 600),

            maleCharacterView.leadingAnchor.constraint(greaterThanOrEqualTo: safe.leadingAnchor, constant: 12),
            maleCharacterView.trailingAnchor.constraint(equalTo: card.leadingAnchor, constant: -10),
            maleCharacterView.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
            maleCharacterView.heightAnchor.constraint(equalTo: safe.heightAnchor, multiplier: 0.72),

            femaleCharacterView.leadingAnchor.constraint(equalTo: card.trailingAnchor, constant: 10),
            femaleCharacterView.trailingAnchor.constraint(lessThanOrEqualTo: safe.trailingAnchor, constant: -12),
            femaleCharacterView.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
            femaleCharacterView.heightAnchor.constraint(equalTo: safe.heightAnchor, multiplier: 0.72),

            titleLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 20),
            titleLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            titleLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),

            subLbl.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 4),
            subLbl.leadingAnchor.constraint(equalTo: titleLbl.leadingAnchor),
            subLbl.trailingAnchor.constraint(equalTo: titleLbl.trailingAnchor),

            serverRow.topAnchor.constraint(equalTo: subLbl.bottomAnchor, constant: 18),
            serverRow.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            serverRow.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            serverField.heightAnchor.constraint(equalToConstant: 42),

            credRow.topAnchor.constraint(equalTo: serverRow.bottomAnchor, constant: 12),
            credRow.leadingAnchor.constraint(equalTo: serverRow.leadingAnchor),
            credRow.trailingAnchor.constraint(equalTo: serverRow.trailingAnchor),
            usernameField.heightAnchor.constraint(equalToConstant: 42),

            statusLabel.topAnchor.constraint(equalTo: credRow.bottomAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: serverRow.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: serverRow.trailingAnchor),

            loginButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 14),
            loginButton.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            loginButton.widthAnchor.constraint(equalToConstant: 320),
            loginButton.heightAnchor.constraint(equalToConstant: 46),
            loginButton.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20)
        ])

        let tapBg = UITapGestureRecognizer(target: view, action: #selector(UIView.endEditing(_:)))
        view.addGestureRecognizer(tapBg)
    }

    private func styleInput(_ tf: UITextField, placeholder: String) {
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.88)
        tf.textColor = .white
        tf.font = .systemFont(ofSize: 14, weight: .medium)
        tf.layer.cornerRadius = 10
        tf.layer.borderWidth = 1
        tf.layer.borderColor = GunnyTheme.woodBorder.cgColor
        tf.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: GunnyTheme.textMuted.withAlphaComponent(0.6)]
        )
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 10))
        tf.leftViewMode = .always
        tf.autocorrectionType = .no
    }

    private func loadSavedDefaults() {
        let ud = UserDefaults.standard
        serverField.text = ud.string(forKey: kSavedServer) ?? "http://172.20.10.2:19082"
        usernameField.text = ud.string(forKey: kSavedUser) ?? "DucVjpPro142"
        passwordField.text = ud.string(forKey: kSavedPass) ?? "123"
    }

    @objc private func tapBackToOffline() {
        GunnySoundManager.shared.playBackClick()
        GameSession.shared.returnToOfflineMode()
    }

    @objc private func tapScanQR() {
        let scanner = QRScannerViewController()
        scanner.modalPresentationStyle = .fullScreen
        scanner.onCodeScanned = { [weak self] code in
            self?.serverField.text = code
            self?.statusLabel.textColor = GunnyTheme.emerald
            self?.statusLabel.text = "✅ Đã nhận cấu hình máy chủ từ mã QR! Bấm Đăng nhập để vào Sảnh."
        }
        present(scanner, animated: true)
    }

    @objc private func tapLogin() {
        view.endEditing(true)
        let rawServer = serverField.text ?? ""
        let user = (usernameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let pass = passwordField.text ?? ""

        guard let ep = ServerEndpointConfig.parse(rawInput: rawServer) else {
            statusLabel.textColor = GunnyTheme.crimson
            statusLabel.text = "⚠️ Vui lòng nhập đúng IP/Link hoặc quét QR từ nút [📱 iPhone]!"
            return
        }
        guard !user.isEmpty && !pass.isEmpty else {
            statusLabel.textColor = GunnyTheme.crimson
            statusLabel.text = "⚠️ Vui lòng nhập tài khoản và mật khẩu!"
            return
        }

        let ud = UserDefaults.standard
        ud.set(rawServer, forKey: kSavedServer)
        ud.set(user, forKey: kSavedUser)
        ud.set(pass, forKey: kSavedPass)

        loginButton.isEnabled = false
        statusLabel.textColor = GunnyTheme.gold
        statusLabel.text = "⏳ Đang xác thực RSA & đồng bộ dữ liệu trang bị..."

        GameSession.shared.loginWithCredentials(endpoint: ep, username: user, password: pass) { [weak self] res in
            guard let self = self else { return }
            self.loginButton.isEnabled = true
            switch res {
            case .success:
                self.statusLabel.textColor = GunnyTheme.emerald
                self.statusLabel.text = "✅ Đã xác thực! Đang mở kênh nhị phân /ws-game..."
            case .failure(let err):
                self.statusLabel.textColor = GunnyTheme.crimson
                self.statusLabel.text = "❌ \(err.localizedDescription)"
            }
        }
    }
}
