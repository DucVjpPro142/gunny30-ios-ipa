import UIKit

enum GunnyTheme {
    static let bgDeep = UIColor(red: 0.05, green: 0.07, blue: 0.13, alpha: 1.0)
    static let panelBg = UIColor(red: 0.10, green: 0.13, blue: 0.22, alpha: 0.94)
    static let cardBg = UIColor(red: 0.14, green: 0.18, blue: 0.29, alpha: 0.95)
    static let gold = UIColor(red: 1.00, green: 0.80, blue: 0.24, alpha: 1.0)
    static let amber = UIColor(red: 0.95, green: 0.52, blue: 0.14, alpha: 1.0)
    static let crimson = UIColor(red: 0.86, green: 0.22, blue: 0.24, alpha: 1.0)
    static let emerald = UIColor(red: 0.16, green: 0.76, blue: 0.44, alpha: 1.0)
    static let sky = UIColor(red: 0.26, green: 0.72, blue: 0.98, alpha: 1.0)
    static let textMuted = UIColor(white: 0.72, alpha: 1.0)

    static func makePanel(corner: CGFloat = 16, borderGold: Bool = false) -> UIView {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.backgroundColor = panelBg
        v.layer.cornerRadius = corner
        v.layer.borderWidth = 1.2
        v.layer.borderColor = (borderGold ? gold.withAlphaComponent(0.45) : UIColor(white: 1.0, alpha: 0.12)).cgColor
        return v
    }

    static func makeActionButton(title: String, bg: UIColor, fontSize: CGFloat = 14) -> UIButton {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: fontSize, weight: .heavy)
        b.backgroundColor = bg
        b.layer.cornerRadius = 11
        b.layer.borderWidth = 1.2
        b.layer.borderColor = UIColor(white: 1.0, alpha: 0.25).cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 9, left: 14, bottom: 9, right: 14)
        return b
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
