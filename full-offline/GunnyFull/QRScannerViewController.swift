import UIKit
import AVFoundation

final class QRScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onScannedUrl: ((String) -> Void)?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasDelivered = false

    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureCamera()
        buildOverlayBar()
    }

    private func configureCamera() {
        guard let cam = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: cam),
              session.canAddInput(input) else {
            showFallbackMessage("Thiết bị không mở được Camera — hãy nhập IP hoặc dán Link ở màn hình trước.")
            return
        }
        session.addInput(input)

        let meta = AVCaptureMetadataOutput()
        guard session.canAddOutput(meta) else { return }
        session.addOutput(meta)
        meta.setMetadataObjectsDelegate(self, queue: .main)
        if meta.availableMetadataObjectTypes.contains(.qr) {
            meta.metadataObjectTypes = [.qr]
        }

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer
        updatePreviewOrientation()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
        updatePreviewOrientation()
    }

    private func updatePreviewOrientation() {
        guard let conn = previewLayer?.connection, conn.isVideoOrientationSupported else { return }
        let sceneOri = UIApplication.shared.windows.first?.windowScene?.interfaceOrientation ?? .landscapeRight
        conn.videoOrientation = (sceneOri == .landscapeLeft) ? .landscapeLeft : .landscapeRight
    }

    private func buildOverlayBar() {
        let hint = UILabel()
        hint.text = "  Hướng camera vào Mã QR (4G/Cloudflare hoặc LAN) trên PC  "
        hint.textColor = UIColor(red: 0.99, green: 0.88, blue: 0.28, alpha: 1)
        hint.backgroundColor = UIColor(white: 0.05, alpha: 0.82)
        hint.font = .boldSystemFont(ofSize: 13.5)
        hint.textAlignment = .center
        hint.layer.cornerRadius = 10
        hint.clipsToBounds = true
        hint.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hint)

        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("✕ Đóng", for: .normal)
        closeBtn.setTitleColor(.white, for: .normal)
        closeBtn.titleLabel?.font = .boldSystemFont(ofSize: 14)
        closeBtn.backgroundColor = UIColor(red: 0.75, green: 0.12, blue: 0.22, alpha: 0.92)
        closeBtn.layer.cornerRadius = 10
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(closeBtn)

        NSLayoutConstraint.activate([
            hint.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 14),
            hint.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hint.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, multiplier: 0.76),
            hint.heightAnchor.constraint(equalToConstant: 36),

            closeBtn.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 14),
            closeBtn.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            closeBtn.widthAnchor.constraint(equalToConstant: 88),
            closeBtn.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    private func showFallbackMessage(_ msg: String) {
        let lbl = UILabel()
        lbl.text = msg
        lbl.textColor = .white
        lbl.numberOfLines = 0
        lbl.textAlignment = .center
        lbl.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            lbl.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            lbl.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.75)
        ])
    }

    @objc private func closeTapped() {
        session.stopRunning()
        dismiss(animated: true)
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !hasDelivered,
              let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let raw = readable.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
              raw.lowercased().hasPrefix("http") else {
            return
        }
        hasDelivered = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        session.stopRunning()
        dismiss(animated: true) { [weak self] in
            self?.onScannedUrl?(raw)
        }
    }
}
