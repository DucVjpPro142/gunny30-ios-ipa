import UIKit

final class RoomViewController: UIViewController {
    private let roomTitleLabel = UILabel()
    private let mapPreviewImage = UIImageView()
    private let mapNameButton = GunnyTheme.makeActionButton(title: "🗺 Bản đồ: Ngẫu nhiên", bg: GunnyTheme.cardBg, fontSize: 13)
    private let timeSeg = UISegmentedControl(items: ["7s", "10s", "15s"])
    private let startButton = GunnyTheme.makeActionButton(title: "⚔️ BẮT ĐẦU TRẬN", bg: GunnyTheme.amber, fontSize: 17)

    private var slotCards: [UIView] = []
    private var slotAvatars: [ChibiAvatarView] = []
    private var slotLabels: [UILabel] = []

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

        let header = GunnyTheme.makePanel(corner: 14, borderGold: true)
        view.addSubview(header)

        let backBtn = GunnyTheme.makeActionButton(title: "◀ Rời Phòng", bg: GunnyTheme.crimson, fontSize: 13)
        backBtn.addTarget(self, action: #selector(tapLeaveRoom), for: .touchUpInside)

        roomTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        roomTitleLabel.font = .systemFont(ofSize: 16, weight: .black)
        roomTitleLabel.textColor = GunnyTheme.gold

        let bagBtn = GunnyTheme.makeActionButton(title: "🎒 Đổi Đồ", bg: GunnyTheme.sky, fontSize: 13)
        bagBtn.addTarget(self, action: #selector(tapOpenBag), for: .touchUpInside)

        let botBtn = GunnyTheme.makeActionButton(title: "🤖 Chỉnh Bot", bg: UIColor(red: 0.45, green: 0.22, blue: 0.56, alpha: 1.0), fontSize: 13)
        botBtn.isHidden = !(GameSession.shared.endpoint?.isHostAuthorized ?? false)
        botBtn.addTarget(self, action: #selector(tapOpenBotTool), for: .touchUpInside)

        for v in [backBtn, roomTitleLabel, bagBtn, botBtn] {
            header.addSubview(v)
        }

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
                card.backgroundColor = UIColor(white: 0.06, alpha: 0.85)
                card.layer.cornerRadius = 12
                card.layer.borderWidth = 1.2
                card.layer.borderColor = UIColor(white: 1.0, alpha: 0.15).cgColor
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
        mapPreviewImage.backgroundColor = UIColor(white: 0.05, alpha: 0.9)
        mapPreviewImage.layer.cornerRadius = 10
        mapPreviewImage.clipsToBounds = true

        mapNameButton.addTarget(self, action: #selector(tapSelectMap), for: .touchUpInside)

        timeSeg.translatesAutoresizingMaskIntoConstraints = false
        timeSeg.selectedSegmentIndex = 1
        timeSeg.selectedSegmentTintColor = GunnyTheme.amber
        timeSeg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 13, weight: .bold)], for: .normal)
        timeSeg.addTarget(self, action: #selector(onTimeChanged), for: .valueChanged)

        startButton.addTarget(self, action: #selector(tapStartOrCancel), for: .touchUpInside)

        for v in [mapPreviewImage, mapNameButton, timeSeg, startButton] {
            rightPanel.addSubview(v)
        }

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: safe.topAnchor, constant: 6),
            header.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 10),
            header.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -10),
            header.heightAnchor.constraint(equalToConstant: 44),

            backBtn.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 8),
            backBtn.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            roomTitleLabel.leadingAnchor.constraint(equalTo: backBtn.trailingAnchor, constant: 12),
            roomTitleLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            botBtn.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -8),
            botBtn.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            bagBtn.trailingAnchor.constraint(equalTo: botBtn.leadingAnchor, constant: -8),
            bagBtn.centerYAnchor.constraint(equalTo: header.centerYAnchor),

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

            mapPreviewImage.topAnchor.constraint(equalTo: rightPanel.topAnchor, constant: 12),
            mapPreviewImage.leadingAnchor.constraint(equalTo: rightPanel.leadingAnchor, constant: 12),
            mapPreviewImage.trailingAnchor.constraint(equalTo: rightPanel.trailingAnchor, constant: -12),
            mapPreviewImage.heightAnchor.constraint(equalTo: rightPanel.heightAnchor, multiplier: 0.38),

            mapNameButton.topAnchor.constraint(equalTo: mapPreviewImage.bottomAnchor, constant: 10),
            mapNameButton.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            mapNameButton.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),

            timeSeg.topAnchor.constraint(equalTo: mapNameButton.bottomAnchor, constant: 10),
            timeSeg.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            timeSeg.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),
            timeSeg.heightAnchor.constraint(equalToConstant: 34),

            startButton.leadingAnchor.constraint(equalTo: mapPreviewImage.leadingAnchor),
            startButton.trailingAnchor.constraint(equalTo: mapPreviewImage.trailingAnchor),
            startButton.bottomAnchor.constraint(equalTo: rightPanel.bottomAnchor, constant: -14),
            startButton.heightAnchor.constraint(equalToConstant: 52)
        ])
    }

    private func refreshRoomUI() {
        let gs = GameSession.shared
        guard let room = gs.currentRoom else { return }
        let modeStr = room.type == 1 ? "Khiêu Chiến PvP" : "Thi Đấu / Gặp Bot"
        roomTitleLabel.text = "Phòng #\(room.id) • \(modeStr)"

        let mName = room.mapId > 0 ? (AssetManager.shared.maps[room.mapId]?.name ?? "Map #\(room.mapId)") : "Ngẫu nhiên"
        mapNameButton.setTitle("🗺 Bản đồ: \(mName) ▾", for: .normal)

        if room.mapId > 0 {
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/map/\(room.mapId)/back.jpg") { [weak self] img in
                self?.mapPreviewImage.image = img
            }
        } else {
            mapPreviewImage.image = nil
        }

        let segIdx = room.timeType <= 1 ? 0 : (room.timeType == 2 ? 1 : 2)
        if timeSeg.selectedSegmentIndex != segIdx {
            timeSeg.selectedSegmentIndex = segIdx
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
                slotLabels[idx].textColor = isOpen ? GunnyTheme.textMuted : UIColor.darkGray
                slotLabels[idx].text = isOpen ? "Ô trống #\(idx + 1)\n(Chạm để Đóng)" : "🔒 Đã đóng\n(Chạm để Mở)"
                slotCards[idx].layer.borderColor = UIColor(white: 1.0, alpha: 0.12).cgColor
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

    @objc private func tapSelectMap() {
        let gs = GameSession.shared
        guard let room = gs.currentRoom else { return }
        GunnySoundManager.shared.playButtonClick()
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
        } else {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            gs.startOrReadyRoom()
        }
    }

    @objc private func tapLeaveRoom() {
        GunnySoundManager.shared.playBackClick()
        GameSession.shared.leaveRoom()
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
