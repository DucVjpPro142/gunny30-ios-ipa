import UIKit

final class RoomViewController: UIViewController {
    private let bgImageView = UIImageView()
    private let roomTitleLabel = UILabel()
    private let mapPreviewImage = UIImageView()
    private let mapNameButton = GunnyTheme.makeActionButton(title: "🗺 Bản đồ: Ngẫu nhiên", bg: GunnyTheme.cardBg, fontSize: 13)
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

    private let startButton = GunnyTheme.makeActionButton(title: "⚔️ BẮT ĐẦU TRẬN", bg: GunnyTheme.amber, fontSize: 17)

    private var slotCards: [UIView] = []
    private var slotAvatars: [ChibiAvatarView] = []
    private var slotLabels: [UILabel] = []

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
        let safe = view.safeAreaLayoutGuide

        bgImageView.translatesAutoresizingMaskIntoConstraints = false
        bgImageView.contentMode = .scaleAspectFill
        bgImageView.clipsToBounds = true
        bgImageView.image = AssetManager.shared.bundledUIImage(named: "consortia")
            ?? AssetManager.shared.bundledUIImage(named: "active")
        view.addSubview(bgImageView)

        let bgOverlay = UIView()
        bgOverlay.translatesAutoresizingMaskIntoConstraints = false
        bgOverlay.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.78)
        view.addSubview(bgOverlay)

        let header = GunnyTheme.makePanel(corner: 14, borderGold: true)
        view.addSubview(header)

        let backBtn = GunnyTheme.makeActionButton(title: "◀ Rời Phòng", bg: GunnyTheme.crimson, fontSize: 12)
        backBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        backBtn.addTarget(self, action: #selector(tapLeaveRoom), for: .touchUpInside)
        backBtn.setContentHuggingPriority(.required, for: .horizontal)
        backBtn.setContentCompressionResistancePriority(.required, for: .horizontal)

        roomTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        roomTitleLabel.font = .systemFont(ofSize: 15, weight: .black)
        roomTitleLabel.textColor = GunnyTheme.gold
        roomTitleLabel.adjustsFontSizeToFitWidth = true
        roomTitleLabel.minimumScaleFactor = 0.72

        let shopBtn = GunnyTheme.makeActionButton(title: "🛒 Shop", bg: GunnyTheme.amber, fontSize: 12)
        shopBtn.addTarget(self, action: #selector(tapOpenShop), for: .touchUpInside)

        let forgeBtn = GunnyTheme.makeActionButton(title: "⚒ Rèn", bg: UIColor(red: 0.56, green: 0.28, blue: 0.12, alpha: 1.0), fontSize: 12)
        forgeBtn.addTarget(self, action: #selector(tapOpenForge), for: .touchUpInside)

        let bagBtn = GunnyTheme.makeActionButton(title: "🎒 Đổi Đồ", bg: GunnyTheme.sky, fontSize: 12)
        bagBtn.addTarget(self, action: #selector(tapOpenBag), for: .touchUpInside)

        let botBtn = GunnyTheme.makeActionButton(title: "🤖 Chỉnh Bot", bg: UIColor(red: 0.45, green: 0.22, blue: 0.56, alpha: 1.0), fontSize: 12)
        botBtn.isHidden = !(GameSession.shared.endpoint?.isHostAuthorized ?? false)
        botBtn.addTarget(self, action: #selector(tapOpenBotTool), for: .touchUpInside)

        for b in [shopBtn, forgeBtn, bagBtn, botBtn] {
            b.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
            b.setContentHuggingPriority(.required, for: .horizontal)
            b.setContentCompressionResistancePriority(.required, for: .horizontal)
        }

        let headerRightStack = UIStackView(arrangedSubviews: [shopBtn, forgeBtn, bagBtn, botBtn])
        headerRightStack.translatesAutoresizingMaskIntoConstraints = false
        headerRightStack.axis = .horizontal
        headerRightStack.spacing = 6

        header.addSubview(backBtn)
        header.addSubview(roomTitleLabel)
        header.addSubview(headerRightStack)

        // 8 Player Slots Grid (2 rows x 4 columns)
        let slotsPanel = GunnyTheme.makePanel(corner: 16, borderGold: false)
        view.addSubview(slotsPanel)

        let rowsStack = UIStackView()
        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        rowsStack.axis = .vertical
        rowsStack.distribution = .fillEqually
        rowsStack.spacing = 8
        slotsPanel.addSubview(rowsStack)

        for r in 0..<2 {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8
            for c in 0..<4 {
                let idx = r * 4 + c
                let card = UIView()
                card.backgroundColor = GunnyTheme.cardBg.withAlphaComponent(0.88)
                card.layer.cornerRadius = 12
                card.layer.borderWidth = 1.2
                card.layer.borderColor = GunnyTheme.woodBorder.cgColor
                card.tag = idx
                let tap = UITapGestureRecognizer(target: self, action: #selector(tapSlotCard(_:)))
                card.addGestureRecognizer(tap)

                let av = ChibiAvatarView()
                av.isHidden = true
                card.addSubview(av)

                let lbl = UILabel()
                lbl.translatesAutoresizingMaskIntoConstraints = false
                lbl.font = .systemFont(ofSize: 11, weight: .bold)
                lbl.textColor = .white
                lbl.textAlignment = .center
                lbl.numberOfLines = 2
                card.addSubview(lbl)

                NSLayoutConstraint.activate([
                    av.topAnchor.constraint(equalTo: card.topAnchor, constant: 4),
                    av.centerXAnchor.constraint(equalTo: card.centerXAnchor),
                    av.widthAnchor.constraint(equalTo: card.widthAnchor, multiplier: 0.82),
                    av.bottomAnchor.constraint(equalTo: lbl.topAnchor, constant: -2),

                    lbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 4),
                    lbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -4),
                    lbl.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6)
                ])

                slotCards.append(card)
                slotAvatars.append(av)
                slotLabels.append(lbl)
                row.addArrangedSubview(card)
            }
            rowsStack.addArrangedSubview(row)
        }

        // Right Setup Sidebar
        let rightPanel = GunnyTheme.makePanel(corner: 16, borderGold: false)
        view.addSubview(rightPanel)

        mapPreviewImage.translatesAutoresizingMaskIntoConstraints = false
        mapPreviewImage.contentMode = .scaleAspectFill
        mapPreviewImage.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.90)
        mapPreviewImage.layer.cornerRadius = 10
        mapPreviewImage.layer.borderWidth = 1
        mapPreviewImage.layer.borderColor = GunnyTheme.woodBorder.cgColor
        mapPreviewImage.clipsToBounds = true

        mapNameButton.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        mapNameButton.titleLabel?.adjustsFontSizeToFitWidth = true
        mapNameButton.titleLabel?.minimumScaleFactor = 0.72
        mapNameButton.addTarget(self, action: #selector(tapSelectMapOrDungeon), for: .touchUpInside)

        timeSeg.translatesAutoresizingMaskIntoConstraints = false
        timeSeg.selectedSegmentIndex = 1
        timeSeg.backgroundColor = GunnyTheme.cardBg
        timeSeg.selectedSegmentTintColor = GunnyTheme.amber
        timeSeg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 13, weight: .bold)], for: .normal)
        timeSeg.addTarget(self, action: #selector(onTimeChanged), for: .valueChanged)

        // PVE Difficulty Buttons
        difficultyStack.translatesAutoresizingMaskIntoConstraints = false
        difficultyStack.axis = .horizontal
        difficultyStack.distribution = .fillEqually
        difficultyStack.spacing = 4
        difficultyStack.isHidden = true

        for (idx, name) in difficultyNames.enumerated() {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false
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

        // PVE Boss Drops Box
        dropsBox.translatesAutoresizingMaskIntoConstraints = false
        dropsBox.backgroundColor = UIColor(red: 0.11, green: 0.06, blue: 0.03, alpha: 0.85)
        dropsBox.layer.cornerRadius = 10
        dropsBox.layer.borderWidth = 1
        dropsBox.layer.borderColor = GunnyTheme.woodBorder.cgColor
        dropsBox.isHidden = true

        dropsTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        dropsTitleLabel.text = "🎁 Vật phẩm Boss rơi"
        dropsTitleLabel.font = .systemFont(ofSize: 11, weight: .heavy)
        dropsTitleLabel.textColor = GunnyTheme.gold

        dropsIconsStack.translatesAutoresizingMaskIntoConstraints = false
        dropsIconsStack.axis = .horizontal
        dropsIconsStack.spacing = 5
        dropsIconsStack.alignment = .center
        dropsIconsStack.distribution = .fill

        for _ in 0..<6 {
            let iv = UIImageView()
            iv.translatesAutoresizingMaskIntoConstraints = false
            iv.contentMode = .scaleAspectFit
            iv.backgroundColor = GunnyTheme.cardBg
            iv.layer.cornerRadius = 6
            iv.layer.borderWidth = 1
            iv.layer.borderColor = GunnyTheme.woodBorder.cgColor
            iv.clipsToBounds = true
            NSLayoutConstraint.activate([
                iv.widthAnchor.constraint(equalToConstant: 34),
                iv.heightAnchor.constraint(equalToConstant: 34)
            ])
            dropIconViews.append(iv)
            dropsIconsStack.addArrangedSubview(iv)
        }

        dropsEmptyLabel.translatesAutoresizingMaskIntoConstraints = false
        dropsEmptyLabel.text = "Chọn ải để xem phần thưởng rơi"
        dropsEmptyLabel.font = .systemFont(ofSize: 10, weight: .medium)
        dropsEmptyLabel.textColor = GunnyTheme.textMuted
        dropsEmptyLabel.isHidden = true

        ticketHintLabel.translatesAutoresizingMaskIntoConstraints = false
        ticketHintLabel.text = "🎟 Yêu cầu chủ phòng có Vé Đấu Trường Dũng Sĩ"
        ticketHintLabel.font = .systemFont(ofSize: 10, weight: .bold)
        ticketHintLabel.textColor = GunnyTheme.amber
        ticketHintLabel.numberOfLines = 2
        ticketHintLabel.isHidden = true

        dropsBox.addSubview(dropsTitleLabel)
        dropsBox.addSubview(dropsIconsStack)
        dropsBox.addSubview(dropsEmptyLabel)

        startButton.addTarget(self, action: #selector(tapStartOrCancel), for: .touchUpInside)

        for v in [mapPreviewImage, mapNameButton, timeSeg, difficultyStack, dropsBox, ticketHintLabel, startButton] {
            rightPanel.addSubview(v)
        }

        let previewHeightPref = mapPreviewImage.heightAnchor.constraint(equalTo: rightPanel.heightAnchor, multiplier: 0.30)
        previewHeightPref.priority = .defaultHigh

        NSLayoutConstraint.activate([
            bgImageView.topAnchor.constraint(equalTo: view.topAnchor),
            bgImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bgImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bgImageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            bgOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            bgOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bgOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bgOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            header.topAnchor.constraint(equalTo: safe.topAnchor, constant: 6),
            header.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 10),
            header.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -10),
            header.heightAnchor.constraint(equalToConstant: 44),

            backBtn.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 8),
            backBtn.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            roomTitleLabel.leadingAnchor.constraint(equalTo: backBtn.trailingAnchor, constant: 10),
            roomTitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: headerRightStack.leadingAnchor, constant: -8),
            roomTitleLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            headerRightStack.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -8),
            headerRightStack.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            rightPanel.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            rightPanel.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            rightPanel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8),
            rightPanel.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.30),

            slotsPanel.topAnchor.constraint(equalTo: rightPanel.topAnchor),
            slotsPanel.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            slotsPanel.trailingAnchor.constraint(equalTo: rightPanel.leadingAnchor, constant: -8),
            slotsPanel.bottomAnchor.constraint(equalTo: rightPanel.bottomAnchor),

            rowsStack.topAnchor.constraint(equalTo: slotsPanel.topAnchor, constant: 10),
            rowsStack.leadingAnchor.constraint(equalTo: slotsPanel.leadingAnchor, constant: 10),
            rowsStack.trailingAnchor.constraint(equalTo: slotsPanel.trailingAnchor, constant: -10),
            rowsStack.bottomAnchor.constraint(equalTo: slotsPanel.bottomAnchor, constant: -10),

            mapPreviewImage.topAnchor.constraint(equalTo: rightPanel.topAnchor, constant: 10),
            mapPreviewImage.leadingAnchor.constraint(equalTo: rightPanel.leadingAnchor, constant: 10),
            mapPreviewImage.trailingAnchor.constraint(equalTo: rightPanel.trailingAnchor, constant: -10),
            previewHeightPref,
            mapPreviewImage.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),

            mapNameButton.topAnchor.constraint(equalTo: mapPreviewImage.bottomAnchor, constant: 8),
            mapNameButton.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            mapNameButton.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),

            timeSeg.topAnchor.constraint(equalTo: mapNameButton.bottomAnchor, constant: 8),
            timeSeg.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            timeSeg.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),
            timeSeg.heightAnchor.constraint(equalToConstant: 32),

            difficultyStack.topAnchor.constraint(equalTo: mapNameButton.bottomAnchor, constant: 8),
            difficultyStack.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            difficultyStack.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),
            difficultyStack.heightAnchor.constraint(equalToConstant: 32),

            dropsBox.topAnchor.constraint(equalTo: difficultyStack.bottomAnchor, constant: 8),
            dropsBox.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            dropsBox.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),

            dropsTitleLabel.topAnchor.constraint(equalTo: dropsBox.topAnchor, constant: 6),
            dropsTitleLabel.leadingAnchor.constraint(equalTo: dropsBox.leadingAnchor, constant: 8),
            dropsTitleLabel.trailingAnchor.constraint(equalTo: dropsBox.trailingAnchor, constant: -8),

            dropsIconsStack.topAnchor.constraint(equalTo: dropsTitleLabel.bottomAnchor, constant: 5),
            dropsIconsStack.leadingAnchor.constraint(equalTo: dropsBox.leadingAnchor, constant: 8),
            dropsIconsStack.trailingAnchor.constraint(lessThanOrEqualTo: dropsBox.trailingAnchor, constant: -8),
            dropsIconsStack.bottomAnchor.constraint(equalTo: dropsBox.bottomAnchor, constant: -7),

            dropsEmptyLabel.centerYAnchor.constraint(equalTo: dropsIconsStack.centerYAnchor),
            dropsEmptyLabel.leadingAnchor.constraint(equalTo: dropsBox.leadingAnchor, constant: 8),
            dropsEmptyLabel.trailingAnchor.constraint(equalTo: dropsBox.trailingAnchor, constant: -8),

            ticketHintLabel.topAnchor.constraint(equalTo: dropsBox.bottomAnchor, constant: 4),
            ticketHintLabel.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            ticketHintLabel.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),
            ticketHintLabel.bottomAnchor.constraint(lessThanOrEqualTo: startButton.topAnchor, constant: -6),

            startButton.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            startButton.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),
            startButton.bottomAnchor.constraint(equalTo: rightPanel.bottomAnchor, constant: -10),
            startButton.heightAnchor.constraint(equalToConstant: 46)
        ])
    }

    private func refreshRoomUI() {
        let gs = GameSession.shared
        guard let room = gs.currentRoom else { return }

        let isDungeon = (room.type == 4)
        if isDungeon {
            roomTitleLabel.text = "Phòng #\(room.id) • 🌋 Ải Viễn Chinh"
        } else {
            let modeStr = room.type == 1 ? "Khiêu Chiến PvP" : "Thi Đấu / Gặp Bot"
            roomTitleLabel.text = "Phòng #\(room.id) • \(modeStr)"
        }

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

            // Difficulty buttons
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

            // Drops preview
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
                        self.mapPreviewImage.image = img
                    }
                } else {
                    mapPreviewImage.image = nil
                }
            }

            let segIdx = room.timeType <= 1 ? 0 : (room.timeType == 2 ? 1 : 2)
            if timeSeg.selectedSegmentIndex != segIdx {
                timeSeg.selectedSegmentIndex = segIdx
            }
        }

        for idx in 0..<8 {
            if let occupant = gs.roomPlayers.values.first(where: { $0.place == idx }) {
                slotAvatars[idx].isHidden = false
                slotAvatars[idx].configure(with: occupant.player)
                let badge = occupant.isHost ? "👑 " : (occupant.isReady ? "✅ " : "⏳ ")
                slotLabels[idx].textColor = .white
                slotLabels[idx].text = "\(badge)\(occupant.player.nickName)\nLv.\(occupant.player.grade)"
                slotCards[idx].layer.borderColor = (occupant.team == 1 ? GunnyTheme.sky : GunnyTheme.crimson).cgColor
            } else {
                slotAvatars[idx].isHidden = true
                let isOpen = idx < gs.roomPlacesOpen.count ? gs.roomPlacesOpen[idx] : true
                slotLabels[idx].textColor = isOpen ? GunnyTheme.textMuted : UIColor.gray
                slotLabels[idx].text = isOpen ? "Ô trống #\(idx + 1)\n(Chạm để Đóng)" : "🔒 Đã đóng\n(Chạm để Mở)"
                slotCards[idx].layer.borderColor = GunnyTheme.woodBorder.withAlphaComponent(0.6).cgColor
            }
        }

        if gs.isMatchSearching {
            startButton.setTitle("⏳ ĐANG GHÉP TRẬN (Huỷ)", for: .normal)
            startButton.backgroundColor = GunnyTheme.crimson
        } else {
            startButton.setTitle("⚔️ BẮT ĐẦU TRẬN", for: .normal)
            startButton.backgroundColor = GunnyTheme.amber
        }
    }

    @objc private func tapSlotCard(_ gr: UITapGestureRecognizer) {
        guard let idx = gr.view?.tag, idx > 0 else { return }
        let gs = GameSession.shared
        guard gs.roomPlayers.values.first(where: { $0.place == idx }) == nil else { return }
        GunnySoundManager.shared.playButtonClick()
        let currentlyOpen = idx < gs.roomPlacesOpen.count ? gs.roomPlacesOpen[idx] : true
        gs.toggleRoomPlace(place: idx, open: !currentlyOpen)
    }

    @objc private func tapSelectMapOrDungeon() {
        let gs = GameSession.shared
        guard let room = gs.currentRoom else { return }
        GunnySoundManager.shared.playButtonClick()

        if room.type == 4 {
            openDungeonPicker()
            return
        }

        let sheet = UIAlertController(title: "🗺 Chọn Bản Đồ Chiến Đấu", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "🎲 Ngẫu nhiên (0)", style: .default) { _ in
            gs.updateRoomSetup(mapId: 0, roomType: room.type, timeType: room.timeType)
        })
        for m in AssetManager.shared.orderedPvPMaps.prefix(18) {
            sheet.addAction(UIAlertAction(title: "\(m.name) (#\(m.id))", style: .default) { _ in
                gs.updateRoomSetup(mapId: m.id, roomType: room.type, timeType: room.timeType)
            })
        }
        sheet.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = mapNameButton
            pop.sourceRect = mapNameButton.bounds
        }
        present(sheet, animated: true)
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
        gs.startOrReadyRoom()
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
