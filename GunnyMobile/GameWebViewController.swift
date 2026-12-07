import UIKit
import WebKit

final class GameWebViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
    private let entryUrl: URL
    private var webView: WKWebView!

    private let lightGen = UIImpactFeedbackGenerator(style: .light)
    private let medGen = UIImpactFeedbackGenerator(style: .medium)
    private let heavyGen = UIImpactFeedbackGenerator(style: .heavy)
    private let selGen = UISelectionFeedbackGenerator()

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    init(entryUrl: URL) {
        self.entryUrl = entryUrl
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unused")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.06, blue: 0.11, alpha: 1.0)

        lightGen.prepare()
        medGen.prepare()
        heavyGen.prepare()
        selGen.prepare()

        let uc = WKUserContentController()
        uc.add(self, name: "gunnyHaptic")
        uc.add(self, name: "gunnyNav")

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

        buildCornerServerButton()
        wv.load(URLRequest(url: entryUrl, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 25))
    }

    private func buildCornerServerButton() {
        let menuBtn = UIButton(type: .system)
        menuBtn.setTitle("⇄ Máy Chủ", for: .normal)
        menuBtn.setTitleColor(UIColor(white: 0.92, alpha: 0.85), for: .normal)
        menuBtn.titleLabel?.font = .boldSystemFont(ofSize: 11)
        menuBtn.backgroundColor = UIColor(red: 0.06, green: 0.10, blue: 0.20, alpha: 0.72)
        menuBtn.layer.cornerRadius = 12
        menuBtn.layer.borderWidth = 1
        menuBtn.layer.borderColor = UIColor(white: 1.0, alpha: 0.18).cgColor
        menuBtn.translatesAutoresizingMaskIntoConstraints = false
        menuBtn.addTarget(self, action: #selector(serverMenuTapped), for: .touchUpInside)
        view.addSubview(menuBtn)

        NSLayoutConstraint.activate([
            menuBtn.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            menuBtn.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),
            menuBtn.widthAnchor.constraint(equalToConstant: 76),
            menuBtn.heightAnchor.constraint(equalToConstant: 24)
        ])
    }

    @objc private func serverMenuTapped() {
        let sheet = UIAlertController(title: "Gunny 3.0 Mobile", message: entryUrl.host, preferredStyle: .alert)
        sheet.addAction(UIAlertAction(title: "🔄 Tải Lại Trang Game", style: .default) { [weak self] _ in
            self?.webView.reload()
        })
        sheet.addAction(UIAlertAction(title: "📡 Đổi IP / Link Máy Chủ", style: .destructive) { [weak self] _ in
            self?.webView.configuration.userContentController.removeScriptMessageHandler(forName: "gunnyHaptic")
            self?.webView.configuration.userContentController.removeScriptMessageHandler(forName: "gunnyNav")
            self?.dismiss(animated: true)
        })
        sheet.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(sheet, animated: true)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "gunnyHaptic" {
            let kind = (message.body as? String) ?? "light"
            switch kind {
            case "heavy":
                heavyGen.impactOccurred()
                heavyGen.prepare()
            case "medium":
                medGen.impactOccurred()
                medGen.prepare()
            case "selection":
                selGen.selectionChanged()
                selGen.prepare()
            default:
                lightGen.impactOccurred()
                lightGen.prepare()
            }
        } else if message.name == "gunnyNav" {
            serverMenuTapped()
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        let ac = UIAlertController(title: "Gunny 3.0", message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(ac, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let targetUrl = navigationAction.request.url {
            webView.load(URLRequest(url: targetUrl))
        }
        return nil
    }
}
