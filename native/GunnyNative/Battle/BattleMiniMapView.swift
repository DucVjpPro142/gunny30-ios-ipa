import UIKit

final class BattleMiniMapView: UIView {
    var onRequestCameraFocus: ((CGPoint) -> Void)?

    private let terrainImageView = UIImageView()
    private let dotsContainer = UIView()
    private let viewportBox = UIView()

    private var worldSize = CGSize(width: 1600, height: 1000)
    private var viewportRect = CGRect(x: 0, y: 0, width: 800, height: 420)
    private var livings: [Int: BattleLiving] = [:]
    private var activeTurnId: Int = -1

    override var intrinsicContentSize: CGSize {
        CGSize(width: 146, height: 74)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    private func setupView() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = UIColor(red: 0.05, green: 0.08, blue: 0.14, alpha: 0.84)
        layer.cornerRadius = 8
        layer.borderWidth = 1.4
        layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.75).cgColor
        clipsToBounds = true
        isUserInteractionEnabled = true
        isExclusiveTouch = true

        terrainImageView.translatesAutoresizingMaskIntoConstraints = false
        terrainImageView.contentMode = .scaleToFill
        terrainImageView.alpha = 0.86
        terrainImageView.isUserInteractionEnabled = false
        addSubview(terrainImageView)

        dotsContainer.translatesAutoresizingMaskIntoConstraints = false
        dotsContainer.backgroundColor = .clear
        dotsContainer.isUserInteractionEnabled = false
        addSubview(dotsContainer)

        viewportBox.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        viewportBox.layer.borderWidth = 1.2
        viewportBox.layer.borderColor = UIColor.white.withAlphaComponent(0.92).cgColor
        viewportBox.layer.cornerRadius = 2
        viewportBox.isUserInteractionEnabled = false
        addSubview(viewportBox)

        NSLayoutConstraint.activate([
            terrainImageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            terrainImageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            terrainImageView.topAnchor.constraint(equalTo: topAnchor),
            terrainImageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            dotsContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            dotsContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            dotsContainer.topAnchor.constraint(equalTo: topAnchor),
            dotsContainer.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleGesture(_:)))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleGesture(_:)))
        addGestureRecognizer(tap)
        addGestureRecognizer(pan)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutViewportBox()
        layoutLivingDots()
    }

    func updateTerrainImage(_ image: UIImage?) {
        terrainImageView.image = image
    }

    func updateLivings(_ livings: [Int: BattleLiving], activeTurnId: Int) {
        self.livings = livings
        self.activeTurnId = activeTurnId
        layoutLivingDots()
    }

    func updateViewport(_ rect: CGRect, worldSize: CGSize) {
        guard worldSize.width > 1, worldSize.height > 1 else { return }
        self.worldSize = worldSize
        self.viewportRect = rect
        layoutViewportBox()
    }

    private func layoutViewportBox() {
        let bw = bounds.width
        let bh = bounds.height
        guard bw > 1, bh > 1, worldSize.width > 1, worldSize.height > 1 else { return }

        let nx = max(0, min(1, viewportRect.origin.x / worldSize.width))
        let ny = max(0, min(1, viewportRect.origin.y / worldSize.height))
        let nw = max(0.08, min(1.0, viewportRect.width / worldSize.width))
        let nh = max(0.10, min(1.0, viewportRect.height / worldSize.height))

        let x = nx * bw
        let y = ny * bh
        let w = min(bw - x, nw * bw)
        let h = min(bh - y, nh * bh)
        viewportBox.frame = CGRect(x: x, y: y, width: max(8, w), height: max(6, h))
    }

    private func layoutLivingDots() {
        for sub in dotsContainer.subviews {
            sub.layer.removeAllAnimations()
            sub.removeFromSuperview()
        }
        let bw = bounds.width
        let bh = bounds.height
        guard bw > 1, bh > 1, worldSize.width > 1, worldSize.height > 1 else { return }

        let selfTeam = GameSession.shared.selfLiving?.team ?? 1
        let sorted = livings.values.filter { $0.isLiving }.sorted { $0.livingId < $1.livingId }

        for lv in sorted {
            let fx = max(0, min(1, lv.pos.x / worldSize.width))
            let fy = max(0, min(1, lv.pos.y / worldSize.height))
            let cx = fx * bw
            let cy = fy * bh

            let isActive = (lv.livingId == activeTurnId)
            let dotSize: CGFloat = isActive ? 7.0 : (lv.isSelf ? 6.0 : 5.0)
            let dot = UIView(frame: CGRect(x: cx - dotSize * 0.5, y: cy - dotSize * 0.5, width: dotSize, height: dotSize))
            dot.layer.cornerRadius = dotSize * 0.5

            if lv.isSelf {
                dot.backgroundColor = UIColor(red: 0.22, green: 0.96, blue: 0.42, alpha: 1.0)
            } else if lv.team == selfTeam && lv.isPlayer {
                dot.backgroundColor = UIColor(red: 0.26, green: 0.85, blue: 1.0, alpha: 1.0)
            } else {
                dot.backgroundColor = UIColor(red: 1.0, green: 0.28, blue: 0.30, alpha: 1.0)
            }

            if isActive {
                dot.layer.borderWidth = 1.5
                dot.layer.borderColor = UIColor.systemYellow.cgColor
                let pulse = UIView(frame: CGRect(x: cx - 5.5, y: cy - 5.5, width: 11, height: 11))
                pulse.layer.cornerRadius = 5.5
                pulse.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.35)
                pulse.layer.borderWidth = 1.2
                pulse.layer.borderColor = UIColor.systemYellow.cgColor
                dotsContainer.addSubview(pulse)

                let scaleAnim = CABasicAnimation(keyPath: "transform.scale")
                scaleAnim.fromValue = 0.85
                scaleAnim.toValue = 1.55
                scaleAnim.duration = 0.55
                scaleAnim.autoreverses = true
                scaleAnim.repeatCount = .infinity
                pulse.layer.add(scaleAnim, forKey: "activePulse")
            } else {
                dot.layer.borderWidth = 0.75
                dot.layer.borderColor = UIColor.black.withAlphaComponent(0.7).cgColor
            }

            dotsContainer.addSubview(dot)
        }
    }

    @objc private func handleGesture(_ gr: UIGestureRecognizer) {
        let bw = max(1, bounds.width)
        let bh = max(1, bounds.height)
        let loc = gr.location(in: self)
        let fx = max(0, min(1, loc.x / bw))
        let fy = max(0, min(1, loc.y / bh))
        let gunnyPt = CGPoint(x: fx * worldSize.width, y: fy * worldSize.height)
        onRequestCameraFocus?(gunnyPt)
    }
}
