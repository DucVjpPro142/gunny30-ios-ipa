import UIKit
import WebKit

private final class WeakScriptProxy: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

final class OfflineGameViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
    private let playUrl: URL
    private var webView: WKWebView!

    private let lightGen = UIImpactFeedbackGenerator(style: .light)
    private let medGen = UIImpactFeedbackGenerator(style: .medium)
    private let heavyGen = UIImpactFeedbackGenerator(style: .heavy)
    private let selGen = UISelectionFeedbackGenerator()

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    init(playUrl: URL) {
        self.playUrl = playUrl
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unused")
    }

    deinit {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "gunnyHaptic")
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "gunnyNav")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.02, green: 0.03, blue: 0.07, alpha: 1.0)

        lightGen.prepare()
        medGen.prepare()
        heavyGen.prepare()
        selGen.prepare()

        let uc = WKUserContentController()
        let proxy = WeakScriptProxy(self)
        uc.add(proxy, name: "gunnyHaptic")
        uc.add(proxy, name: "gunnyNav")

        let cfg = WKWebViewConfiguration()
        cfg.userContentController = uc
        cfg.websiteDataStore = .default()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.applicationNameForUserAgent = "GunnyMobileIPA/3.0"

        let wv = WKWebView(frame: view.bounds, configuration: cfg)
        wv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        wv.isOpaque = false
        wv.backgroundColor = view.backgroundColor
        wv.scrollView.backgroundColor = view.backgroundColor
        wv.scrollView.bounces = false
        wv.scrollView.isScrollEnabled = false
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.navigationDelegate = self
        wv.uiDelegate = self
        view.addSubview(wv)
        self.webView = wv

        buildSettingsPill()
        wv.load(URLRequest(url: playUrl, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25))
    }

    private func buildSettingsPill() {
        let btn = UIButton(type: .system)
        btn.setTitle("⚙️", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 15)
        btn.backgroundColor = UIColor(red: 0.06, green: 0.10, blue: 0.18, alpha: 0.70)
        btn.layer.cornerRadius = 15
        btn.layer.borderWidth = 1
        btn.layer.borderColor = UIColor(white: 1.0, alpha: 0.20).cgColor
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.addTarget(self, action: #selector(settingsTapped), for: .touchUpInside)
        view.addSubview(btn)

        NSLayoutConstraint.activate([
            btn.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            btn.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),
            btn.widthAnchor.constraint(equalToConstant: 32),
            btn.heightAnchor.constraint(equalToConstant: 30)
        ])
    }

    @objc private func settingsTapped() {
        let cur = LocalAssetServer.shared.snapshotConfig()
        let info = String(format: "DPR %.2fx • %d FPS • %@", cur.dprMode, cur.targetFPS, cur.aspectMode)
        let sheet = UIAlertController(title: "Gunny 3.0 Full HD", message: info, preferredStyle: .actionSheet)

        sheet.addAction(UIAlertAction(title: "💎 Độ nét: Full HD+ (3.0x)", style: .default) { [weak self] _ in
            self?.applyDpr(3.0)
        })
        sheet.addAction(UIAlertAction(title: "✨ Độ nét: HD (2.0x)", style: .default) { [weak self] _ in
            self?.applyDpr(2.0)
        })
        sheet.addAction(UIAlertAction(title: "⚡ Độ nét: Nhẹ (1.25x)", style: .default) { [weak self] _ in
            self?.applyDpr(1.25)
        })
        let nextAspect = (cur.aspectMode == "5:3") ? "stretch" : "5:3"
        let aspectLabel = (nextAspect == "stretch") ? "📱 Chuyển sang Tràn viền" : "🎯 Chuyển sang 5:3 Chuẩn + Phím"
        sheet.addAction(UIAlertAction(title: aspectLabel, style: .default) { [weak self] _ in
            self?.applyAspect(nextAspect)
        })
        sheet.addAction(UIAlertAction(title: "🔄 Tải lại game", style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.webView.load(URLRequest(url: self.playUrl, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25))
        })
        sheet.addAction(UIAlertAction(title: "🚪 Về màn hình chọn máy chủ", style: .destructive) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        sheet.addAction(UIAlertAction(title: "Đóng", style: .cancel))

        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: 24, y: 24, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func applyDpr(_ dpr: Double) {
        LocalAssetServer.shared.configure { $0.dprMode = dpr }
        let js = "window.__GUNNY_DPR = \(String(format: "%.2f", dpr)); window.dispatchEvent(new Event('resize'));"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    private func applyAspect(_ mode: String) {
        LocalAssetServer.shared.configure { $0.aspectMode = mode }
        let css = (mode == "stretch")
            ? "s.style.width='100vw';s.style.height='100vh';"
            : "s.style.width='min(100vw,calc(100vh*5/3))';s.style.height='min(100vh,calc(100vw*3/5))';"
        let js = "var s=document.getElementById('stage');if(s){\(css)}window.dispatchEvent(new Event('resize'));"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "gunnyHaptic" {
            let style = (message.body as? String) ?? "light"
            switch style {
            case "heavy": heavyGen.impactOccurred(); heavyGen.prepare()
            case "medium": medGen.impactOccurred(); medGen.prepare()
            case "select": selGen.selectionChanged(); selGen.prepare()
            default: lightGen.impactOccurred(); lightGen.prepare()
            }
        } else if message.name == "gunnyNav", let cmd = message.body as? String {
            if cmd == "disconnect" { dismiss(animated: true) }
            else if cmd == "reload" { webView.reload() }
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url { webView.load(URLRequest(url: url)) }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: "Gunny 3.0", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "Gunny 3.0", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Huỷ", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "Đồng ý", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }
}
