import UIKit

final class RoomViewController: UIViewController {
    private let stageContainer = FlashStageContainerView()
    private let roomTitleLabel = UILabel()
    private let mapPreviewImage = UIImageView()
    private let mapNameButton = GunnyTheme.makeActionButton(title: "🗺 Bản đồ: Ngẫu nhiên", bg: GunnyTheme.cardBg, fontSize: 12.5)
    private let timeSeg = UISegmentedControl(items: ["7s", "10s", "15s"])

    // PVE Controls
    private let difficultyStack = UIStackView()
    private var diffButtons: [UIButton] = []
    private let dropsBox = UIView()
    private let dropsTitleLabel = UILabel()
    private let dropsIconsStack = UIStackView()
    private let dropsEmptyLabel = UILabel()
    private var dropIconViews: [UIImageView] = []
    private let ticketHintLabel = UILabel()

    private let startButton = FlashSpriteButton(normalKey: "room/room.view.roomview.startbtnasset_f0.png", highlightKey: "room/room.view.roomview.startbtnasset_f1.png")
    private let searchingBadgeLabel = UILabel()
    private let bottomHintLabel = UILabel()
    private let quickBotRow = UIStackView()

    private var slotCards: [UIView] = []
    private var slotBgImages: [UIImageView] = []
    private var slotAvatars: [ChibiAvatarView] = []
    private var slotHostBadges: [UIImageView] = []
    private var slotReadyBadges: [UIImageView] = []
    private var slotLabels: [UILabel] = []

    private var vsLoadingOverlay: VsLoadingOverlayView?
    private var isLaunchingMatch = false

    private var currentPreviewToken: String = ""
    private var currentDropsToken: String = ""

    private let difficultyNames = ["Dễ", "Thường", "Khó", "Anh Hùng"]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = GunnyTheme.bgDeep
        buildUI()
        GameSession.shared.onRoomUpdated = { [weak self] in
            self?.refreshRoomUI()
        }
        refreshRoomUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        GunnySoundManager.shared.playRoomMusic()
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

        let bgImg = AssetManager.shared.swfImage("roomlist/asset.dungeonlist.dungeonlistbg.jpg")
            ?? AssetManager.shared.swfImage("hall/raw_12.jpg")
            ?? AssetManager.shared.bundledUIImage(named: "consortia")
        stageContainer.backdropView.image = bgImg
        stageContainer.backdropTintView.backgroundColor = UIColor(red: 0.10, green: 0.06, blue: 0.03, alpha: 0.68)

        let stage = stageContainer.stageView
        let stageBg = UIImageView(frame: CGRect(x: 0, y: 0, width: 1000, height: 600))
        stageBg.image = bgImg
        stageBg.contentMode = .scaleAspectFill
        stageBg.alpha = 0.24
        stageBg.isUserInteractionEnabled = false
        stage.addSubview(stageBg)

        let warmTint = UIView(frame: CGRect(x: 0, y: 0, width: 1000, height: 600))
        warmTint.backgroundColor = UIColor(red: 0.14, green: 0.08, blue: 0.04, alpha: 0.80)
        warmTint.isUserInteractionEnabled = false
        stage.addSubview(warmTint)

        // Header trái (x: 16, y: 12, w: 620, h: 42)
        let header = UIView(frame: CGRect(x: 16, y: 12, width: 620, height: 42))
        header.backgroundColor = GunnyTheme.panelBg
        header.layer.cornerRadius = 12
        header.layer.borderWidth = 1.4
        header.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.75).cgColor
        stage.addSubview(header)

        let backBtn = GunnyTheme.makeActionButton(title: "◀ Rời Phòng", bg: GunnyTheme.crimson, fontSize: 12)
        backBtn.translatesAutoresizingMaskIntoConstraints = true
        backBtn.frame = CGRect(x: 6, y: 5, width: 96, height: 32)
        backBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        backBtn.addTarget(self, action: #selector(tapLeaveRoom), for: .touchUpInside)
        header.addSubview(backBtn)

        roomTitleLabel.frame = CGRect(x: 110, y: 4, width: 230, height: 34)
        roomTitleLabel.font = .systemFont(ofSize: 14, weight: .black)
        roomTitleLabel.textColor = GunnyTheme.gold
        roomTitleLabel.adjustsFontSizeToFitWidth = true
        roomTitleLabel.minimumScaleFactor = 0.72
        header.addSubview(roomTitleLabel)

        let shopBtn = GunnyTheme.makeActionButton(title: "🛒 Shop", bg: GunnyTheme.amber, fontSize: 11.5)
        shopBtn.addTarget(self, action: #selector(tapOpenShop), for: .touchUpInside)

        let forgeBtn = GunnyTheme.makeActionButton(title: "⚒ Rèn", bg: UIColor(red: 0.56, green: 0.28, blue: 0.12, alpha: 1.0), fontSize: 11.5)
        forgeBtn.addTarget(self, action: #selector(tapOpenForge), for: .touchUpInside)

        let bagBtn = GunnyTheme.makeActionButton(title: "🎒 Đổi Đồ", bg: GunnyTheme.sky, fontSize: 11.5)
        bagBtn.addTarget(self, action: #selector(tapOpenBag), for: .touchUpInside)

        let botBtn = GunnyTheme.makeActionButton(title: "🤖 Bot", bg: UIColor(red: 0.45, green: 0.22, blue: 0.56, alpha: 1.0), fontSize: 11.5)
        botBtn.isHidden = !(GameSession.shared.endpoint?.isHostAuthorized ?? false)
        botBtn.addTarget(self, action: #selector(tapOpenBotTool), for: .touchUpInside)

        for b in [shopBtn, forgeBtn, bagBtn, botBtn] {
            b.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        }

        let headerRightStack = UIStackView(arrangedSubviews: [shopBtn, forgeBtn, bagBtn, botBtn])
        headerRightStack.translatesAutoresizingMaskIntoConstraints = true
        headerRightStack.frame = CGRect(x: 344, y: 5, width: 270, height: 32)
        headerRightStack.axis = .horizontal
        headerRightStack.spacing = 5
        headerRightStack.distribution = .fillEqually
        header.addSubview(headerRightStack)

        // Khu Trái (x: 16..636): 8 Bục Đứng room.swf (4 cột x 2 hàng, mỗi bục 148x188)
        let hostBadgeImg = AssetManager.shared.swfImage("room/asset.room.view.roomplayeritemhostasset.png")
        let readyBadgeImg = AssetManager.shared.swfImage("room/asset.room.view.roomplayeritemreadyiconasset.png")

        for r in 0..<2 {
            for c in 0..<4 {
                let idx = r * 4 + c
                let x = 16 + CGFloat(c) * 157.0
                let y = 66 + CGFloat(r) * 198.0
                let card = UIView(frame: CGRect(x: x, y: y, width: 148, height: 188))
                card.tag = idx
                card.clipsToBounds = true
                card.layer.cornerRadius = 10
                card.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapSlotCard(_:))))
                stage.addSubview(card)

                let bgIv = UIImageView(frame: card.bounds)
                bgIv.contentMode = .scaleToFill
                bgIv.isUserInteractionEnabled = false
                card.addSubview(bgIv)

                let av = ChibiAvatarView()
                av.translatesAutoresizingMaskIntoConstraints = true
                av.frame = CGRect(x: 18, y: 26, width: 112, height: 112)
                av.isHidden = true
                av.isUserInteractionEnabled = false
                card.addSubview(av)

                let hostIv = UIImageView(frame: CGRect(x: 6, y: 5, width: 78, height: 20))
                hostIv.image = hostBadgeImg
                hostIv.contentMode = .scaleAspectFit
                hostIv.isHidden = true
                hostIv.isUserInteractionEnabled = false
                card.addSubview(hostIv)

                let readyIv = UIImageView(frame: CGRect(x: 92, y: 6, width: 48, height: 48))
                readyIv.image = readyBadgeImg
                readyIv.contentMode = .scaleAspectFit
                readyIv.isHidden = true
                readyIv.isUserInteractionEnabled = false
                card.addSubview(readyIv)

                let lbl = UILabel(frame: CGRect(x: 6, y: 140, width: 136, height: 42))
                lbl.font = .systemFont(ofSize: 11, weight: .black)
                lbl.textColor = .white
                lbl.textAlignment = .center
                lbl.numberOfLines = 2
                lbl.adjustsFontSizeToFitWidth = true
                lbl.minimumScaleFactor = 0.72
                lbl.layer.shadowColor = UIColor.black.cgColor
                lbl.layer.shadowOpacity = 0.95
                lbl.layer.shadowRadius = 2
                lbl.layer.shadowOffset = CGSize(width: 0, height: 1)
                lbl.isUserInteractionEnabled = false
                card.addSubview(lbl)

                slotCards.append(card)
                slotBgImages.append(bgIv)
                slotAvatars.append(av)
                slotHostBadges.append(hostIv)
                slotReadyBadges.append(readyIv)
                slotLabels.append(lbl)
            }
        }

        // Khay gợi ý & nút thêm Bot nhanh phía dưới 8 bục (x: 16, y: 468, w: 620, h: 114)
        let footerBox = UIView(frame: CGRect(x: 16, y: 468, width: 620, height: 114))
        footerBox.backgroundColor = GunnyTheme.panelBg.withAlphaComponent(0.92)
        footerBox.layer.cornerRadius = 12
        footerBox.layer.borderWidth = 1.2
        footerBox.layer.borderColor = GunnyTheme.woodBorder.cgColor
        stage.addSubview(footerBox)

        bottomHintLabel.frame = CGRect(x: 12, y: 8, width: 596, height: 44)
        bottomHintLabel.font = .systemFont(ofSize: 12, weight: .bold)
        bottomHintLabel.textColor = GunnyTheme.textMuted
        bottomHintLabel.numberOfLines = 2
        bottomHintLabel.textAlignment = .center
        footerBox.addSubview(bottomHintLabel)

        let addEnemyBotBtn = GunnyTheme.makeActionButton(title: "🤖 +1 Bot Đỏ (Thường)", bg: GunnyTheme.crimson, fontSize: 12)
        addEnemyBotBtn.addTarget(self, action: #selector(tapQuickAddEnemyBot), for: .touchUpInside)

        let addAllyBotBtn = GunnyTheme.makeActionButton(title: "🤝 +1 Bot Xanh (Đồng đội)", bg: GunnyTheme.sky, fontSize: 12)
        addAllyBotBtn.addTarget(self, action: #selector(tapQuickAddAllyBot), for: .touchUpInside)

        let clearBotsBtn = GunnyTheme.makeActionButton(title: "🧹 Xoá Hết Bot", bg: GunnyTheme.woodWarm, fontSize: 12)
        clearBotsBtn.addTarget(self, action: #selector(tapQuickClearBots), for: .touchUpInside)

        quickBotRow.translatesAutoresizingMaskIntoConstraints = true
        quickBotRow.frame = CGRect(x: 12, y: 60, width: 596, height: 40)
        quickBotRow.axis = .horizontal
        quickBotRow.spacing = 8
        quickBotRow.distribution = .fillEqually
        quickBotRow.addArrangedSubview(addEnemyBotBtn)
        quickBotRow.addArrangedSubview(addAllyBotBtn)
        quickBotRow.addArrangedSubview(clearBotsBtn)
        footerBox.addSubview(quickBotRow)

        // Khu Phải (x: 646..988): Bảng Bản Đồ & Chế Độ (343x544) + Nút BẮT ĐẦU khổng lồ
        let rightPanel = UIView(frame: CGRect(x: 646, y: 18, width: 342, height: 564))
        stage.addSubview(rightPanel)

        let rightBg = UIImageView(frame: rightPanel.bounds)
        rightBg.contentMode = .scaleToFill
        if let infoImg = AssetManager.shared.swfImage("room/asset.room.view.bigmapinfopanel.mathroombigmapinfopanelbgasset.png") {
            rightBg.image = infoImg
        } else {
            rightBg.backgroundColor = GunnyTheme.panelBg
            rightBg.layer.cornerRadius = 16
            rightBg.layer.borderWidth = 1.5
            rightBg.layer.borderColor = GunnyTheme.gold.cgColor
        }
        rightBg.isUserInteractionEnabled = false
        rightPanel.addSubview(rightBg)

        mapPreviewImage.frame = CGRect(x: 24, y: 34, width: 294, height: 146)
        mapPreviewImage.contentMode = .scaleAspectFill
        mapPreviewImage.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.90)
        mapPreviewImage.layer.cornerRadius = 10
        mapPreviewImage.layer.borderWidth = 1.4
        mapPreviewImage.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.65).cgColor
        mapPreviewImage.clipsToBounds = true
        rightPanel.addSubview(mapPreviewImage)

        mapNameButton.translatesAutoresizingMaskIntoConstraints = true
        mapNameButton.frame = CGRect(x: 24, y: 190, width: 294, height: 36)
        mapNameButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        mapNameButton.titleLabel?.adjustsFontSizeToFitWidth = true
        mapNameButton.titleLabel?.minimumScaleFactor = 0.72
        mapNameButton.addTarget(self, action: #selector(tapSelectMapOrDungeon), for: .touchUpInside)
        rightPanel.addSubview(mapNameButton)

        timeSeg.translatesAutoresizingMaskIntoConstraints = true
        timeSeg.frame = CGRect(x: 24, y: 236, width: 294, height: 34)
        timeSeg.selectedSegmentIndex = 1
        timeSeg.backgroundColor = GunnyTheme.cardBg
        timeSeg.selectedSegmentTintColor = GunnyTheme.amber
        timeSeg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 13, weight: .bold)], for: .normal)
        timeSeg.addTarget(self, action: #selector(onTimeChanged), for: .valueChanged)
        rightPanel.addSubview(timeSeg)

        // PVE Controls bên phải
        difficultyStack.translatesAutoresizingMaskIntoConstraints = true
        difficultyStack.frame = CGRect(x: 24, y: 236, width: 294, height: 32)
        difficultyStack.axis = .horizontal
        difficultyStack.distribution = .fillEqually
        difficultyStack.spacing = 4
        difficultyStack.isHidden = true
        rightPanel.addSubview(difficultyStack)

        for (idx, name) in difficultyNames.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = idx
            btn.setTitle(name, for: .normal)
            btn.setTitleColor(.white, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 11, weight: .heavy)
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.titleLabel?.minimumScaleFactor = 0.7
            btn.backgroundColor = GunnyTheme.cardBg
            btn.layer.cornerRadius = 8
            btn.layer.borderWidth = 1.1
            btn.layer.borderColor = GunnyTheme.woodBorder.cgColor
            btn.addTarget(self, action: #selector(tapDifficulty(_:)), for: .touchUpInside)
            diffButtons.append(btn)
            difficultyStack.addArrangedSubview(btn)
        }

        dropsBox.frame = CGRect(x: 24, y: 276, width: 294, height: 74)
        dropsBox.backgroundColor = UIColor(red: 0.11, green: 0.06, blue: 0.03, alpha: 0.85)
        dropsBox.layer.cornerRadius = 10
        dropsBox.layer.borderWidth = 1
        dropsBox.layer.borderColor = GunnyTheme.woodBorder.cgColor
        dropsBox.isHidden = true
        rightPanel.addSubview(dropsBox)

        dropsTitleLabel.frame = CGRect(x: 8, y: 5, width: 278, height: 16)
        dropsTitleLabel.text = "🎁 Vật phẩm Boss rơi"
        dropsTitleLabel.font = .systemFont(ofSize: 11, weight: .heavy)
        dropsTitleLabel.textColor = GunnyTheme.gold
        dropsBox.addSubview(dropsTitleLabel)

        dropsIconsStack.translatesAutoresizingMaskIntoConstraints = true
        dropsIconsStack.frame = CGRect(x: 8, y: 26, width: 278, height: 38)
        dropsIconsStack.axis = .horizontal
        dropsIconsStack.spacing = 6
        dropsIconsStack.alignment = .center
        dropsBox.addSubview(dropsIconsStack)

        for _ in 0..<6 {
            let iv = UIImageView()
            iv.contentMode = .scaleAspectFit
            iv.backgroundColor = GunnyTheme.cardBg
            iv.layer.cornerRadius = 6
            iv.layer.borderWidth = 1
            iv.layer.borderColor = GunnyTheme.woodBorder.cgColor
            iv.clipsToBounds = true
            iv.widthAnchor.constraint(equalToConstant: 36).isActive = true
            iv.heightAnchor.constraint(equalToConstant: 36).isActive = true
            dropIconViews.append(iv)
            dropsIconsStack.addArrangedSubview(iv)
        }

        dropsEmptyLabel.frame = CGRect(x: 8, y: 30, width: 278, height: 24)
        dropsEmptyLabel.text = "Chọn ải để xem phần thưởng rơi"
        dropsEmptyLabel.font = .systemFont(ofSize: 10, weight: .medium)
        dropsEmptyLabel.textColor = GunnyTheme.textMuted
        dropsEmptyLabel.isHidden = true
        dropsBox.addSubview(dropsEmptyLabel)

        ticketHintLabel.frame = CGRect(x: 24, y: 354, width: 294, height: 28)
        ticketHintLabel.text = "🎟 Yêu cầu chủ phòng có Vé Đấu Trường Dũng Sĩ"
        ticketHintLabel.font = .systemFont(ofSize: 10, weight: .bold)
        ticketHintLabel.textColor = GunnyTheme.amber
        ticketHintLabel.numberOfLines = 2
        ticketHintLabel.isHidden = true
        rightPanel.addSubview(ticketHintLabel)

        // Nút BẮT ĐẦU / SẴN SÀNG gốc room.swf (100x119 -> scale 1.15x cho dễ bấm)
        startButton.frame = CGRect(x: 112, y: 414, width: 118, height: 136)
        startButton.addTarget(self, action: #selector(tapStartOrCancel), for: .touchUpInside)
        rightPanel.addSubview(startButton)

        searchingBadgeLabel.frame = CGRect(x: 24, y: 376, width: 294, height: 32)
        searchingBadgeLabel.backgroundColor = GunnyTheme.crimson.withAlphaComponent(0.95)
        searchingBadgeLabel.textColor = GunnyTheme.gold
        searchingBadgeLabel.font = .systemFont(ofSize: 12, weight: .black)
        searchingBadgeLabel.textAlignment = .center
        searchingBadgeLabel.text = "⏳ ĐANG GHÉP TRẬN — CHẠM BẮT ĐẦU ĐỂ HUỶ"
        searchingBadgeLabel.layer.cornerRadius = 8
        searchingBadgeLabel.layer.borderWidth = 1.2
        searchingBadgeLabel.layer.borderColor = GunnyTheme.gold.cgColor
        searchingBadgeLabel.clipsToBounds = true
        searchingBadgeLabel.isHidden = true
        rightPanel.addSubview(searchingBadgeLabel)
    }

    private func refreshRoomUI() {
        let gs = GameSession.shared
        guard let room = gs.currentRoom else { return }

        let isDungeon = (room.type == 4)
        if isDungeon {
            roomTitleLabel.text = "Phòng #\(room.id) • 🌋 Viễn Chinh"
        } else {
            let modeStr = gs.isOfflineMode ? "Đấu Bot Offline" : (room.type == 1 ? "Khiêu Chiến PvP" : "Thi Đấu / Gặp Bot")
            roomTitleLabel.text = "Phòng #\(room.id) • \(modeStr)"
        }

        quickBotRow.isHidden = !gs.isOfflineMode || isDungeon
        bottomHintLabel.text = gs.isOfflineMode
            ? "💡 Chạm vào bất kỳ bục trống/Bot #2..#8 nào để Thêm Bot (4 bậc: Tân Thủ/Thường/Cao Thủ/Huyền Thoại), Đuổi hoặc Đóng ô!"
            : "💡 Chạm vào ô trống #2..#8 để Đóng/Mở vị trí chờ người chơi hoặc Bot ghép trận."

        timeSeg.isHidden = isDungeon
        difficultyStack.isHidden = !isDungeon
        dropsBox.isHidden = !isDungeon

        if isDungeon {
            let pve = (room.mapId > 0 && room.mapId != 10000)
                ? AssetManager.shared.pveDungeons.first(where: { $0.id == room.mapId })
                : nil
            if room.mapId <= 0 || room.mapId == 10000 {
                mapNameButton.setTitle("🌋 Chọn Phó Bản Viễn Chinh ▾", for: .normal)
            } else if let pve = pve {
                mapNameButton.setTitle("🌋 \(pve.name) (Lv.\(pve.levelLimits)+) ▾", for: .normal)
            } else {
                mapNameButton.setTitle("🌋 Phó Bản #\(room.mapId) ▾", for: .normal)
            }

            let previewToken = "pve:\(room.mapId)"
            if currentPreviewToken != previewToken {
                currentPreviewToken = previewToken
                mapPreviewImage.image = AssetManager.shared.bundledUIImage(named: "dungeon")
                if room.mapId > 0 && room.mapId != 10000 {
                    AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/map/\(room.mapId)/back.jpg") { [weak self] img in
                        guard let self = self, self.currentPreviewToken == previewToken, let img = img else { return }
                        self.mapPreviewImage.image = img
                    }
                }
            }

            for (lv, btn) in diffButtons.enumerated() {
                let name = difficultyNames[lv]
                if let pve = pve {
                    let supported = pve.hasDifficulty(lv)
                    let unlocked = gs.isPveDifficultyUnlocked(copyId: pve.id, hardLevel: lv)
                    let available = supported && unlocked
                    let selected = (room.hardLevel == lv)
                    btn.setTitle(available ? name : "🔒 \(name)", for: .normal)
                    btn.alpha = available ? 1.0 : 0.35
                    btn.backgroundColor = selected ? GunnyTheme.amber : GunnyTheme.cardBg
                    btn.layer.borderColor = (selected ? GunnyTheme.gold : GunnyTheme.woodBorder).cgColor
                } else {
                    btn.setTitle("🔒 \(name)", for: .normal)
                    btn.alpha = 0.35
                    btn.backgroundColor = GunnyTheme.cardBg
                    btn.layer.borderColor = GunnyTheme.woodBorder.cgColor
                }
            }

            let dropIds = Array((pve?.drops(for: room.hardLevel) ?? []).prefix(6))
            let dropsToken = "\(room.mapId)|\(room.hardLevel)|\(dropIds.map(String.init).joined(separator: ","))"
            if currentDropsToken != dropsToken {
                currentDropsToken = dropsToken
                dropsEmptyLabel.isHidden = !dropIds.isEmpty
                for (i, iv) in dropIconViews.enumerated() {
                    if i < dropIds.count {
                        let tid = dropIds[i]
                        iv.isHidden = false
                        iv.image = nil
                        if let tpl = AssetManager.shared.items[tid] {
                            iv.layer.borderColor = GunnyTheme.qualityColor(tpl.quality).cgColor
                            AssetManager.shared.loadImage(relativePath: AssetManager.shared.iconPath(for: tpl)) { [weak self, weak iv] img in
                                guard let self = self, self.currentDropsToken == dropsToken else { return }
                                iv?.image = img
                            }
                        } else {
                            iv.layer.borderColor = GunnyTheme.woodBorder.cgColor
                        }
                    } else {
                        iv.isHidden = true
                        iv.image = nil
                    }
                }
            }

            ticketHintLabel.isHidden = (pve?.id != 13)
        } else {
            ticketHintLabel.isHidden = true
            let mName = room.mapId > 0 ? (AssetManager.shared.maps[room.mapId]?.name ?? "Map #\(room.mapId)") : "Ngẫu nhiên"
            mapNameButton.setTitle("🗺 Bản đồ: \(mName) ▾", for: .normal)

            let previewToken = "pvp:\(room.mapId)"
            if currentPreviewToken != previewToken {
                currentPreviewToken = previewToken
                if room.mapId > 0 {
                    AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/map/\(room.mapId)/back.jpg") { [weak self] img in
                        guard let self = self, self.currentPreviewToken == previewToken else { return }
                        self.mapPreviewImage.image = img ?? AssetManager.shared.swfImage("hall/raw_12.jpg")
                    }
                } else {
                    mapPreviewImage.image = AssetManager.shared.swfImage("hall/raw_12.jpg")
                }
            }

            let segIdx = room.timeType <= 1 ? 0 : (room.timeType == 2 ? 1 : 2)
            if timeSeg.selectedSegmentIndex != segIdx {
                timeSeg.selectedSegmentIndex = segIdx
            }
        }

        // Cập nhật 8 bục đứng
        for idx in 0..<8 {
            if let occupant = gs.roomPlayers.values.first(where: { $0.place == idx }) {
                let bgKey: String
                switch occupant.team {
                case 1: bgKey = "room/asset.room.view.roomplayeritembluebgasset.png"
                case 2: bgKey = "room/asset.room.view.roomplayeritemredbgasset.png"
                default: bgKey = "room/asset.room.view.roomplayeritemyellowbgasset.png"
                }
                slotBgImages[idx].image = AssetManager.shared.swfImage(bgKey)
                slotAvatars[idx].isHidden = false
                slotAvatars[idx].configure(with: occupant.player)
                slotHostBadges[idx].isHidden = !occupant.isHost
                slotReadyBadges[idx].isHidden = occupant.isHost || !occupant.isReady
                slotLabels[idx].textColor = .white
                slotLabels[idx].text = "\(occupant.player.nickName)\nLv.\(occupant.player.grade)"
            } else {
                let isOpen = idx < gs.roomPlacesOpen.count ? gs.roomPlacesOpen[idx] : true
                let bgKey = isOpen
                    ? "room/asset.room.view.roomplayeritemwaitbgasset.png"
                    : "room/asset.room.view.roomplayeritemclosebgasset.png"
                slotBgImages[idx].image = AssetManager.shared.swfImage(bgKey)
                slotAvatars[idx].isHidden = true
                slotHostBadges[idx].isHidden = true
                slotReadyBadges[idx].isHidden = true
                slotLabels[idx].textColor = isOpen ? UIColor(white: 0.92, alpha: 0.85) : UIColor(white: 0.65, alpha: 0.75)
                if isOpen {
                    slotLabels[idx].text = gs.isOfflineMode ? "Ô #\(idx + 1)\n+ Bot / Đóng" : "Ô trống #\(idx + 1)"
                } else {
                    slotLabels[idx].text = "🔒 Đã đóng"
                }
            }
        }

        let isSelfHost = gs.roomPlayers.values.first(where: { $0.player.id == gs.selfPlayer.id })?.isHost ?? true
        if isSelfHost {
            startButton.updateSpriteKeys(
                normalKey: "room/room.view.roomview.startbtnasset_f0.png",
                highlightKey: "room/room.view.roomview.startbtnasset_f1.png"
            )
        } else {
            startButton.updateSpriteKeys(
                normalKey: "room/room.view.roomview.prepbtnasset_f0.png",
                highlightKey: "room/room.view.roomview.prepbtnasset_f1.png"
            )
        }
        searchingBadgeLabel.isHidden = !gs.isMatchSearching
    }

    // MARK: - Slot / Bot Management

    @objc private func tapSlotCard(_ gr: UITapGestureRecognizer) {
        guard let idx = gr.view?.tag, idx > 0 else { return }
        let gs = GameSession.shared
        GunnySoundManager.shared.playButtonClick()

        if !gs.isOfflineMode {
            guard gs.roomPlayers.values.first(where: { $0.place == idx }) == nil else { return }
            let currentlyOpen = idx < gs.roomPlacesOpen.count ? gs.roomPlacesOpen[idx] : true
            gs.toggleRoomPlace(place: idx, open: !currentlyOpen)
            return
        }

        let occupant = gs.roomPlayers.values.first(where: { $0.place == idx })
        let currentlyOpen = idx < gs.roomPlacesOpen.count ? gs.roomPlacesOpen[idx] : true

        let sheet = UIAlertController(
            title: occupant != nil ? "⚙️ Bục #\(idx + 1): \(occupant!.player.nickName)" : "⚙️ Tuỳ Chỉnh Bục #\(idx + 1)",
            message: "Chọn hành động cho vị trí này",
            preferredStyle: .actionSheet
        )

        for diff in OfflineBotDifficulty.allCases {
            sheet.addAction(UIAlertAction(title: "🤖 Thêm Bot Đỏ • \(diff.title)", style: .default) { _ in
                GunnySoundManager.shared.playButtonClick()
                gs.offlineAddBot(atPlace: idx, team: 2, difficulty: diff)
            })
        }
        for diff in OfflineBotDifficulty.allCases {
            sheet.addAction(UIAlertAction(title: "🤝 Thêm Bot Xanh • \(diff.title)", style: .default) { _ in
                GunnySoundManager.shared.playButtonClick()
                gs.offlineAddBot(atPlace: idx, team: 1, difficulty: diff)
            })
        }

        if occupant != nil {
            sheet.addAction(UIAlertAction(title: "🗑 Đuổi Bot", style: .destructive) { _ in
                GunnySoundManager.shared.playBackClick()
                gs.offlineRemoveOrToggleSlot(atPlace: idx, open: true)
            })
        } else {
            sheet.addAction(UIAlertAction(title: currentlyOpen ? "🔒 Đóng Ô Này" : "🔓 Mở Ô Này", style: .default) { _ in
                GunnySoundManager.shared.playButtonClick()
                gs.offlineRemoveOrToggleSlot(atPlace: idx, open: !currentlyOpen)
            })
        }

        sheet.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        if let pop = sheet.popoverPresentationController, let source = gr.view {
            pop.sourceView = source
            pop.sourceRect = source.bounds
        }
        present(sheet, animated: true)
    }

    @objc private func tapQuickAddEnemyBot() {
        let gs = GameSession.shared
        guard gs.isOfflineMode else { return }
        GunnySoundManager.shared.playButtonClick()
        if let freePlace = (1..<8).first(where: { p in
            let open = p < gs.roomPlacesOpen.count ? gs.roomPlacesOpen[p] : true
            return open && !gs.roomPlayers.values.contains(where: { $0.place == p })
        }) {
            gs.offlineAddBot(atPlace: freePlace, team: 2, difficulty: .normal)
        } else {
            gs.onToastMessage?("Đã đầy 8 vị trí trong phòng!")
        }
    }

    @objc private func tapQuickAddAllyBot() {
        let gs = GameSession.shared
        guard gs.isOfflineMode else { return }
        GunnySoundManager.shared.playButtonClick()
        if let freePlace = (1..<8).first(where: { p in
            let open = p < gs.roomPlacesOpen.count ? gs.roomPlacesOpen[p] : true
            return open && !gs.roomPlayers.values.contains(where: { $0.place == p })
        }) {
            gs.offlineAddBot(atPlace: freePlace, team: 1, difficulty: .normal)
        } else {
            gs.onToastMessage?("Đã đầy 8 vị trí trong phòng!")
        }
    }

    @objc private func tapQuickClearBots() {
        let gs = GameSession.shared
        guard gs.isOfflineMode else { return }
        GunnySoundManager.shared.playBackClick()
        for p in 1..<8 where gs.roomPlayers.values.contains(where: { $0.place == p }) {
            gs.offlineRemoveOrToggleSlot(atPlace: p, open: true)
        }
    }

    // MARK: - Map & Setup

    @objc private func tapSelectMapOrDungeon() {
        let gs = GameSession.shared
        guard let room = gs.currentRoom else { return }
        GunnySoundManager.shared.playButtonClick()

        if room.type == 4 {
            openDungeonPicker()
            return
        }

        let picker = MapListPickerViewController(currentMapId: room.mapId) { selectedMapId in
            gs.updateRoomSetup(mapId: selectedMapId, roomType: room.type, timeType: room.timeType)
        }
        picker.modalPresentationStyle = .overFullScreen
        present(picker, animated: true)
    }

    private func openDungeonPicker() {
        let picker = PveDungeonPickerViewController()
        picker.modalPresentationStyle = .overFullScreen
        present(picker, animated: true)
    }

    @objc private func tapDifficulty(_ sender: UIButton) {
        let gs = GameSession.shared
        guard let room = gs.currentRoom, room.type == 4 else { return }
        let lv = sender.tag
        guard lv >= 0 && lv < difficultyNames.count else { return }
        GunnySoundManager.shared.playButtonClick()

        guard let pve = AssetManager.shared.pveDungeons.first(where: { $0.id == room.mapId }) else {
            openDungeonPicker()
            return
        }

        if !pve.hasDifficulty(lv) {
            gs.onToastMessage?("⚠️ Phó bản \(pve.name) không có độ khó \(difficultyNames[lv])!")
            return
        }
        if !gs.isPveDifficultyUnlocked(copyId: pve.id, hardLevel: lv) {
            gs.onToastMessage?("🔒 Cần vượt độ khó trước đó để mở \(difficultyNames[lv])!")
            return
        }

        gs.updateRoomSetup(
            mapId: pve.id,
            roomType: 4,
            timeType: room.timeType,
            hardLevel: lv,
            levelLimits: pve.levelLimits
        )
    }

    @objc private func onTimeChanged() {
        guard let room = GameSession.shared.currentRoom else { return }
        GunnySoundManager.shared.playButtonClick()
        let tType = timeSeg.selectedSegmentIndex + 1
        GameSession.shared.updateRoomSetup(mapId: room.mapId, roomType: room.type, timeType: tType)
    }

    @objc private func tapStartOrCancel() {
        guard !isLaunchingMatch else { return }
        GunnySoundManager.shared.playButtonClick()
        let gs = GameSession.shared
        if gs.isMatchSearching {
            gs.cancelMatchPickup()
            return
        }

        if let room = gs.currentRoom, room.type == 4 && (room.mapId <= 0 || room.mapId == 10000) {
            let isHost = gs.roomPlayers.values.first(where: { $0.player.id == gs.selfPlayer.id })?.isHost ?? true
            if isHost {
                openDungeonPicker()
            } else {
                gs.onToastMessage?("⚠️ Chủ phòng chưa chọn Phó Bản Viễn Chinh!")
            }
            return
        }

        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()

        if gs.isOfflineMode {
            presentVsLoadingAndStart()
        } else {
            gs.startOrReadyRoom()
        }
    }

    private func presentVsLoadingAndStart() {
        isLaunchingMatch = true
        let overlay = VsLoadingOverlayView(slots: Array(GameSession.shared.roomPlayers.values))
        overlay.frame = stageContainer.stageView.bounds
        overlay.alpha = 0
        stageContainer.stageView.addSubview(overlay)
        vsLoadingOverlay = overlay

        UIView.animate(withDuration: 0.16) {
            overlay.alpha = 1.0
        }

        overlay.runProgressAnimation(duration: 0.90) { [weak self] in
            self?.isLaunchingMatch = false
            GameSession.shared.startOrReadyRoom()
        }
    }

    @objc private func tapLeaveRoom() {
        GunnySoundManager.shared.playBackClick()
        GameSession.shared.leaveRoom()
    }

    @objc private func tapOpenShop() {
        GunnySoundManager.shared.playButtonClick()
        let vc = ShopViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func tapOpenForge() {
        GunnySoundManager.shared.playButtonClick()
        let vc = ForgeViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func tapOpenBag() {
        GunnySoundManager.shared.playButtonClick()
        present(BagEquipViewController(), animated: true)
    }

    @objc private func tapOpenBotTool() {
        GunnySoundManager.shared.playButtonClick()
        present(HostBotPanelViewController(), animated: true)
    }
}

// MARK: - VS Loading Overlay (1000x600)

private final class VsLoadingOverlayView: UIView {
    private let progressFill = UIView()
    private let percentLabel = UILabel()
    private var displayLink: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private var animDuration: TimeInterval = 0.9
    private var completionHandler: (() -> Void)?

    init(slots: [RoomPlayerSlot]) {
        super.init(frame: CGRect(x: 0, y: 0, width: 1000, height: 600))
        buildUI(slots: slots)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        displayLink?.invalidate()
    }

    private func buildUI(slots: [RoomPlayerSlot]) {
        let bgIv = UIImageView(frame: bounds)
        bgIv.image = AssetManager.shared.swfImage("room/asset.roomloading.bg.jpg")
            ?? AssetManager.shared.swfImage("hall/raw_12.jpg")
        bgIv.contentMode = .scaleToFill
        addSubview(bgIv)

        let modeBanner = UIImageView(frame: CGRect(x: 301, y: 12, width: 398, height: 122))
        modeBanner.image = AssetManager.shared.swfImage("room/asset.roomloading.gamemode_0.png")
        modeBanner.contentMode = .scaleAspectFit
        addSubview(modeBanner)

        let vsImg = UIImageView(frame: CGRect(x: 410, y: 210, width: 180, height: 150))
        vsImg.image = AssetManager.shared.swfImage("room/asset.roomloading.versusanimation.png")
        vsImg.contentMode = .scaleAspectFit
        addSubview(vsImg)
        if vsImg.image == nil {
            let fallbackVs = UILabel(frame: vsImg.frame)
            fallbackVs.text = "VS"
            fallbackVs.font = .systemFont(ofSize: 64, weight: .black)
            fallbackVs.textColor = GunnyTheme.gold
            fallbackVs.textAlignment = .center
            addSubview(fallbackVs)
        }

        let team1 = slots.filter { $0.team == 1 }.sorted { $0.place < $1.place }
        var team2 = slots.filter { $0.team != 1 }.sorted { $0.place < $1.place }
        if team2.isEmpty {
            var bot = PlayerProfile()
            bot.id = -999
            bot.nickName = "Bot Đối Thủ"
            bot.grade = max(1, GameSession.shared.selfPlayer.grade)
            team2.append(RoomPlayerSlot(place: 1, team: 2, isReady: true, isHost: false, player: bot))
        }

        renderTeamCards(team1, isBlue: true, baseX: 28, dir: 1)
        renderTeamCards(team2, isBlue: false, baseX: 801, dir: -1)

        // Thanh % ở đáy màn VS Loading
        let track = UIView(frame: CGRect(x: 200, y: 534, width: 600, height: 24))
        track.backgroundColor = UIColor(red: 0.08, green: 0.05, blue: 0.03, alpha: 0.90)
        track.layer.cornerRadius = 12
        track.layer.borderWidth = 1.6
        track.layer.borderColor = GunnyTheme.gold.cgColor
        track.clipsToBounds = true
        addSubview(track)

        progressFill.frame = CGRect(x: 0, y: 0, width: 0, height: 24)
        progressFill.backgroundColor = GunnyTheme.amber
        track.addSubview(progressFill)

        percentLabel.frame = CGRect(x: 200, y: 504, width: 600, height: 26)
        percentLabel.font = .monospacedDigitSystemFont(ofSize: 16, weight: .black)
        percentLabel.textColor = GunnyTheme.gold
        percentLabel.textAlignment = .center
        percentLabel.text = "ĐANG TẢI TRẬN ĐẤU... 0%"
        percentLabel.layer.shadowColor = UIColor.black.cgColor
        percentLabel.layer.shadowOpacity = 0.95
        percentLabel.layer.shadowRadius = 2
        percentLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        addSubview(percentLabel)
    }

    private func renderTeamCards(_ list: [RoomPlayerSlot], isBlue: Bool, baseX: CGFloat, dir: CGFloat) {
        let cardBgImg = AssetManager.shared.swfImage(
            isBlue ? "room/asset.roomloading.characterbg_blue.png" : "room/asset.roomloading.characterbg_red.png"
        )
        let shown = Array(list.prefix(4))
        for (i, slot) in shown.enumerated() {
            let col = i % 2
            let row = i / 2
            let finalX = isBlue ? (28 + CGFloat(col) * 182) : (801 - CGFloat(col) * 182)
            let y: CGFloat = shown.count <= 2 ? 186 : (126 + CGFloat(row) * 186)

            let card = UIView(frame: CGRect(x: finalX, y: y, width: 171, height: 180))
            let bg = UIImageView(frame: card.bounds)
            bg.image = cardBgImg
            bg.contentMode = .scaleToFill
            card.addSubview(bg)

            let av = ChibiAvatarView()
            av.translatesAutoresizingMaskIntoConstraints = true
            av.frame = CGRect(x: 26, y: 20, width: 120, height: 112)
            av.configure(with: slot.player)
            card.addSubview(av)

            let nameLbl = UILabel(frame: CGRect(x: 8, y: 136, width: 155, height: 34))
            nameLbl.text = "\(slot.player.nickName)\nLv.\(slot.player.grade)"
            nameLbl.font = .systemFont(ofSize: 12, weight: .black)
            nameLbl.textColor = .white
            nameLbl.textAlignment = .center
            nameLbl.numberOfLines = 2
            nameLbl.layer.shadowColor = UIColor.black.cgColor
            nameLbl.layer.shadowOpacity = 0.95
            nameLbl.layer.shadowRadius = 2
            nameLbl.layer.shadowOffset = CGSize(width: 0, height: 1)
            card.addSubview(nameLbl)

            addSubview(card)
        }
    }

    func runProgressAnimation(duration: TimeInterval, completion: @escaping () -> Void) {
        displayLink?.invalidate()
        animDuration = max(0.35, duration)
        completionHandler = completion
        startTime = CACurrentMediaTime()

        let link = CADisplayLink(target: self, selector: #selector(stepProgress))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func stepProgress() {
        let elapsed = CACurrentMediaTime() - startTime
        let t = max(0.0, min(1.0, elapsed / animDuration))
        let pct = Int((t * 100.0).rounded())
        progressFill.frame.size.width = 600.0 * CGFloat(t)
        percentLabel.text = "ĐANG TẢI TRẬN ĐẤU... \(pct)%"
        if t >= 1.0 {
            displayLink?.invalidate()
            displayLink = nil
            let cb = completionHandler
            completionHandler = nil
            cb?()
        }
    }
}

// MARK: - MapListPickerViewController (Hỗ trợ tất cả bản đồ trong offline_db / server)

private final class MapListPickerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate {
    private let currentMapId: Int
    private let onSelect: (Int) -> Void

    private let searchField = UITextField()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var allMaps: [MapMeta] = []
    private var filteredMaps: [MapMeta] = []

    init(currentMapId: Int, onSelect: @escaping (Int) -> Void) {
        self.currentMapId = currentMapId
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.02, blue: 0.01, alpha: 0.88)

        let pvp = AssetManager.shared.orderedPvPMaps
        let others = AssetManager.shared.maps.values
            .filter { m in !pvp.contains(where: { $0.id == m.id }) }
            .sorted { $0.id < $1.id }
        allMaps = pvp + others
        filteredMaps = allMaps

        buildUI()
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "🗺 CHỌN BẢN ĐỒ CHIẾN ĐẤU (\(allMaps.count) MAP)"
        titleLbl.font = .systemFont(ofSize: 16, weight: .black)
        titleLbl.textColor = GunnyTheme.gold

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 12)
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        closeBtn.addTarget(self, action: #selector(tapClose), for: .touchUpInside)

        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.backgroundColor = UIColor(red: 0.06, green: 0.04, blue: 0.02, alpha: 0.92)
        searchField.textColor = .white
        searchField.font = .systemFont(ofSize: 13, weight: .medium)
        searchField.layer.cornerRadius = 8
        searchField.layer.borderWidth = 1
        searchField.layer.borderColor = GunnyTheme.woodBorder.cgColor
        searchField.attributedPlaceholder = NSAttributedString(
            string: "🔍 Tìm tên bản đồ hoặc số ID...",
            attributes: [.foregroundColor: GunnyTheme.textMuted.withAlphaComponent(0.6)]
        )
        searchField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 8))
        searchField.leftViewMode = .always
        searchField.clearButtonMode = .whileEditing
        searchField.delegate = self
        searchField.addTarget(self, action: #selector(onSearchChanged), for: .editingChanged)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.72)
        tableView.layer.cornerRadius = 12
        tableView.separatorColor = GunnyTheme.woodBorder.withAlphaComponent(0.35)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 46

        panel.addSubview(titleLbl)
        panel.addSubview(closeBtn)
        panel.addSubview(searchField)
        panel.addSubview(tableView)

        NSLayoutConstraint.activate([
            panel.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            panel.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            panel.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.78),
            panel.heightAnchor.constraint(equalTo: safe.heightAnchor, multiplier: 0.88),

            titleLbl.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),
            titleLbl.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 16),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),

            searchField.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 10),
            searchField.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            searchField.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            searchField.heightAnchor.constraint(equalToConstant: 36),

            tableView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: searchField.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: searchField.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -12)
        ])
    }

    @objc private func onSearchChanged() {
        let q = (searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty {
            filteredMaps = allMaps
        } else {
            filteredMaps = allMaps.filter { $0.name.lowercased().contains(q) || "\($0.id)".contains(q) }
        }
        tableView.reloadData()
    }

    @objc private func tapClose() {
        GunnySoundManager.shared.playBackClick()
        dismiss(animated: true)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        1 + filteredMaps.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "MapPickCell")
            ?? UITableViewCell(style: .value1, reuseIdentifier: "MapPickCell")
        cell.backgroundColor = .clear
        cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        cell.detailTextLabel?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)

        if indexPath.row == 0 {
            cell.textLabel?.text = "🎲 Ngẫu nhiên"
            cell.textLabel?.textColor = GunnyTheme.gold
            cell.detailTextLabel?.text = currentMapId == 0 ? "✓ Đang chọn" : "#0"
            cell.detailTextLabel?.textColor = GunnyTheme.emerald
            return cell
        }

        let m = filteredMaps[indexPath.row - 1]
        cell.textLabel?.text = "\(m.name)"
        cell.textLabel?.textColor = (m.id == currentMapId) ? GunnyTheme.gold : .white
        cell.detailTextLabel?.text = (m.id == currentMapId) ? "✓ #\(m.id)" : "#\(m.id) • \(m.foreW)x\(m.foreH)"
        cell.detailTextLabel?.textColor = (m.id == currentMapId) ? GunnyTheme.emerald : GunnyTheme.textMuted
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        GunnySoundManager.shared.playButtonClick()
        let pickedId = indexPath.row == 0 ? 0 : filteredMaps[indexPath.row - 1].id
        dismiss(animated: true) { [onSelect] in
            onSelect(pickedId)
        }
    }
}

// MARK: - PveDungeonPickerViewController

final class PveDungeonPickerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var dungeons: [PveDungeonMeta] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.02, blue: 0.01, alpha: 0.88)

        let filtered = AssetManager.shared.pveDungeons.filter { $0.type == 4 }
        dungeons = filtered.isEmpty ? AssetManager.shared.pveDungeons : filtered

        buildUI()
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "🌋 CHỌN PHÓ BẢN VIỄN CHINH PVE"
        titleLbl.font = .systemFont(ofSize: 16, weight: .black)
        titleLbl.textColor = GunnyTheme.gold

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 12)
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        closeBtn.addTarget(self, action: #selector(tapClose), for: .touchUpInside)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.72)
        tableView.layer.cornerRadius = 12
        tableView.separatorColor = GunnyTheme.woodBorder.withAlphaComponent(0.4)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 104
        tableView.register(PveDungeonCell.self, forCellReuseIdentifier: "PveDungeonCell")

        panel.addSubview(titleLbl)
        panel.addSubview(closeBtn)
        panel.addSubview(tableView)

        NSLayoutConstraint.activate([
            panel.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            panel.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            panel.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.86),
            panel.heightAnchor.constraint(equalTo: safe.heightAnchor, multiplier: 0.88),

            titleLbl.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),
            titleLbl.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 16),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),

            tableView.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 10),
            tableView.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 12),
            tableView.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),
            tableView.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -12)
        ])
    }

    @objc private func tapClose() {
        GunnySoundManager.shared.playBackClick()
        dismiss(animated: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        max(1, dungeons.count)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if dungeons.isEmpty {
            let empty = UITableViewCell(style: .default, reuseIdentifier: "EmptyPve")
            empty.backgroundColor = .clear
            empty.textLabel?.textColor = GunnyTheme.textMuted
            empty.textLabel?.textAlignment = .center
            empty.textLabel?.text = "Chưa có dữ liệu Phó Bản Viễn Chinh từ máy chủ."
            empty.selectionStyle = .none
            return empty
        }
        let cell = tableView.dequeueReusableCell(withIdentifier: "PveDungeonCell", for: indexPath) as! PveDungeonCell
        cell.configure(with: dungeons[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < dungeons.count else { return }
        let pve = dungeons[indexPath.row]
        GunnySoundManager.shared.playButtonClick()

        let hard = (0...3).first {
            pve.hasDifficulty($0) && GameSession.shared.isPveDifficultyUnlocked(copyId: pve.id, hardLevel: $0)
        } ?? pve.firstAvailableDifficulty

        GameSession.shared.updateRoomSetup(
            mapId: pve.id,
            roomType: 4,
            timeType: 3,
            hardLevel: hard,
            levelLimits: pve.levelLimits
        )
        dismiss(animated: true)
    }
}

private final class PveDungeonCell: UITableViewCell {
    private let nameLabel = UILabel()
    private let levelBadge = UILabel()
    private let descLabel = UILabel()
    private let diffLabel = UILabel()
    private let dropsStack = UIStackView()
    private var iconViews: [UIImageView] = []
    private var dungeonTagId: Int = 0

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectedBackgroundView = {
            let v = UIView()
            v.backgroundColor = GunnyTheme.amber.withAlphaComponent(0.22)
            return v
        }()

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 14, weight: .black)
        nameLabel.textColor = GunnyTheme.gold

        levelBadge.translatesAutoresizingMaskIntoConstraints = false
        levelBadge.font = .systemFont(ofSize: 10, weight: .heavy)
        levelBadge.textColor = .white
        levelBadge.backgroundColor = GunnyTheme.amber.withAlphaComponent(0.85)
        levelBadge.layer.cornerRadius = 6
        levelBadge.clipsToBounds = true
        levelBadge.textAlignment = .center

        descLabel.translatesAutoresizingMaskIntoConstraints = false
        descLabel.font = .systemFont(ofSize: 11, weight: .medium)
        descLabel.textColor = GunnyTheme.textMuted
        descLabel.numberOfLines = 2

        diffLabel.translatesAutoresizingMaskIntoConstraints = false
        diffLabel.font = .systemFont(ofSize: 11, weight: .bold)
        diffLabel.textColor = GunnyTheme.sky

        dropsStack.translatesAutoresizingMaskIntoConstraints = false
        dropsStack.axis = .horizontal
        dropsStack.spacing = 4
        dropsStack.alignment = .center

        for _ in 0..<5 {
            let iv = UIImageView()
            iv.translatesAutoresizingMaskIntoConstraints = false
            iv.contentMode = .scaleAspectFit
            iv.backgroundColor = GunnyTheme.cardBg
            iv.layer.cornerRadius = 5
            iv.layer.borderWidth = 1
            iv.layer.borderColor = GunnyTheme.woodBorder.cgColor
            iv.clipsToBounds = true
            NSLayoutConstraint.activate([
                iv.widthAnchor.constraint(equalToConstant: 28),
                iv.heightAnchor.constraint(equalToConstant: 28)
            ])
            iconViews.append(iv)
            dropsStack.addArrangedSubview(iv)
        }

        for v in [nameLabel, levelBadge, descLabel, diffLabel, dropsStack] {
            contentView.addSubview(v)
        }

        NSLayoutConstraint.activate([
            nameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            nameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),

            levelBadge.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
            levelBadge.leadingAnchor.constraint(equalTo: nameLabel.trailingAnchor, constant: 8),
            levelBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 48),
            levelBadge.heightAnchor.constraint(equalToConstant: 18),

            dropsStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            dropsStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),

            descLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            descLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            descLabel.trailingAnchor.constraint(lessThanOrEqualTo: dropsStack.leadingAnchor, constant: -10),

            diffLabel.topAnchor.constraint(equalTo: descLabel.bottomAnchor, constant: 4),
            diffLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            diffLabel.trailingAnchor.constraint(lessThanOrEqualTo: dropsStack.leadingAnchor, constant: -10),
            diffLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -8)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with pve: PveDungeonMeta) {
        dungeonTagId = pve.id
        nameLabel.text = "🌋 \(pve.name)"
        levelBadge.text = " Lv.\(pve.levelLimits)+ "

        let rawDesc = pve.description.trimmingCharacters(in: .whitespacesAndNewlines)
        let tipDesc = pve.adviceTips.trimmingCharacters(in: .whitespacesAndNewlines)
        var desc = !rawDesc.isEmpty ? rawDesc : (!tipDesc.isEmpty ? tipDesc : "Phó bản Viễn Chinh hợp tác săn Boss & nhận trang bị hiếm.")
        if pve.id == 13 {
            desc += " • 🎟 Cần Vé Đấu Trường Dũng Sĩ"
        }
        descLabel.text = desc

        let names = ["Dễ", "Thường", "Khó", "Anh Hùng"]
        var diffParts: [String] = []
        for lv in 0...3 where pve.hasDifficulty(lv) {
            let unlocked = GameSession.shared.isPveDifficultyUnlocked(copyId: pve.id, hardLevel: lv)
            diffParts.append(unlocked ? names[lv] : "🔒\(names[lv])")
        }
        diffLabel.text = diffParts.isEmpty ? "Mặc định" : "Độ khó: " + diffParts.joined(separator: " • ")

        let previewHard = (0...3).first {
            pve.hasDifficulty($0) && GameSession.shared.isPveDifficultyUnlocked(copyId: pve.id, hardLevel: $0)
        } ?? pve.firstAvailableDifficulty
        let drops = Array(pve.drops(for: previewHard).prefix(5))

        for (idx, iv) in iconViews.enumerated() {
            if idx < drops.count {
                let tid = drops[idx]
                iv.isHidden = false
                iv.image = nil
                if let tpl = AssetManager.shared.items[tid] {
                    iv.layer.borderColor = GunnyTheme.qualityColor(tpl.quality).cgColor
                    let expectedId = pve.id
                    AssetManager.shared.loadImage(relativePath: AssetManager.shared.iconPath(for: tpl)) { [weak self, weak iv] img in
                        guard let self = self, self.dungeonTagId == expectedId else { return }
                        iv?.image = img
                    }
                } else {
                    iv.layer.borderColor = GunnyTheme.woodBorder.cgColor
                }
            } else {
                iv.isHidden = true
                iv.image = nil
            }
        }
    }
}
