import UIKit

/// Sân khấu chuẩn Flash 1000x600 căn giữa màn hình iPhone/iPad với nền mở rộng tràn 2 rìa.
final class FlashStageContainerView: UIView {
    static let stageSize = CGSize(width: 1000, height: 600)

    let backdropView = UIImageView()
    let backdropTintView = UIView()
    let stageView = UIView()

    /// Bật `true` ở Battle HUD để phần trống trên sân khấu cho phép chạm xuyên xuống `SKView` (pan/pinch bản đồ).
    var passThroughEmptyTouches: Bool = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupHierarchy()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupHierarchy()
    }

    private func setupHierarchy() {
        backgroundColor = GunnyTheme.bgDeep

        backdropView.contentMode = .scaleAspectFill
        backdropView.clipsToBounds = true
        backdropView.isUserInteractionEnabled = false
        addSubview(backdropView)

        backdropTintView.backgroundColor = UIColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 0.35)
        backdropTintView.isUserInteractionEnabled = false
        addSubview(backdropTintView)

        stageView.bounds = CGRect(origin: .zero, size: Self.stageSize)
        stageView.clipsToBounds = true
        addSubview(stageView)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        backdropView.frame = bounds
        backdropTintView.frame = bounds

        guard bounds.width > 0, bounds.height > 0 else { return }
        let scale = min(bounds.width / Self.stageSize.width, bounds.height / Self.stageSize.height)
        stageView.bounds = CGRect(origin: .zero, size: Self.stageSize)
        stageView.center = CGPoint(x: bounds.midX, y: bounds.midY)
        stageView.transform = CGAffineTransform(scaleX: scale, y: scale)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        if passThroughEmptyTouches && (hit === self || hit === stageView || hit === backdropView || hit === backdropTintView) {
            return nil
        }
        return hit
    }
}

/// Nút bấm dùng ảnh bitmap SWF gốc: tự phát âm "008", phóng nhẹ 1.04x & toả sáng vàng khi chạm.
final class FlashSpriteButton: UIButton {
    private let normalKey: String
    private let highlightKey: String?

    init(normalKey: String, highlightKey: String? = nil, title: String? = nil) {
        self.normalKey = normalKey
        self.highlightKey = highlightKey
        super.init(frame: .zero)
        configure(title: title)
    }

    required init?(coder: NSCoder) {
        self.normalKey = ""
        self.highlightKey = nil
        super.init(coder: coder)
        configure(title: nil)
    }

    private func configure(title: String?) {
        adjustsImageWhenHighlighted = false
        imageView?.contentMode = .scaleAspectFit
        contentHorizontalAlignment = .fill
        contentVerticalAlignment = .fill

        let normalImg = AssetManager.shared.swfImage(normalKey)
        let hiImg = highlightKey.flatMap { AssetManager.shared.swfImage($0) }

        if let title = title, !title.isEmpty {
            setBackgroundImage(normalImg, for: .normal)
            if let hiImg = hiImg {
                setBackgroundImage(hiImg, for: .highlighted)
                setBackgroundImage(hiImg, for: .selected)
            }
            setTitle(title, for: .normal)
            setTitleColor(.white, for: .normal)
            titleLabel?.font = .systemFont(ofSize: 13, weight: .black)
        } else {
            setImage(normalImg, for: .normal)
            if let hiImg = hiImg {
                setImage(hiImg, for: .highlighted)
                setImage(hiImg, for: .selected)
            }
        }

        addTarget(self, action: #selector(handleTouchDown), for: .touchDown)
        addTarget(self, action: #selector(handleTouchRelease), for: [.touchUpInside, .touchUpOutside, .touchCancel])
    }

    func updateSpriteKeys(normalKey: String, highlightKey: String? = nil) {
        let normalImg = AssetManager.shared.swfImage(normalKey)
        let hiImg = highlightKey.flatMap { AssetManager.shared.swfImage($0) }
        if title(for: .normal)?.isEmpty == false {
            setBackgroundImage(normalImg, for: .normal)
            setBackgroundImage(hiImg, for: .highlighted)
            setBackgroundImage(hiImg, for: .selected)
        } else {
            setImage(normalImg, for: .normal)
            setImage(hiImg, for: .highlighted)
            setImage(hiImg, for: .selected)
        }
    }

    @objc private func handleTouchDown() {
        GunnySoundManager.shared.play(id: "008")
        UIView.animate(withDuration: 0.08, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.transform = CGAffineTransform(scaleX: 1.04, y: 1.04)
            self.layer.shadowColor = GunnyTheme.gold.cgColor
            self.layer.shadowOpacity = 0.90
            self.layer.shadowRadius = 8
            self.layer.shadowOffset = .zero
        }
    }

    @objc private func handleTouchRelease() {
        UIView.animate(withDuration: 0.12, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.transform = .identity
            self.layer.shadowOpacity = 0
        }
    }
}

/// Hiển thị chuỗi số ghép từ từng ảnh chữ số SWF (`0..9`, `-`, `+`), hỗ trợ canh giữa hoặc phải.
final class FlashBitmapNumberView: UIView {
    var prefix: String
    var suffix: String
    var alignment: NSTextAlignment
    var digitSpacing: CGFloat
    var fallbackTintColor: UIColor = GunnyTheme.gold

    private var currentText: String = "0"
    private var digitViews: [UIView] = []

    init(
        prefix: String,
        suffix: String = ".png",
        alignment: NSTextAlignment = .center,
        digitSpacing: CGFloat = 0
    ) {
        self.prefix = prefix
        self.suffix = suffix
        self.alignment = alignment
        self.digitSpacing = digitSpacing
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        self.prefix = ""
        self.suffix = ".png"
        self.alignment = .center
        self.digitSpacing = 0
        super.init(coder: coder)
        isUserInteractionEnabled = false
    }

    func setValue(_ value: Int, showPlusSign: Bool = false) {
        let sign = value > 0 && showPlusSign ? "+" : ""
        setText("\(sign)\(value)")
    }

    override var intrinsicContentSize: CGSize {
        let h = bounds.height > 2 ? bounds.height : 24.0
        var totalW: CGFloat = 0
        for v in digitViews {
            if let iv = v as? UIImageView, let sz = iv.image?.size, sz.height > 0 {
                totalW += max(8, sz.width * (h / sz.height))
            } else {
                totalW += h * 0.62
            }
        }
        totalW += max(0, CGFloat(digitViews.count - 1)) * digitSpacing
        return CGSize(width: max(12, totalW), height: h)
    }

    func setText(_ text: String) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        currentText = cleaned.isEmpty ? "0" : cleaned
        rebuildViews()
        invalidateIntrinsicContentSize()
    }

    private func bitmapForChar(_ ch: Character) -> UIImage? {
        if ch.isNumber {
            let primary = "\(prefix)\(ch)\(suffix)"
            if let img = AssetManager.shared.swfImage(primary) {
                return img
            }
            let alt = "\(prefix)\(ch)asset.png"
            if alt != primary, let img = AssetManager.shared.swfImage(alt) {
                return img
            }
            let alt2 = "\(prefix)_\(ch).png"
            if alt2 != primary, let img = AssetManager.shared.swfImage(alt2) {
                return img
            }
        } else if ch == "+" {
            for cand in ["\(prefix)plus\(suffix)", "\(prefix)+asset.png", "\(prefix)+.png"] {
                if let img = AssetManager.shared.swfImage(cand) { return img }
            }
        } else if ch == "-" {
            for cand in ["\(prefix)minus\(suffix)", "\(prefix)-asset.png", "\(prefix)-.png"] {
                if let img = AssetManager.shared.swfImage(cand) { return img }
            }
        }
        return nil
    }

    private func rebuildViews() {
        for v in digitViews {
            v.removeFromSuperview()
        }
        digitViews.removeAll()

        for ch in currentText {
            if let img = bitmapForChar(ch) {
                let iv = UIImageView(image: img)
                iv.contentMode = .scaleAspectFit
                iv.isUserInteractionEnabled = false
                addSubview(iv)
                digitViews.append(iv)
            } else {
                let lbl = UILabel()
                lbl.text = String(ch)
                lbl.font = .monospacedDigitSystemFont(ofSize: 20, weight: .black)
                lbl.textColor = fallbackTintColor
                lbl.textAlignment = .center
                lbl.layer.shadowColor = UIColor.black.cgColor
                lbl.layer.shadowOpacity = 0.9
                lbl.layer.shadowRadius = 2
                lbl.layer.shadowOffset = CGSize(width: 0, height: 1)
                addSubview(lbl)
                digitViews.append(lbl)
            }
        }
        setNeedsLayout()
        layoutIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !digitViews.isEmpty, bounds.height > 2 else { return }

        let h = bounds.height
        var widths: [CGFloat] = []
        widths.reserveCapacity(digitViews.count)

        for v in digitViews {
            if let iv = v as? UIImageView, let sz = iv.image?.size, sz.height > 0 {
                let w = max(8, sz.width * (h / sz.height))
                widths.append(w)
            } else {
                widths.append(h * 0.62)
            }
        }

        let totalW = widths.reduce(0, +) + max(0, CGFloat(digitViews.count - 1)) * digitSpacing
        var x: CGFloat
        switch alignment {
        case .right:
            x = bounds.width - totalW
        case .left:
            x = 0
        default:
            x = (bounds.width - totalW) * 0.5
        }

        for (idx, v) in digitViews.enumerated() {
            let w = widths[idx]
            v.frame = CGRect(x: x, y: 0, width: w, height: h)
            if let lbl = v as? UILabel {
                lbl.font = .monospacedDigitSystemFont(ofSize: max(12, h * 0.78), weight: .black)
            }
            x += w + digitSpacing
        }
    }
}

// MARK: - CharacterCreationViewController

final class CharacterCreationViewController: UIViewController, UITextFieldDelegate {
    private let stageContainer = FlashStageContainerView()
    private let nicknameField = UITextField()
    private let maleCard = UIControl()
    private let femaleCard = UIControl()
    private let maleBadge = UILabel()
    private let femaleBadge = UILabel()
    private var selectedIsMale: Bool = true

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = GunnyTheme.bgDeep
        buildUI()
        updateGenderSelection()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        GunnySoundManager.shared.playHallMusic()
    }

    private func buildUI() {
        stageContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stageContainer)
        NSLayoutConstraint.activate([
            stageContainer.topAnchor.constraint(equalTo: view.topAnchor),
            stageContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stageContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stageContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let bgImg = AssetManager.shared.swfImage("hall/raw_12.jpg")
            ?? AssetManager.shared.bundledUIImage(named: "active")
        stageContainer.backdropView.image = bgImg
        stageContainer.backdropTintView.backgroundColor = UIColor(red: 0.04, green: 0.06, blue: 0.14, alpha: 0.62)

        let stage = stageContainer.stageView
        let stageBg = UIImageView(frame: CGRect(x: 0, y: 0, width: 1000, height: 600))
        stageBg.image = bgImg
        stageBg.contentMode = .scaleAspectFill
        stageBg.alpha = 0.55
        stage.addSubview(stageBg)

        let dimView = UIView(frame: CGRect(x: 0, y: 0, width: 1000, height: 600))
        dimView.backgroundColor = UIColor(red: 0.05, green: 0.03, blue: 0.02, alpha: 0.45)
        stage.addSubview(dimView)

        // Panel gốc NoviceBG (588x339) mở rộng nhẹ lên 660x390 giữ đúng tỷ lệ để thao tác iPhone cực thoải mái
        let panelFrame = CGRect(x: 170, y: 105, width: 660, height: 390)
        let panelContainer = UIView(frame: panelFrame)
        stage.addSubview(panelContainer)

        let panelBg = UIImageView(frame: panelContainer.bounds)
        panelBg.contentMode = .scaleToFill
        if let noviceImg = AssetManager.shared.swfImage("hall/asset.hallsavefile.novicebg.png") {
            panelBg.image = noviceImg
        } else {
            panelBg.backgroundColor = GunnyTheme.panelBg
            panelBg.layer.cornerRadius = 18
            panelBg.layer.borderWidth = 2
            panelBg.layer.borderColor = GunnyTheme.gold.cgColor
        }
        panelContainer.addSubview(panelBg)

        let titleLbl = UILabel(frame: CGRect(x: 40, y: 18, width: 580, height: 32))
        titleLbl.text = "✨ TẠO NHÂN VẬT TÂN THỦ GUNNY 3.0 ✨"
        titleLbl.font = .systemFont(ofSize: 20, weight: .black)
        titleLbl.textColor = GunnyTheme.gold
        titleLbl.textAlignment = .center
        titleLbl.layer.shadowColor = UIColor.black.cgColor
        titleLbl.layer.shadowOpacity = 0.9
        titleLbl.layer.shadowRadius = 3
        titleLbl.layer.shadowOffset = CGSize(width: 0, height: 1)
        panelContainer.addSubview(titleLbl)

        // 2 thẻ chọn nhân vật Nam / Nữ
        setupGenderCard(
            maleCard,
            frame: CGRect(x: 56, y: 68, width: 256, height: 196),
            image: AssetManager.shared.bundledUIImage(named: "male"),
            title: "👦 Xạ Thủ Nam",
            badgeLabel: maleBadge,
            isMale: true
        )
        setupGenderCard(
            femaleCard,
            frame: CGRect(x: 348, y: 68, width: 256, height: 196),
            image: AssetManager.shared.bundledUIImage(named: "female"),
            title: "👧 Xạ Thủ Nữ",
            badgeLabel: femaleBadge,
            isMale: false
        )
        panelContainer.addSubview(maleCard)
        panelContainer.addSubview(femaleCard)

        // Nhập tên nhân vật
        let namePrompt = UILabel(frame: CGRect(x: 56, y: 278, width: 140, height: 36))
        namePrompt.text = "Tên nhân vật:"
        namePrompt.font = .systemFont(ofSize: 15, weight: .heavy)
        namePrompt.textColor = GunnyTheme.gold
        panelContainer.addSubview(namePrompt)

        nicknameField.frame = CGRect(x: 196, y: 276, width: 280, height: 40)
        nicknameField.backgroundColor = UIColor(red: 0.08, green: 0.05, blue: 0.03, alpha: 0.92)
        nicknameField.textColor = .white
        nicknameField.font = .systemFont(ofSize: 16, weight: .bold)
        nicknameField.layer.cornerRadius = 10
        nicknameField.layer.borderWidth = 1.6
        nicknameField.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.75).cgColor
        nicknameField.attributedPlaceholder = NSAttributedString(
            string: "Nhập tên (VD: Gà Vàng 99)",
            attributes: [.foregroundColor: GunnyTheme.textMuted.withAlphaComponent(0.65)]
        )
        nicknameField.text = "Xạ Thủ Gunny"
        nicknameField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 10))
        nicknameField.leftViewMode = .always
        nicknameField.returnKeyType = .done
        nicknameField.delegate = self
        panelContainer.addSubview(nicknameField)

        // Nút OK gốc SWF (88x28 -> scale 1.45x = 128x41)
        let hasOkBitmap = AssetManager.shared.swfImage("hall/asset.hallsavefile.okbtn.png") != nil
        let okBtn = FlashSpriteButton(
            normalKey: "hall/asset.hallsavefile.okbtn.png",
            title: hasOkBitmap ? nil : "VÀO GAME"
        )
        okBtn.frame = CGRect(x: 492, y: 275, width: 128, height: 42)
        if !hasOkBitmap {
            okBtn.backgroundColor = GunnyTheme.amber
            okBtn.layer.cornerRadius = 10
            okBtn.layer.borderWidth = 1.5
            okBtn.layer.borderColor = GunnyTheme.gold.cgColor
        }
        okBtn.addTarget(self, action: #selector(tapCreateCharacter), for: .touchUpInside)
        panelContainer.addSubview(okBtn)

        let hintLbl = UILabel(frame: CGRect(x: 56, y: 332, width: 548, height: 24))
        hintLbl.text = "🎁 Tặng kèm Pháo, Lu Gạch, 100.000 Xu & Full tính năng Rèn/Shop Offline 100%"
        hintLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        hintLbl.textColor = GunnyTheme.textMuted
        hintLbl.textAlignment = .center
        panelContainer.addSubview(hintLbl)

        // Nút chuyển qua LAN Server PC ở góc trên phải
        let lanBtn = GunnyTheme.makeActionButton(title: "🌐 Đấu LAN / Server PC", bg: UIColor(red: 0.16, green: 0.34, blue: 0.56, alpha: 0.92), fontSize: 12)
        lanBtn.translatesAutoresizingMaskIntoConstraints = true
        lanBtn.frame = CGRect(x: 786, y: 18, width: 196, height: 38)
        lanBtn.addTarget(self, action: #selector(tapSwitchLAN), for: .touchUpInside)
        stage.addSubview(lanBtn)

        let tapDismiss = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapDismiss.cancelsTouchesInView = false
        stage.addGestureRecognizer(tapDismiss)
    }

    private func setupGenderCard(
        _ card: UIControl,
        frame: CGRect,
        image: UIImage?,
        title: String,
        badgeLabel: UILabel,
        isMale: Bool
    ) {
        card.frame = frame
        card.backgroundColor = UIColor(red: 0.12, green: 0.08, blue: 0.04, alpha: 0.85)
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 2
        card.tag = isMale ? 1 : 2
        card.addTarget(self, action: #selector(tapSelectGender(_:)), for: .touchUpInside)

        let iv = UIImageView(frame: CGRect(x: 28, y: 10, width: frame.width - 56, height: frame.height - 52))
        iv.contentMode = .scaleAspectFit
        iv.image = image
        iv.isUserInteractionEnabled = false
        card.addSubview(iv)

        badgeLabel.frame = CGRect(x: 10, y: frame.height - 38, width: frame.width - 20, height: 30)
        badgeLabel.text = title
        badgeLabel.font = .systemFont(ofSize: 15, weight: .black)
        badgeLabel.textAlignment = .center
        badgeLabel.layer.cornerRadius = 8
        badgeLabel.clipsToBounds = true
        badgeLabel.isUserInteractionEnabled = false
        card.addSubview(badgeLabel)
    }

    private func updateGenderSelection() {
        maleCard.layer.borderColor = (selectedIsMale ? GunnyTheme.gold : GunnyTheme.woodBorder.withAlphaComponent(0.5)).cgColor
        maleCard.backgroundColor = selectedIsMale
            ? UIColor(red: 0.28, green: 0.19, blue: 0.06, alpha: 0.94)
            : UIColor(red: 0.12, green: 0.08, blue: 0.04, alpha: 0.72)
        maleBadge.backgroundColor = selectedIsMale ? GunnyTheme.sky : UIColor(white: 0.2, alpha: 0.5)
        maleBadge.textColor = .white

        femaleCard.layer.borderColor = (!selectedIsMale ? GunnyTheme.gold : GunnyTheme.woodBorder.withAlphaComponent(0.5)).cgColor
        femaleCard.backgroundColor = !selectedIsMale
            ? UIColor(red: 0.28, green: 0.19, blue: 0.06, alpha: 0.94)
            : UIColor(red: 0.12, green: 0.08, blue: 0.04, alpha: 0.72)
        femaleBadge.backgroundColor = !selectedIsMale ? UIColor(red: 0.90, green: 0.34, blue: 0.60, alpha: 1.0) : UIColor(white: 0.2, alpha: 0.5)
        femaleBadge.textColor = .white
    }

    @objc private func tapSelectGender(_ sender: UIControl) {
        GunnySoundManager.shared.playButtonClick()
        selectedIsMale = (sender.tag == 1)
        updateGenderSelection()
    }

    @objc private func tapCreateCharacter() {
        view.endEditing(true)
        GunnySoundManager.shared.play(id: "063")
        let raw = (nicknameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = raw.isEmpty ? (selectedIsMale ? "Xạ Thủ Nam" : "Xạ Thủ Nữ") : String(raw.prefix(16))
        GameSession.shared.createOfflineCharacter(nickName: finalName, isMale: selectedIsMale)
    }

    @objc private func tapSwitchLAN() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.switchToLANMode()
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

// MARK: - OfflineSettingsGMViewController

final class OfflineSettingsGMViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate {
    private let musicSwitch = UISwitch()
    private let sfxSwitch = UISwitch()
    private let searchField = UITextField()
    private let statusLabel = UILabel()
    private let resultsTable = UITableView(frame: .zero, style: .plain)

    private var filteredItems: [ItemTemplate] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.02, blue: 0.01, alpha: 0.88)
        buildUI()
        refreshAudioSwitches()
        updateWeaponSearchResults()
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "⚙️ CÀI ĐẶT & 🎁 HỘP QUÀ GM OFFLINE"
        titleLbl.font = .systemFont(ofSize: 16, weight: .black)
        titleLbl.textColor = GunnyTheme.gold

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 12)
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        closeBtn.addTarget(self, action: #selector(tapClose), for: .touchUpInside)

        // Left Column: Audio + GM Quick Buffs + Mode Switch
        let leftScroll = UIScrollView()
        leftScroll.translatesAutoresizingMaskIntoConstraints = false
        leftScroll.showsVerticalScrollIndicator = true

        let leftStack = UIStackView()
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        leftStack.axis = .vertical
        leftStack.spacing = 8
        leftScroll.addSubview(leftStack)

        let audioRow = UIStackView(arrangedSubviews: [
            makeSwitchBox("🎵 Nhạc Nền", sw: musicSwitch, action: #selector(onMusicChanged)),
            makeSwitchBox("🔔 Hiệu Ứng SFX", sw: sfxSwitch, action: #selector(onSfxChanged))
        ])
        audioRow.axis = .horizontal
        audioRow.spacing = 8
        audioRow.distribution = .fillEqually

        let gmTitle = UILabel()
        gmTitle.text = "🎁 HỘP QUÀ GM ẨN (OFFLINE)"
        gmTitle.font = .systemFont(ofSize: 13, weight: .black)
        gmTitle.textColor = GunnyTheme.gold

        let row1 = makeButtonRow([
            ("+100.000 Xu", GunnyTheme.amber, #selector(tapGmMoney)),
            ("+1.000.000 Vàng", UIColor(red: 0.65, green: 0.45, blue: 0.10, alpha: 1.0), #selector(tapGmGold))
        ])
        let row2 = makeButtonRow([
            ("+50.000 Lễ Kim", GunnyTheme.emerald, #selector(tapGmGift)),
            ("+5 Cấp Độ", GunnyTheme.sky, #selector(tapGmLevel))
        ])
        let forgeBtn = GunnyTheme.makeActionButton(title: "🪨 Nhận Bộ Đá Cường Hoá + Bùa", bg: UIColor(red: 0.48, green: 0.26, blue: 0.58, alpha: 1.0), fontSize: 12)
        forgeBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        forgeBtn.addTarget(self, action: #selector(tapGmForgePack), for: .touchUpInside)

        let sysTitle = UILabel()
        sysTitle.text = "🔧 Tài khoản & Kết nối"
        sysTitle.font = .systemFont(ofSize: 12, weight: .heavy)
        sysTitle.textColor = GunnyTheme.textMuted

        let resetBtn = GunnyTheme.makeActionButton(title: "🔄 Tạo Lại Nhân Vật", bg: UIColor(red: 0.46, green: 0.22, blue: 0.16, alpha: 1.0), fontSize: 12)
        resetBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        resetBtn.addTarget(self, action: #selector(tapResetCharacter), for: .touchUpInside)

        let lanBtn = GunnyTheme.makeActionButton(title: "🌐 Đấu LAN / Kết nối Server PC", bg: UIColor(red: 0.14, green: 0.36, blue: 0.58, alpha: 1.0), fontSize: 12)
        lanBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        lanBtn.addTarget(self, action: #selector(tapSwitchLAN), for: .touchUpInside)

        statusLabel.font = .systemFont(ofSize: 11, weight: .bold)
        statusLabel.textColor = GunnyTheme.emerald
        statusLabel.numberOfLines = 2
        statusLabel.text = "Chạm nút để bơm tài nguyên / vũ khí tức thì vào Túi Đồ Offline."

        for v in [audioRow, gmTitle, row1, row2, forgeBtn, sysTitle, resetBtn, lanBtn, statusLabel] {
            leftStack.addArrangedSubview(v)
        }

        // Right Column: Classic Weapons + Item Search
        let rightBox = UIView()
        rightBox.translatesAutoresizingMaskIntoConstraints = false
        rightBox.backgroundColor = UIColor(red: 0.10, green: 0.06, blue: 0.03, alpha: 0.72)
        rightBox.layer.cornerRadius = 12
        rightBox.layer.borderWidth = 1
        rightBox.layer.borderColor = GunnyTheme.woodBorder.cgColor

        let weaponHeader = UILabel()
        weaponHeader.translatesAutoresizingMaskIntoConstraints = false
        weaponHeader.text = "🔫 Nhận Nhanh Vũ Khí Kinh Điển & Tìm Theo Tên/ID"
        weaponHeader.font = .systemFont(ofSize: 12, weight: .black)
        weaponHeader.textColor = GunnyTheme.gold

        let classicWrap = UIStackView()
        classicWrap.translatesAutoresizingMaskIntoConstraints = false
        classicWrap.axis = .vertical
        classicWrap.spacing = 5

        let classicSpecs: [[(String, [String], Int)]] = [
            [
                ("💣 Pháo", ["pháo", "cannon"], 7008),
                ("🧱 Lu Gạch", ["lu gạch", "brick"], 7009),
                ("📺 Tivi-Tủ Lạnh", ["tivi", "tủ lạnh", "tv"], 7010)
            ],
            [
                ("🪃 Boomerang", ["boomerang"], 7024),
                ("🥷 Phi Tiêu", ["phi tiêu", "dart"], 7015),
                ("🍎 Giỏ Trái Cây", ["trái cây", "fruit"], 7016)
            ]
        ]

        for rowSpec in classicSpecs {
            let h = UIStackView()
            h.axis = .horizontal
            h.spacing = 5
            h.distribution = .fillEqually
            for (title, keywords, fallbackId) in rowSpec {
                let resolvedId = resolveWeaponTemplateId(keywords: keywords, fallbackId: fallbackId)
                let btn = GunnyTheme.makeActionButton(title: title, bg: GunnyTheme.cardBg, fontSize: 11)
                btn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 4, bottom: 5, right: 4)
                btn.tag = resolvedId
                btn.addTarget(self, action: #selector(tapClassicWeapon(_:)), for: .touchUpInside)
                h.addArrangedSubview(btn)
            }
            classicWrap.addArrangedSubview(h)
        }

        let bagWeaponBtn = GunnyTheme.makeActionButton(title: "🎒 Túi Vũ Khí Kinh Điển (Tất cả 6 món)", bg: GunnyTheme.amber, fontSize: 11)
        bagWeaponBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        bagWeaponBtn.addTarget(self, action: #selector(tapAllClassicWeapons), for: .touchUpInside)
        classicWrap.addArrangedSubview(bagWeaponBtn)

        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.backgroundColor = UIColor(red: 0.06, green: 0.04, blue: 0.02, alpha: 0.92)
        searchField.textColor = .white
        searchField.font = .systemFont(ofSize: 12, weight: .medium)
        searchField.layer.cornerRadius = 8
        searchField.layer.borderWidth = 1
        searchField.layer.borderColor = GunnyTheme.woodBorder.cgColor
        searchField.attributedPlaceholder = NSAttributedString(
            string: "🔍 Tìm tên vũ khí, cánh, nhẫn hoặc ID (VD: 7008)...",
            attributes: [.foregroundColor: GunnyTheme.textMuted.withAlphaComponent(0.6)]
        )
        searchField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 8))
        searchField.leftViewMode = .always
        searchField.clearButtonMode = .whileEditing
        searchField.returnKeyType = .search
        searchField.delegate = self
        searchField.addTarget(self, action: #selector(onSearchChanged), for: .editingChanged)

        resultsTable.translatesAutoresizingMaskIntoConstraints = false
        resultsTable.backgroundColor = UIColor(red: 0.05, green: 0.03, blue: 0.02, alpha: 0.72)
        resultsTable.layer.cornerRadius = 8
        resultsTable.separatorColor = GunnyTheme.woodBorder.withAlphaComponent(0.35)
        resultsTable.dataSource = self
        resultsTable.delegate = self
        resultsTable.rowHeight = 38

        for v in [weaponHeader, classicWrap, searchField, resultsTable] {
            rightBox.addSubview(v)
        }

        panel.addSubview(titleLbl)
        panel.addSubview(closeBtn)
        panel.addSubview(leftScroll)
        panel.addSubview(rightBox)

        NSLayoutConstraint.activate([
            panel.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            panel.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            panel.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.92),
            panel.heightAnchor.constraint(equalTo: safe.heightAnchor, multiplier: 0.92),

            titleLbl.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),
            titleLbl.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 16),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),

            leftScroll.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 10),
            leftScroll.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            leftScroll.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -12),
            leftScroll.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.44),

            leftStack.topAnchor.constraint(equalTo: leftScroll.topAnchor),
            leftStack.leadingAnchor.constraint(equalTo: leftScroll.leadingAnchor),
            leftStack.trailingAnchor.constraint(equalTo: leftScroll.trailingAnchor),
            leftStack.bottomAnchor.constraint(equalTo: leftScroll.bottomAnchor),
            leftStack.widthAnchor.constraint(equalTo: leftScroll.widthAnchor),

            rightBox.topAnchor.constraint(equalTo: leftScroll.topAnchor),
            rightBox.leadingAnchor.constraint(equalTo: leftScroll.trailingAnchor, constant: 12),
            rightBox.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            rightBox.bottomAnchor.constraint(equalTo: leftScroll.bottomAnchor),

            weaponHeader.topAnchor.constraint(equalTo: rightBox.topAnchor, constant: 8),
            weaponHeader.leadingAnchor.constraint(equalTo: rightBox.leadingAnchor, constant: 10),
            weaponHeader.trailingAnchor.constraint(equalTo: rightBox.trailingAnchor, constant: -10),

            classicWrap.topAnchor.constraint(equalTo: weaponHeader.bottomAnchor, constant: 6),
            classicWrap.leadingAnchor.constraint(equalTo: weaponHeader.leadingAnchor),
            classicWrap.trailingAnchor.constraint(equalTo: weaponHeader.trailingAnchor),

            searchField.topAnchor.constraint(equalTo: classicWrap.bottomAnchor, constant: 8),
            searchField.leadingAnchor.constraint(equalTo: weaponHeader.leadingAnchor),
            searchField.trailingAnchor.constraint(equalTo: weaponHeader.trailingAnchor),
            searchField.heightAnchor.constraint(equalToConstant: 32),

            resultsTable.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 6),
            resultsTable.leadingAnchor.constraint(equalTo: weaponHeader.leadingAnchor),
            resultsTable.trailingAnchor.constraint(equalTo: weaponHeader.trailingAnchor),
            resultsTable.bottomAnchor.constraint(equalTo: rightBox.bottomAnchor, constant: -8)
        ])
    }

    private func resolveWeaponTemplateId(keywords: [String], fallbackId: Int) -> Int {
        let weapons = AssetManager.shared.items.values.filter { $0.categoryId == 7 || $0.categoryId == 27 }
        for kw in keywords {
            if let hit = weapons.first(where: { $0.name.lowercased().contains(kw) }) {
                return hit.id
            }
        }
        return fallbackId
    }

    private func makeSwitchBox(_ title: String, sw: UISwitch, action: Selector) -> UIView {
        let box = UIView()
        box.backgroundColor = GunnyTheme.cardBg
        box.layer.cornerRadius = 10
        box.layer.borderWidth = 1
        box.layer.borderColor = GunnyTheme.woodBorder.cgColor

        let lbl = UILabel()
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.text = title
        lbl.font = .systemFont(ofSize: 11, weight: .bold)
        lbl.textColor = .white

        sw.translatesAutoresizingMaskIntoConstraints = false
        sw.onTintColor = GunnyTheme.emerald
        sw.transform = CGAffineTransform(scaleX: 0.78, y: 0.78)
        sw.addTarget(self, action: action, for: .valueChanged)

        box.addSubview(lbl)
        box.addSubview(sw)
        NSLayoutConstraint.activate([
            box.heightAnchor.constraint(equalToConstant: 36),
            lbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 8),
            lbl.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            sw.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -4),
            sw.centerYAnchor.constraint(equalTo: box.centerYAnchor)
        ])
        return box
    }

    private func makeButtonRow(_ specs: [(String, UIColor, Selector)]) -> UIStackView {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 6
        stack.distribution = .fillEqually
        for (title, bg, sel) in specs {
            let b = GunnyTheme.makeActionButton(title: title, bg: bg, fontSize: 11.5)
            b.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            b.addTarget(self, action: sel, for: .touchUpInside)
            stack.addArrangedSubview(b)
        }
        return stack
    }

    private func refreshAudioSwitches() {
        musicSwitch.isOn = GunnySoundManager.shared.isMusicEnabled
        sfxSwitch.isOn = GunnySoundManager.shared.isSfxEnabled
    }

    private func updateWeaponSearchResults() {
        let q = (searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allItems = Array(AssetManager.shared.items.values)
        if q.isEmpty {
            filteredItems = allItems
                .filter { $0.categoryId == 7 || $0.categoryId == 27 || $0.categoryId == 15 || $0.categoryId == 17 }
                .sorted { $0.id < $1.id }
                .prefix(40)
                .map { $0 }
        } else {
            filteredItems = allItems
                .filter { $0.name.lowercased().contains(q) || "\($0.id)".contains(q) }
                .sorted { $0.id < $1.id }
                .prefix(50)
                .map { $0 }
        }
        resultsTable.reloadData()
    }

    // MARK: - Actions

    @objc private func onMusicChanged() {
        GunnySoundManager.shared.isMusicEnabled = musicSwitch.isOn
    }

    @objc private func onSfxChanged() {
        GunnySoundManager.shared.isSfxEnabled = sfxSwitch.isOn
    }

    @objc private func tapGmMoney() {
        GunnySoundManager.shared.play(id: "063")
        GameSession.shared.offlineApplyGM(action: "money", value: 100_000)
        statusLabel.text = "✅ Đã cộng +100.000 Xu!"
    }

    @objc private func tapGmGold() {
        GunnySoundManager.shared.play(id: "063")
        GameSession.shared.offlineApplyGM(action: "gold", value: 1_000_000)
        statusLabel.text = "✅ Đã cộng +1.000.000 Vàng!"
    }

    @objc private func tapGmGift() {
        GunnySoundManager.shared.play(id: "063")
        GameSession.shared.offlineApplyGM(action: "gifttoken", value: 50_000)
        statusLabel.text = "✅ Đã cộng +50.000 Lễ Kim!"
    }

    @objc private func tapGmLevel() {
        GunnySoundManager.shared.play(id: "063")
        GameSession.shared.offlineApplyGM(action: "level", value: 5)
        statusLabel.text = "✅ Đã tăng +5 Cấp Độ nhân vật!"
    }

    @objc private func tapGmForgePack() {
        GunnySoundManager.shared.play(id: "063")
        GameSession.shared.offlineApplyGM(action: "forgepack", value: 1)
        statusLabel.text = "✅ Đã gửi Bộ Đá Cường Hoá + Bùa vào Kho!"
    }

    @objc private func tapClassicWeapon(_ sender: UIButton) {
        GunnySoundManager.shared.play(id: "063")
        GameSession.shared.offlineApplyGM(action: "item", value: sender.tag)
        let name = AssetManager.shared.items[sender.tag]?.name ?? "#\(sender.tag)"
        statusLabel.text = "✅ Đã thêm \(name) vào Túi Đồ!"
    }

    @objc private func tapAllClassicWeapons() {
        GunnySoundManager.shared.play(id: "063")
        let sets: [([String], Int)] = [
            (["pháo", "cannon"], 7008),
            (["lu gạch", "brick"], 7009),
            (["tivi", "tủ lạnh", "tv"], 7010),
            (["boomerang"], 7024),
            (["phi tiêu", "dart"], 7015),
            (["trái cây", "fruit"], 7016)
        ]
        for (kws, fb) in sets {
            let tid = resolveWeaponTemplateId(keywords: kws, fallbackId: fb)
            GameSession.shared.offlineApplyGM(action: "item", value: tid)
        }
        statusLabel.text = "✅ Đã gửi Túi 6 Vũ Khí Kinh Điển vào Túi Đồ!"
    }

    @objc private func tapResetCharacter() {
        GunnySoundManager.shared.playButtonClick()
        let alert = UIAlertController(
            title: "🔄 Tạo Lại Nhân Vật",
            message: "Nhân vật Offline hiện tại sẽ được đặt lại về màn Tạo Nhân Vật Tân Thủ. Tiếp tục?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        alert.addAction(UIAlertAction(title: "Tạo lại", style: .destructive) { [weak self] _ in
            self?.dismiss(animated: false) {
                GameSession.shared.resetOfflineCharacter()
            }
        })
        present(alert, animated: true)
    }

    @objc private func tapSwitchLAN() {
        GunnySoundManager.shared.playButtonClick()
        dismiss(animated: false) {
            GameSession.shared.switchToLANMode()
        }
    }

    @objc private func tapClose() {
        GunnySoundManager.shared.playBackClick()
        dismiss(animated: true)
    }

    @objc private func onSearchChanged() {
        updateWeaponSearchResults()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    // MARK: - TableView

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        max(1, filteredItems.count)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "GmItemCell")
            ?? UITableViewCell(style: .value1, reuseIdentifier: "GmItemCell")
        cell.backgroundColor = .clear
        cell.textLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        cell.detailTextLabel?.font = .systemFont(ofSize: 11, weight: .heavy)

        guard indexPath.row < filteredItems.count else {
            cell.textLabel?.text = "Không tìm thấy vật phẩm phù hợp"
            cell.textLabel?.textColor = GunnyTheme.textMuted
            cell.detailTextLabel?.text = nil
            cell.selectionStyle = .none
            return cell
        }
        let item = filteredItems[indexPath.row]
        cell.textLabel?.text = "#\(item.id) \(item.name)"
        cell.textLabel?.textColor = GunnyTheme.qualityColor(item.quality)
        cell.detailTextLabel?.text = "+ Nhận"
        cell.detailTextLabel?.textColor = GunnyTheme.emerald
        cell.selectionStyle = .default
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < filteredItems.count else { return }
        let item = filteredItems[indexPath.row]
        GunnySoundManager.shared.play(id: "063")
        GameSession.shared.offlineApplyGM(action: "item", value: item.id)
        statusLabel.text = "✅ Đã nhận #\(item.id) \(item.name) vào Túi Đồ!"
    }
}
