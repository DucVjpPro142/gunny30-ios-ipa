import UIKit

private final class GunnyGradientOverlayView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

    func configure(colors: [UIColor], locations: [NSNumber] = [0.0, 0.55, 1.0]) {
        guard let gl = layer as? CAGradientLayer else { return }
        gl.colors = colors.map { $0.cgColor }
        gl.locations = locations
        gl.startPoint = CGPoint(x: 0.5, y: 0.0)
        gl.endPoint = CGPoint(x: 0.5, y: 1.0)
    }
}

enum GunnyTheme {
    // Gunny 3.0 Hoàng Kim / Hổ Phách / Nâu Gỗ Ấm
    static let bgDeep = UIColor(red: 0.11, green: 0.06, blue: 0.04, alpha: 1.0)
    static let panelBg = UIColor(red: 0.17, green: 0.10, blue: 0.06, alpha: 0.94)
    static let cardBg = UIColor(red: 0.24, green: 0.15, blue: 0.09, alpha: 0.95)
    static let woodWarm = UIColor(red: 0.31, green: 0.19, blue: 0.11, alpha: 0.96)
    static let woodBorder = UIColor(red: 0.62, green: 0.43, blue: 0.22, alpha: 0.72)

    static let gold = UIColor(red: 1.00, green: 0.82, blue: 0.28, alpha: 1.0)
    static let amber = UIColor(red: 0.93, green: 0.50, blue: 0.12, alpha: 1.0)
    static let crimson = UIColor(red: 0.84, green: 0.22, blue: 0.20, alpha: 1.0)
    static let emerald = UIColor(red: 0.16, green: 0.74, blue: 0.42, alpha: 1.0)
    static let sky = UIColor(red: 0.24, green: 0.68, blue: 0.95, alpha: 1.0)
    static let textMuted = UIColor(red: 0.82, green: 0.74, blue: 0.62, alpha: 1.0)

    static func makePanel(corner: CGFloat = 16, borderGold: Bool = false) -> UIView {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.backgroundColor = panelBg
        v.layer.cornerRadius = corner
        v.layer.borderWidth = borderGold ? 1.5 : 1.15
        v.layer.borderColor = (borderGold ? gold.withAlphaComponent(0.75) : woodBorder).cgColor
        return v
    }

    static func makeActionButton(title: String, bg: UIColor, fontSize: CGFloat = 14) -> UIButton {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: fontSize, weight: .heavy)
        b.titleLabel?.lineBreakMode = .byTruncatingTail
        b.backgroundColor = bg
        b.layer.cornerRadius = 11
        b.layer.borderWidth = 1.2
        b.layer.borderColor = UIColor(red: 1.0, green: 0.88, blue: 0.62, alpha: 0.34).cgColor
        b.layer.shadowColor = UIColor.black.cgColor
        b.layer.shadowOpacity = 0.28
        b.layer.shadowRadius = 4
        b.layer.shadowOffset = CGSize(width: 0, height: 2)
        b.contentEdgeInsets = UIEdgeInsets(top: 9, left: 14, bottom: 9, right: 14)

        let topRim = UIView()
        topRim.translatesAutoresizingMaskIntoConstraints = false
        topRim.isUserInteractionEnabled = false
        topRim.backgroundColor = UIColor(white: 1.0, alpha: 0.32)
        topRim.layer.cornerRadius = 1
        b.addSubview(topRim)
        NSLayoutConstraint.activate([
            topRim.topAnchor.constraint(equalTo: b.topAnchor, constant: 1.5),
            topRim.leadingAnchor.constraint(equalTo: b.leadingAnchor, constant: 8),
            topRim.trailingAnchor.constraint(equalTo: b.trailingAnchor, constant: -8),
            topRim.heightAnchor.constraint(equalToConstant: 1.5)
        ])
        return b
    }

    static func makeBuildingCard(
        title: String,
        subtitle: String,
        badge: String? = nil,
        imageName: String,
        accent: UIColor = gold
    ) -> UIView {
        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = woodWarm
        card.layer.cornerRadius = 13
        card.clipsToBounds = true
        card.layer.borderWidth = 1.4
        card.layer.borderColor = accent.withAlphaComponent(0.78).cgColor

        let bgImageView = UIImageView()
        bgImageView.translatesAutoresizingMaskIntoConstraints = false
        bgImageView.contentMode = .scaleAspectFill
        bgImageView.clipsToBounds = true
        bgImageView.isUserInteractionEnabled = false
        bgImageView.image = AssetManager.shared.bundledUIImage(named: imageName)
        card.addSubview(bgImageView)

        let gradient = GunnyGradientOverlayView()
        gradient.translatesAutoresizingMaskIntoConstraints = false
        gradient.isUserInteractionEnabled = false
        gradient.configure(
            colors: [
                UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.22),
                UIColor(red: 0.10, green: 0.05, blue: 0.02, alpha: 0.56),
                UIColor(red: 0.07, green: 0.03, blue: 0.01, alpha: 0.90)
            ],
            locations: [0.0, 0.48, 1.0]
        )
        card.addSubview(gradient)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.isUserInteractionEnabled = false
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 13, weight: .black)
        titleLbl.textColor = gold
        titleLbl.adjustsFontSizeToFitWidth = true
        titleLbl.minimumScaleFactor = 0.72
        titleLbl.layer.shadowColor = UIColor.black.cgColor
        titleLbl.layer.shadowOpacity = 0.85
        titleLbl.layer.shadowRadius = 2
        titleLbl.layer.shadowOffset = CGSize(width: 0, height: 1)
        card.addSubview(titleLbl)

        let subLbl = UILabel()
        subLbl.translatesAutoresizingMaskIntoConstraints = false
        subLbl.isUserInteractionEnabled = false
        subLbl.text = subtitle
        subLbl.font = .systemFont(ofSize: 10, weight: .semibold)
        subLbl.textColor = UIColor(white: 0.94, alpha: 1.0)
        subLbl.adjustsFontSizeToFitWidth = true
        subLbl.minimumScaleFactor = 0.75
        card.addSubview(subLbl)

        NSLayoutConstraint.activate([
            bgImageView.topAnchor.constraint(equalTo: card.topAnchor),
            bgImageView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            bgImageView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            bgImageView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            gradient.topAnchor.constraint(equalTo: card.topAnchor),
            gradient.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            gradient.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            gradient.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            subLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 8),
            subLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
            subLbl.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),

            titleLbl.leadingAnchor.constraint(equalTo: subLbl.leadingAnchor),
            titleLbl.trailingAnchor.constraint(equalTo: subLbl.trailingAnchor),
            titleLbl.bottomAnchor.constraint(equalTo: subLbl.topAnchor, constant: -1)
        ])

        if let badge = badge, !badge.isEmpty {
            let badgeLbl = UILabel()
            badgeLbl.translatesAutoresizingMaskIntoConstraints = false
            badgeLbl.isUserInteractionEnabled = false
            badgeLbl.text = " \(badge) "
            badgeLbl.font = .systemFont(ofSize: 9, weight: .black)
            badgeLbl.textColor = UIColor(red: 0.12, green: 0.06, blue: 0.02, alpha: 1.0)
            badgeLbl.backgroundColor = accent
            badgeLbl.layer.cornerRadius = 6
            badgeLbl.clipsToBounds = true
            card.addSubview(badgeLbl)
            NSLayoutConstraint.activate([
                badgeLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 6),
                badgeLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -6),
                badgeLbl.heightAnchor.constraint(equalToConstant: 15)
            ])
        }

        return card
    }

    static func formatNumber(_ value: Int) -> String {
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        fmt.groupingSeparator = "."
        return fmt.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func qualityColor(_ q: Int) -> UIColor {
        switch q {
        case 5: return UIColor(red: 1.0, green: 0.62, blue: 0.12, alpha: 1.0)
        case 4: return UIColor(red: 0.80, green: 0.38, blue: 1.0, alpha: 1.0)
        case 3: return UIColor(red: 0.28, green: 0.72, blue: 1.0, alpha: 1.0)
        case 2: return UIColor(red: 0.30, green: 0.90, blue: 0.45, alpha: 1.0)
        default: return .white
        }
    }
}
