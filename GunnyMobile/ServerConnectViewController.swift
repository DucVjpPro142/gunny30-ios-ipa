import UIKit

final class ServerConnectViewController: UIViewController {
    private let savedUrlKey = "gunny30_last_url"
    private let urlField = UITextField()
    private let statusLabel = UILabel()
    private let playButton = UIButton(type: .system)

    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.055, green: 0.08, blue: 0.15, alpha: 1.0)
        setupCardUi()

        let previous = UserDefaults.standard.string(forKey: savedUrlKey) ?? "http://172.20.10.2:19082/"
        urlField.text = previous
    }

    private func setupCardUi() {
        let card = UIView()
        card.backgroundColor = UIColor(red: 0.09, green: 0.13, blue: 0.23, alpha: 0.96)
        card.layer.cornerRadius = 18
        card.layer.borderWidth = 1.2
        card.layer.borderColor = UIColor(red: 0.98, green: 0.80, blue: 0.08, alpha: 0.45).cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        let titleLbl = UILabel()
        titleLbl.text = "GUNNY 3.0 MOBILE — CLIENT iOS (.IPA)"
        titleLbl.textColor = UIColor(red: 0.98, green: 0.80, blue: 0.08, alpha: 1.0)
        titleLbl.font = .boldSystemFont(ofSize: 19)
        titleLbl.textAlignment = .center

        let subLbl = UILabel()
        subLbl.text = "Kết nối Wi-Fi / Hotspot iPhone (~1ms) hoặc Link 4G/5G Cloudflare • Tích hợp Tay Cầm Cảm Ứng & Vạch Căn"
        subLbl.textColor = UIColor(red: 0.65, green: 0.85, blue: 0.98, alpha: 1.0)
        subLbl.font = .systemFont(ofSize: 12.5, weight: .medium)
        subLbl.textAlignment = .center
        subLbl.numberOfLines = 2

        urlField.placeholder = "Nhập IP:19082 hoặc dán nguyên Link Mời / Chủ Phòng..."
        urlField.backgroundColor = UIColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 1.0)
        urlField.textColor = UIColor(red: 0.99, green: 0.90, blue: 0.45, alpha: 1.0)
        urlField.font = .monospacedSystemFont(ofSize: 13.5, weight: .semibold)
        urlField.layer.cornerRadius = 10
        urlField.layer.borderWidth = 1
        urlField.layer.borderColor = UIColor(white: 1.0, alpha: 0.22).cgColor
        urlField.autocapitalizationType = .none
        urlField.autocorrectionType = .no
        urlField.keyboardType = .URL
        urlField.clearButtonMode = .whileEditing
        let padView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 40))
        urlField.leftView = padView
        urlField.leftViewMode = .always

        let qrBtn = makeActionBtn(
            title: "📷 Quét Mã QR Trên PC",
            bg: UIColor(red: 0.02, green: 0.52, blue: 0.78, alpha: 1.0),
            fg: .white,
            action: #selector(scanQrTapped)
        )
        let pasteBtn = makeActionBtn(
            title: "📋 Dán Link Đã Copy",
            bg: UIColor(red: 0.20, green: 0.27, blue: 0.40, alpha: 1.0),
            fg: .white,
            action: #selector(pasteUrlTapped)
        )
        let pingBtn = makeActionBtn(
            title: "📡 Kiểm Tra Ping",
            bg: UIColor(red: 0.06, green: 0.46, blue: 0.43, alpha: 1.0),
            fg: .white,
            action: #selector(checkPingTapped)
        )

        let rowBtns = UIStackView(arrangedSubviews: [qrBtn, pasteBtn, pingBtn])
        rowBtns.axis = .horizontal
        rowBtns.distribution = .fillEqually
        rowBtns.spacing = 10

        playButton.setTitle("▶ VÀO GAME GUNNY 3.0 NGAY", for: .normal)
        playButton.setTitleColor(.black, for: .normal)
        playButton.titleLabel?.font = .boldSystemFont(ofSize: 16)
        playButton.backgroundColor = UIColor(red: 0.95, green: 0.72, blue: 0.06, alpha: 1.0)
        playButton.layer.cornerRadius = 12
        playButton.addTarget(self, action: #selector(launchGameTapped), for: .touchUpInside)

        statusLabel.text = "💡 Trên PC mở GunnyClient.exe -> bấm nút [📱 iPhone] -> bấm [📷 Quét Mã QR Trên PC] để vào thẳng!"
        statusLabel.textColor = UIColor(white: 0.82, alpha: 1.0)
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 2

        let vStack = UIStackView(arrangedSubviews: [titleLbl, subLbl, urlField, rowBtns, playButton, statusLabel])
        vStack.axis = .vertical
        vStack.spacing = 12
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.widthAnchor.constraint(equalTo: view.safeAreaLayoutGuide.widthAnchor, multiplier: 0.86),
            urlField.heightAnchor.constraint(equalToConstant: 42),
            rowBtns.heightAnchor.constraint(equalToConstant: 40),
            playButton.heightAnchor.constraint(equalToConstant: 46),

            vStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            vStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            vStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            vStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
        ])
    }

    private func makeActionBtn(title: String, bg: UIColor, fg: UIColor, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setTitleColor(fg, for: .normal)
        b.titleLabel?.font = .boldSystemFont(ofSize: 13)
        b.backgroundColor = bg
        b.layer.cornerRadius = 10
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func normalizedUrl() -> URL? {
        var raw = (urlField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { return nil }
        if !raw.lowercased().hasPrefix("http://") && !raw.lowercased().hasPrefix("https://") {
            if !raw.contains(":") && !raw.contains(".trycloudflare.com") {
                raw += ":19082"
            }
            raw = (raw.contains(".trycloudflare.com") ? "https://" : "http://") + raw
        }
        return URL(string: raw)
    }

    @objc private func scanQrTapped() {
        view.endEditing(true)
        let scanner = QRScannerViewController()
        scanner.modalPresentationStyle = .fullScreen
        scanner.onScannedUrl = { [weak self] scanned in
            guard let self = self else { return }
            self.urlField.text = scanned
            UserDefaults.standard.set(scanned, forKey: self.savedUrlKey)
            self.statusLabel.textColor = UIColor(red: 0.29, green: 0.87, blue: 0.50, alpha: 1.0)
            self.statusLabel.text = "✅ Đã nhận cấu hình từ Mã QR! Đang mở Gunny 3.0..."
            self.launchGameTapped()
        }
        present(scanner, animated: true)
    }

    @objc private func pasteUrlTapped() {
        if let str = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !str.isEmpty {
            urlField.text = str
            statusLabel.textColor = UIColor(red: 0.40, green: 0.90, blue: 0.98, alpha: 1.0)
            statusLabel.text = "📋 Đã dán đường dẫn từ bộ nhớ tạm! Bấm VÀO GAME để bắt đầu."
        }
    }

    @objc private func checkPingTapped() {
        view.endEditing(true)
        guard let base = normalizedUrl(),
              var comp = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            statusLabel.textColor = .systemRed
            statusLabel.text = "⚠️ Địa chỉ máy chủ không hợp lệ!"
            return
        }
        comp.path = "/__gunny_health"
        comp.query = nil
        guard let healthUrl = comp.url else { return }

        statusLabel.textColor = .lightGray
        statusLabel.text = "⏳ Đang kiểm tra kết nối tới \(base.host ?? "")..."
        let t0 = CFAbsoluteTimeGetCurrent()

        var req = URLRequest(url: healthUrl, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
        req.httpMethod = "GET"
        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let err = err {
                    self.statusLabel.textColor = UIColor(red: 0.98, green: 0.45, blue: 0.45, alpha: 1.0)
                    self.statusLabel.text = "⚠️ Không kết nối được (\(err.localizedDescription)). Kiểm tra PC đã bật Gunny chưa!"
                    return
                }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200, let data = data, let s = String(data: data, encoding: .utf8), s.contains("gunny") {
                    self.statusLabel.textColor = UIColor(red: 0.29, green: 0.87, blue: 0.50, alpha: 1.0)
                    self.statusLabel.text = "✅ Máy chủ Gunny 3.0 sẵn sàng! Độ trễ Ping: \(ms) ms."
                } else {
                    self.statusLabel.textColor = .orange
                    self.statusLabel.text = "⚠️ Phản hồi lạ (HTTP \(code)) — hãy kiểm tra lại cổng 19082."
                }
            }
        }.resume()
    }

    @objc private func launchGameTapped() {
        view.endEditing(true)
        guard let url = normalizedUrl() else {
            statusLabel.textColor = .systemRed
            statusLabel.text = "⚠️ Vui lòng nhập IP/Link máy chủ hoặc Quét Mã QR trước!"
            return
        }
        UserDefaults.standard.set(url.absoluteString, forKey: savedUrlKey)
        let gameVc = GameWebViewController(entryUrl: url)
        present(gameVc, animated: true)
    }
}
