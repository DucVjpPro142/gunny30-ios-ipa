import UIKit
import AVFoundation

final class QRScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCodeScanned: ((String) -> Void)?

    private let captureSession = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var didCapture = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              captureSession.canAddInput(input) else {
            showFallbackMessage("Thiết bị không hỗ trợ Camera quét QR.")
            return
        }
        captureSession.addInput(input)

        let output = AVCaptureMetadataOutput()
        if captureSession.canAddOutput(output) {
            captureSession.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            output.metadataObjectTypes = [.qr]
        }

        let layer = AVCaptureVideoPreviewLayer(session: captureSession)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(closeBtn)

        let hintLbl = UILabel()
        hintLbl.translatesAutoresizingMaskIntoConstraints = false
        hintLbl.text = "Đưa camera vào mã QR ở nút [📱 iPhone] trên GunnyClient PC"
        hintLbl.textColor = .white
        hintLbl.font = .systemFont(ofSize: 14, weight: .bold)
        hintLbl.backgroundColor = UIColor(white: 0, alpha: 0.65)
        hintLbl.layer.cornerRadius = 8
        hintLbl.clipsToBounds = true
        hintLbl.textAlignment = .center
        view.addSubview(hintLbl)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            closeBtn.topAnchor.constraint(equalTo: safe.topAnchor, constant: 14),
            closeBtn.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            hintLbl.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hintLbl.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -20),
            hintLbl.widthAnchor.constraint(lessThanOrEqualTo: safe.widthAnchor, multiplier: 0.85)
        ])

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.captureSession.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
        if let conn = previewLayer?.connection, conn.isVideoOrientationSupported {
            let sceneOrient = view.window?.windowScene?.interfaceOrientation ?? .landscapeRight
            conn.videoOrientation = (sceneOrient == .landscapeLeft) ? .landscapeLeft : .landscapeRight
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if captureSession.isRunning {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.captureSession.stopRunning()
            }
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !didCapture,
              let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let val = obj.stringValue, !val.isEmpty else { return }
        didCapture = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss(animated: true) { [weak self] in
            self?.onCodeScanned?(val)
        }
    }

    private func showFallbackMessage(_ text: String) {
        let lbl = UILabel()
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.text = text
        lbl.textColor = .white
        view.addSubview(lbl)
        let btn = GunnyTheme.makeActionButton(title: "Đóng", bg: GunnyTheme.crimson)
        btn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(btn)
        NSLayoutConstraint.activate([
            lbl.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            lbl.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            btn.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            btn.topAnchor.constraint(equalTo: lbl.bottomAnchor, constant: 16)
        ])
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}
