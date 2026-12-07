import UIKit

final class HallViewController: UIViewController {
    private let stageContainer = FlashStageContainerView()
    private let cloudFarView = UIImageView()
    private let cloudNearView = UIImageView()

    private let avatarView = ChibiAvatarView()
    private let nameLabel = UILabel()
    private let powerLabel = UILabel()
    private let currencyLabel = UILabel()
    private let modeBadgeLabel = UILabel()

    private let questBadgeLabel = UILabel()
    private let questGlowView = UIImageView()
    private let audioButton = UIButton(type: .system)
    private var arenaArrowView: UILabel?

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.14, green: 0.42, blue: 0.72, alpha: 1.0)
        buildLayout()
        bindSession()
        refreshPlayerHUD()
        refreshQuestBadge()
        updateAudioToggleTitle()
        if !GameSession.shared.isOfflineMode {
            GameSession.shared.requestHallRoomList()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshPlayerHUD()
        refreshQuestBadge()
        startCloudAnimations()
        startArenaArrowPulse()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        GunnySoundManager.shared.playHallMusic()
        updateAudioToggleTitle()
    }

    private func buildLayout() {
        stageContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stageContainer)
        NSLayoutConstraint.activate([
            stageContainer.topAnchor.constraint(equalTo: view.topAnchor),
            stageContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stageContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stageContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let islandImg = AssetManager.shared.swfImage("hall/raw_12.jpg")
            ?? AssetManager.shared.bundledUIImage(named: "consortia")
            ?? AssetManager.shared.bundledUIImage(named: "active")

        // Mở rộng bầu trời xanh + biển Gunny tràn 2 mép iPhone
        stageContainer.backgroundColor = UIColor(red: 0.16, green: 0.50, blue: 0.80, alpha: 1.0)
        stageContainer.backdropView.image = islandImg
        stageContainer.backdropTintView.backgroundColor = UIColor(red: 0.10, green: 0.42, blue: 0.72, alpha: 0.32)

        let stage = stageContainer.stageView
        let bgImgView = UIImageView(frame: CGRect(x: 0, y: 0, width: 1000, height: 600))
        bgImgView.image = islandImg
        bgImgView.contentMode = .scaleToFill
        bgImgView.isUserInteractionEnabled = false
        stage.addSubview(bgImgView)

        // Lớp mây trôi nhẹ vô tận trên bầu trời
        cloudFarView.frame = CGRect(x: -120, y: 8, width: 1204, height: 242)
        cloudFarView.image = AssetManager.shared.swfImage("hall/raw_163.png")
        cloudFarView.contentMode = .scaleAspectFit
        cloudFarView.alpha = 0.72
        cloudFarView.isUserInteractionEnabled = false
        stage.addSubview(cloudFarView)

        cloudNearView.frame = CGRect(x: 520, y: 26, width: 421, height: 214)
        cloudNearView.image = AssetManager.shared.swfImage("hall/raw_165.png")
        cloudNearView.contentMode = .scaleAspectFit
        cloudNearView.alpha = 0.82
        cloudNearView.isUserInteractionEnabled = false
        stage.addSubview(cloudNearView)

        // 8 Hotspot Toà Nhà Đảo Bay chuẩn toạ độ pixel của hall/raw_12.jpg (1000x600)
        addBuildingHotspot(
            frame: CGRect(x: 375, y: 120, width: 225, height: 255),
            title: "⚔️ Phòng Game",
            accent: GunnyTheme.gold,
            isPrimaryArena: true,
            action: #selector(tapCreateMatchRoom)
        )
        addBuildingHotspot(
            frame: CGRect(x: 780, y: 400, width: 210, height: 195),
            title: "🌋 Ải Viễn Chinh",
            accent: GunnyTheme.amber,
            isPrimaryArena: false,
            action: #selector(tapCreateDungeonRoom)
        )
        addBuildingHotspot(
            frame: CGRect(x: 475, y: 365, width: 220, height: 215),
            title: "🛒 Cửa Hàng",
            accent: GunnyTheme.sky,
            isPrimaryArena: false,
            action: #selector(tapOpenShop)
        )
        addBuildingHotspot(
            frame: CGRect(x: 565, y: 12, width: 145, height: 140),
            title: "⚒ Tiệm Rèn",
            accent: GunnyTheme.emerald,
            isPrimaryArena: false,
            action: #selector(tapOpenForge)
        )
        addBuildingHotspot(
            frame: CGRect(x: 630, y: 220, width: 155, height: 165),
            title: "🏛 Đấu Giá • XH",
            accent: GunnyTheme.textMuted,
            isPrimaryArena: false,
            action: #selector(tapAuctionOrRank)
        )
        addBuildingHotspot(
            frame: CGRect(x: 15, y: 205, width: 185, height: 165),
            title: "⛩ Bang Hội",
            accent: GunnyTheme.textMuted,
            isPrimaryArena: false,
            action: #selector(tapGuildHall)
        )
        addBuildingHotspot(
            frame: CGRect(x: 185, y: 225, width: 175, height: 175),
            title: "💒 Lễ Đường",
            accent: GunnyTheme.textMuted,
            isPrimaryArena: false,
            action: #selector(tapChurch)
        )
        addBuildingHotspot(
            frame: CGRect(x: 50, y: 50, width: 160, height: 155),
            title: "♨️ Suối Nước Nóng",
            accent: GunnyTheme.textMuted,
            isPrimaryArena: false,
            action: #selector(tapHotSpring)
        )

        // Góc Trái Trên (x: 12, y: 10, w: 255, h: 86): Khung Thẻ Nhân Vật gỗ vàng Gunny
        let charCard = UIView(frame: CGRect(x: 12, y: 10, width: 255, height: 86))
        charCard.backgroundColor = UIColor(red: 0.19, green: 0.11, blue: 0.05, alpha: 0.92)
        charCard.layer.cornerRadius = 12
        charCard.layer.borderWidth = 1.8
        charCard.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.88).cgColor
        charCard.layer.shadowColor = UIColor.black.cgColor
        charCard.layer.shadowOpacity = 0.45
        charCard.layer.shadowRadius = 6
        charCard.layer.shadowOffset = CGSize(width: 0, height: 3)
        stage.addSubview(charCard)

        let avFrame = UIView(frame: CGRect(x: 7, y: 7, width: 72, height: 72))
        avFrame.backgroundColor = UIColor(red: 0.11, green: 0.06, blue: 0.03, alpha: 0.90)
        avFrame.layer.cornerRadius = 10
        avFrame.layer.borderWidth = 1.2
        avFrame.layer.borderColor = GunnyTheme.woodBorder.cgColor
        avFrame.clipsToBounds = true
        charCard.addSubview(avFrame)

        avatarView.translatesAutoresizingMaskIntoConstraints = true
        avatarView.frame = CGRect(x: 2, y: 2, width: 68, height: 68)
        avFrame.addSubview(avatarView)

        nameLabel.frame = CGRect(x: 86, y: 6, width: 162, height: 20)
        nameLabel.font = .systemFont(ofSize: 13, weight: .black)
        nameLabel.textColor = .white
        nameLabel.adjustsFontSizeToFitWidth = true
        nameLabel.minimumScaleFactor = 0.70
        charCard.addSubview(nameLabel)

        powerLabel.frame = CGRect(x: 86, y: 27, width: 162, height: 17)
        powerLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
        powerLabel.textColor = GunnyTheme.gold
        powerLabel.adjustsFontSizeToFitWidth = true
        powerLabel.minimumScaleFactor = 0.72
        charCard.addSubview(powerLabel)

        currencyLabel.frame = CGRect(x: 86, y: 46, width: 162, height: 34)
        currencyLabel.font = .monospacedDigitSystemFont(ofSize: 10, weight: .bold)
        currencyLabel.textColor = UIColor(white: 0.95, alpha: 1.0)
        currencyLabel.numberOfLines = 2
        currencyLabel.adjustsFontSizeToFitWidth = true
        currencyLabel.minimumScaleFactor = 0.72
        charCard.addSubview(currencyLabel)

        // Badge trạng thái Offline / LAN gọn ngay dưới thẻ nhân vật
        modeBadgeLabel.frame = CGRect(x: 12, y: 100, width: 196, height: 22)
        modeBadgeLabel.font = .systemFont(ofSize: 10.5, weight: .heavy)
        modeBadgeLabel.textAlignment = .center
        modeBadgeLabel.layer.cornerRadius = 7
        modeBadgeLabel.layer.borderWidth = 1
        modeBadgeLabel.clipsToBounds = true
        stage.addSubview(modeBadgeLabel)

        // Góc Phải Dưới (x: 560, y: 534, w: 428, h: 56): Hàng nút tròn gốc toolbar
        let dockBg = UIView(frame: CGRect(x: 560, y: 534, width: 428, height: 56))
        dockBg.backgroundColor = UIColor(red: 0.14, green: 0.08, blue: 0.04, alpha: 0.84)
        dockBg.layer.cornerRadius = 16
        dockBg.layer.borderWidth = 1.4
        dockBg.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.68).cgColor
        stage.addSubview(dockBg)

        let bagBtn = makeToolbarButton(key: "toolbar/asset.toolbar.bagbtnasset.png", fallbackTitle: "🎒", action: #selector(tapOpenBag))
        let shopBtn = makeToolbarButton(key: "toolbar/asset.toolbar.shopbtnasset.png", fallbackTitle: "🛒", action: #selector(tapOpenShop))
        let taskBtn = makeToolbarButton(key: "toolbar/asset.toolbar.taskbtnasset.png", fallbackTitle: "📜", action: #selector(tapOpenQuests))
        let emailBtn = makeToolbarButton(key: "toolbar/asset.toolbar.emailbtnasset.png", fallbackTitle: "✉️", action: #selector(tapOpenMail))
        let setBtn = makeToolbarButton(key: "toolbar/asset.toolbar.setbtnasset.png", fallbackTitle: "⚙️", action: #selector(tapOpenSettingsOrGM))

        let extraBtnKey = (!GameSession.shared.isOfflineMode && (GameSession.shared.endpoint?.isHostAuthorized ?? false))
            ? "toolbar/asset.toolbar.imbtnasset.png"
            : "toolbar/asset.toolbar.turntobtnasset.png"
        let extraAction = (!GameSession.shared.isOfflineMode && (GameSession.shared.endpoint?.isHostAuthorized ?? false))
            ? #selector(tapOpenHostTool)
            : #selector(tapLanOrRoomSwitch)
        let extraBtn = makeToolbarButton(key: extraBtnKey, fallbackTitle: "🌐", action: extraAction)

        audioButton.frame = CGRect(x: 0, y: 0, width: 48, height: 48)
        audioButton.backgroundColor = GunnyTheme.cardBg
        audioButton.setTitleColor(GunnyTheme.gold, for: .normal)
        audioButton.titleLabel?.font = .systemFont(ofSize: 20, weight: .bold)
        audioButton.layer.cornerRadius = 24
        audioButton.layer.borderWidth = 1.4
        audioButton.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.65).cgColor
        audioButton.addTarget(self, action: #selector(tapToggleAudio), for: .touchUpInside)

        let buttons: [UIView] = [bagBtn, shopBtn, taskBtn, emailBtn, setBtn, extraBtn, audioButton]
        let btnSize: CGFloat = 48
        let spacing: CGFloat = 10
        let totalW = CGFloat(buttons.count) * btnSize + CGFloat(buttons.count - 1) * spacing
        let startX = (dockBg.bounds.width - totalW) * 0.5
        for (idx, btn) in buttons.enumerated() {
            btn.frame = CGRect(x: startX + CGFloat(idx) * (btnSize + spacing), y: 4, width: btnSize, height: btnSize)
            dockBg.addSubview(btn)
        }

        // Glow strip cho nút Nhiệm Vụ khi có nhiệm vụ nhận thưởng
        questGlowView.frame = CGRect(x: taskBtn.frame.minX - 6, y: taskBtn.frame.minY - 6, width: 60, height: 60)
        questGlowView.contentMode = .scaleAspectFit
        questGlowView.isUserInteractionEnabled = false
        questGlowView.isHidden = true
        if let glowFrames = AssetManager.shared.swfFrames("toolbar/asset.toolbar.glowaniaccect_strip.png"), !glowFrames.isEmpty {
            questGlowView.image = glowFrames.first
            questGlowView.animationImages = glowFrames
            questGlowView.animationDuration = 1.1
        }
        dockBg.insertSubview(questGlowView, belowSubview: taskBtn)

        questBadgeLabel.frame = CGRect(x: taskBtn.frame.maxX - 16, y: taskBtn.frame.minY - 2, width: 20, height: 20)
        questBadgeLabel.backgroundColor = GunnyTheme.crimson
        questBadgeLabel.textColor = GunnyTheme.gold
        questBadgeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .black)
        questBadgeLabel.textAlignment = .center
        questBadgeLabel.layer.cornerRadius = 10
        questBadgeLabel.layer.borderWidth = 1.2
        questBadgeLabel.layer.borderColor = GunnyTheme.gold.cgColor
        questBadgeLabel.clipsToBounds = true
        questBadgeLabel.isUserInteractionEnabled = false
        questBadgeLabel.isHidden = true
        dockBg.addSubview(questBadgeLabel)
    }

    private func addBuildingHotspot(
        frame: CGRect,
        title: String,
        accent: UIColor,
        isPrimaryArena: Bool,
        action: Selector
    ) {
        let spot = UIControl(frame: frame)
        spot.backgroundColor = .clear
        spot.addTarget(self, action: action, for: .touchUpInside)
        stageContainer.stageView.addSubview(spot)

        let plateW = min(frame.width - 6, isPrimaryArena ? 168.0 : 148.0)
        let plateH: CGFloat = isPrimaryArena ? 28 : 24
        let plate = UILabel(frame: CGRect(
            x: (frame.width - plateW) * 0.5,
            y: frame.height - plateH - 4,
            width: plateW,
            height: plateH
        ))
        plate.text = title
        plate.font = .systemFont(ofSize: isPrimaryArena ? 13 : 11.5, weight: .black)
        plate.textColor = isPrimaryArena ? GunnyTheme.gold : .white
        plate.textAlignment = .center
        plate.backgroundColor = UIColor(red: 0.16, green: 0.09, blue: 0.04, alpha: 0.88)
        plate.layer.cornerRadius = 9
        plate.layer.borderWidth = isPrimaryArena ? 1.8 : 1.2
        plate.layer.borderColor = accent.withAlphaComponent(0.88).cgColor
        plate.clipsToBounds = true
        plate.isUserInteractionEnabled = false
        spot.addSubview(plate)

        if isPrimaryArena {
            let arrow = UILabel(frame: CGRect(x: (frame.width - 34) * 0.5, y: 12, width: 34, height: 28))
            arrow.text = "▼"
            arrow.font = .systemFont(ofSize: 24, weight: .black)
            arrow.textColor = GunnyTheme.gold
            arrow.textAlignment = .center
            arrow.layer.shadowColor = UIColor.black.cgColor
            arrow.layer.shadowOpacity = 0.95
            arrow.layer.shadowRadius = 4
            arrow.layer.shadowOffset = CGSize(width: 0, height: 2)
            arrow.isUserInteractionEnabled = false
            spot.addSubview(arrow)
            arenaArrowView = arrow
        }
    }

    private func makeToolbarButton(key: String, fallbackTitle: String, action: Selector) -> UIButton {
        let hasImg = AssetManager.shared.swfImage(key) != nil
        let btn = FlashSpriteButton(normalKey: key, title: hasImg ? nil : fallbackTitle)
        if !hasImg {
            btn.backgroundColor = GunnyTheme.cardBg
            btn.layer.cornerRadius = 24
            btn.layer.borderWidth = 1.4
            btn.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.65).cgColor
        }
        btn.addTarget(self, action: action, for: .touchUpInside)
        return btn
    }

    private func startCloudAnimations() {
        cloudFarView.layer.removeAllAnimations()
        cloudNearView.layer.removeAllAnimations()

        cloudFarView.frame.origin.x = -260
        UIView.animate(
            withDuration: 42.0,
            delay: 0,
            options: [.repeat, .curveLinear, .allowUserInteraction]
        ) {
            self.cloudFarView.frame.origin.x = 120
        }

        cloudNearView.frame.origin.x = 1020
        UIView.animate(
            withDuration: 28.0,
            delay: 0,
            options: [.repeat, .curveLinear, .allowUserInteraction]
        ) {
            self.cloudNearView.frame.origin.x = -450
        }
    }

    private func startArenaArrowPulse() {
        guard let arrow = arenaArrowView else { return }
        arrow.layer.removeAllAnimations()
        arrow.transform = .identity
        UIView.animate(
            withDuration: 0.65,
            delay: 0,
            options: [.repeat, .autoreverse, .curveEaseInOut, .allowUserInteraction]
        ) {
            arrow.transform = CGAffineTransform(translationX: 0, y: 10).scaledBy(x: 1.12, y: 1.12)
        }
    }

    private func bindSession() {
        let gs = GameSession.shared
        gs.onPlayerUpdated = { [weak self] in
            self?.refreshPlayerHUD()
        }

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(handlePlayerNotification), name: .gunnyPlayerUpdated, object: nil)
        nc.addObserver(self, selector: #selector(handleQuestNotification), name: .gunnyQuestsUpdated, object: nil)
        nc.addObserver(self, selector: #selector(handleOfflineModeNotification), name: .gunnyOfflineModeChanged, object: nil)
    }

    @objc private func handlePlayerNotification() {
        DispatchQueue.main.async { [weak self] in
            self?.refreshPlayerHUD()
        }
    }

    @objc private func handleQuestNotification() {
        DispatchQueue.main.async { [weak self] in
            self?.refreshQuestBadge()
        }
    }

    @objc private func handleOfflineModeNotification() {
        DispatchQueue.main.async { [weak self] in
            self?.refreshPlayerHUD()
        }
    }

    private func refreshPlayerHUD() {
        let gs = GameSession.shared
        let p = gs.selfPlayer
        nameLabel.text = "\(p.nickName) • Lv.\(p.grade)"
        powerLabel.text = "⚡️ LC: \(GunnyTheme.formatNumber(p.fightPower))"
        currencyLabel.text = "💎 \(GunnyTheme.formatNumber(p.money))  🪙 \(GunnyTheme.formatNumber(p.gold))\n🎁 Lễ kim: \(GunnyTheme.formatNumber(p.giftToken))"
        avatarView.configure(with: p)

        if gs.isOfflineMode {
            modeBadgeLabel.text = "📱 OFFLINE iOS • 4 Bậc Bot"
            modeBadgeLabel.backgroundColor = UIColor(red: 0.12, green: 0.42, blue: 0.24, alpha: 0.90)
            modeBadgeLabel.textColor = UIColor(red: 0.72, green: 1.0, blue: 0.78, alpha: 1.0)
            modeBadgeLabel.layer.borderColor = GunnyTheme.emerald.cgColor
        } else {
            modeBadgeLabel.text = "🌐 LAN SERVER • Kênh Chung"
            modeBadgeLabel.backgroundColor = UIColor(red: 0.12, green: 0.28, blue: 0.50, alpha: 0.90)
            modeBadgeLabel.textColor = GunnyTheme.sky
            modeBadgeLabel.layer.borderColor = GunnyTheme.sky.cgColor
        }
    }

    private func refreshQuestBadge() {
        let cnt = GameSession.shared.claimableQuestCount
        if cnt > 0 {
            questBadgeLabel.text = cnt > 99 ? "99+" : "\(cnt)"
            questBadgeLabel.isHidden = false
            questGlowView.isHidden = false
            questGlowView.startAnimating()
        } else {
            questBadgeLabel.isHidden = true
            questGlowView.stopAnimating()
            questGlowView.isHidden = true
        }
    }

    private func updateAudioToggleTitle() {
        let muted = GunnySoundManager.shared.isAllMuted
        audioButton.setTitle(muted ? "🔇" : "🔊", for: .normal)
    }

    // MARK: - Actions

    @objc private func tapToggleAudio() {
        _ = GunnySoundManager.shared.toggleMuteAll()
        updateAudioToggleTitle()
        if !GunnySoundManager.shared.isAllMuted {
            GunnySoundManager.shared.playButtonClick()
        }
    }

    @objc private func tapCreateMatchRoom() {
        GunnySoundManager.shared.playButtonClick()
        let roomName = GameSession.shared.isOfflineMode ? "Đấu Trường Bot Offline" : "Phòng Native iOS"
        GameSession.shared.createRoom(name: roomName, roomType: 0, timeType: 2)
    }

    @objc private func tapCreateDungeonRoom() {
        GunnySoundManager.shared.playButtonClick()
        if GameSession.shared.isOfflineMode {
            GameSession.shared.onToastMessage?("🌋 Ải Viễn Chinh Boss sẽ mở ở Chặng 3 — Hãy vào ⚔️ Phòng Game để đấu Bot Offline!")
            return
        }
        GameSession.shared.createDungeonRoom(name: "Ải Viễn Chinh")
    }

    @objc private func tapAuctionOrRank() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.onToastMessage?("🏛 Đấu Giá & Xếp Hạng đang lộ trình Chặng 2–3.")
    }

    @objc private func tapGuildHall() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.onToastMessage?("⛩ Bang Hội sẽ mở ở Chặng 3.")
    }

    @objc private func tapChurch() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.onToastMessage?("💒 Lễ Đường tham quan sẽ mở ở Chặng 3.")
    }

    @objc private func tapHotSpring() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.onToastMessage?("♨️ Suối Nước Nóng thư giãn sẽ mở ở Chặng 3.")
    }

    @objc private func tapOpenShop() {
        GunnySoundManager.shared.playButtonClick()
        let vc = ShopViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func tapOpenBag() {
        GunnySoundManager.shared.playButtonClick()
        present(BagEquipViewController(), animated: true)
    }

    @objc private func tapOpenForge() {
        GunnySoundManager.shared.playButtonClick()
        let vc = ForgeViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func tapOpenQuests() {
        GunnySoundManager.shared.playButtonClick()
        let vc = QuestViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func tapOpenMail() {
        GunnySoundManager.shared.playButtonClick()
        present(MailViewController(), animated: true)
    }

    @objc private func tapOpenSettingsOrGM() {
        GunnySoundManager.shared.playButtonClick()
        let vc = OfflineSettingsGMViewController()
        vc.modalPresentationStyle = .overFullScreen
        present(vc, animated: true)
    }

    @objc private func tapOpenHostTool() {
        GunnySoundManager.shared.playButtonClick()
        present(HostBotPanelViewController(), animated: true)
    }

    @objc private func tapLanOrRoomSwitch() {
        GunnySoundManager.shared.playButtonClick()
        if GameSession.shared.isOfflineMode {
            GameSession.shared.switchToLANMode()
        } else {
            GameSession.shared.logout()
        }
    }
}
