import UIKit

final class HallViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let bgImageView = UIImageView()
    private let avatarView = ChibiAvatarView()
    private let nameLabel = UILabel()
    private let powerLabel = UILabel()
    private let statsLabel = UILabel()
    private let winRateLabel = UILabel()
    private let currencyLabel = UILabel()

    private let roomTable = UITableView(frame: .zero, style: .plain)
    private let chatTextView = UITextView()
    private let chatInput = UITextField()
    private let audioToggleBtn = GunnyTheme.makeActionButton(title: "🔊 Nhạc: BẬT", bg: GunnyTheme.cardBg, fontSize: 11)
    private let questBtn = GunnyTheme.makeActionButton(title: "📜 Nhiệm Vụ", bg: GunnyTheme.woodWarm, fontSize: 12)

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = GunnyTheme.bgDeep
        buildLayout()
        bindSession()
        refreshPlayerHUD()
        refreshQuestBadge()
        refreshChatLog()
        updateAudioToggleTitle()
        GameSession.shared.requestHallRoomList()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshPlayerHUD()
        refreshQuestBadge()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        GunnySoundManager.shared.playHallMusic()
        updateAudioToggleTitle()
    }

    private func buildLayout() {
        let safe = view.safeAreaLayoutGuide

        // Background
        bgImageView.translatesAutoresizingMaskIntoConstraints = false
        bgImageView.contentMode = .scaleAspectFill
        bgImageView.clipsToBounds = true
        bgImageView.image = AssetManager.shared.bundledUIImage(named: "consortia")
            ?? AssetManager.shared.bundledUIImage(named: "active")
        view.addSubview(bgImageView)

        let bgOverlay = UIView()
        bgOverlay.translatesAutoresizingMaskIntoConstraints = false
        bgOverlay.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.76)
        view.addSubview(bgOverlay)

        // Top Bar
        let topBar = GunnyTheme.makePanel(corner: 14, borderGold: true)
        view.addSubview(topBar)

        let logoLbl = UILabel()
        logoLbl.translatesAutoresizingMaskIntoConstraints = false
        logoLbl.text = "🏰 QUẢNG TRƯỜNG GUNNY 3.0"
        logoLbl.font = .systemFont(ofSize: 15, weight: .black)
        logoLbl.textColor = GunnyTheme.gold
        logoLbl.adjustsFontSizeToFitWidth = true
        logoLbl.minimumScaleFactor = 0.72

        audioToggleBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        audioToggleBtn.addTarget(self, action: #selector(tapToggleAudio), for: .touchUpInside)
        audioToggleBtn.setContentHuggingPriority(.required, for: .horizontal)
        audioToggleBtn.setContentCompressionResistancePriority(.required, for: .horizontal)

        currencyLabel.translatesAutoresizingMaskIntoConstraints = false
        currencyLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        currencyLabel.textColor = .white
        currencyLabel.textAlignment = .right
        currencyLabel.adjustsFontSizeToFitWidth = true
        currencyLabel.minimumScaleFactor = 0.70

        topBar.addSubview(logoLbl)
        topBar.addSubview(audioToggleBtn)
        topBar.addSubview(currencyLabel)

        // Left Character Panel (23%)
        let leftCard = GunnyTheme.makePanel(corner: 16, borderGold: false)
        view.addSubview(leftCard)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 15, weight: .heavy)
        nameLabel.textColor = .white
        nameLabel.textAlignment = .center
        nameLabel.adjustsFontSizeToFitWidth = true
        nameLabel.minimumScaleFactor = 0.75

        powerLabel.translatesAutoresizingMaskIntoConstraints = false
        powerLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .black)
        powerLabel.textColor = GunnyTheme.gold
        powerLabel.textAlignment = .center

        statsLabel.translatesAutoresizingMaskIntoConstraints = false
        statsLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        statsLabel.textColor = GunnyTheme.textMuted
        statsLabel.numberOfLines = 2
        statsLabel.textAlignment = .center

        winRateLabel.translatesAutoresizingMaskIntoConstraints = false
        winRateLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        winRateLabel.textColor = GunnyTheme.emerald
        winRateLabel.textAlignment = .center

        for v in [avatarView, nameLabel, powerLabel, statsLabel, winRateLabel] {
            leftCard.addSubview(v)
        }

        // Center Plaza + Room List Panel
        let centerCard = GunnyTheme.makePanel(corner: 16, borderGold: false)
        view.addSubview(centerCard)

        let arenaCard = GunnyTheme.makeBuildingCard(
            title: "⚔️ Đấu Trường",
            subtitle: "Thi đấu & Đấu Bot",
            badge: "PvP",
            imageName: "roomlist",
            accent: GunnyTheme.amber
        )
        arenaCard.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapCreateMatchRoom)))

        let dungeonCard = GunnyTheme.makeBuildingCard(
            title: "🌋 Ải Viễn Chinh",
            subtitle: "Phó bản & Săn Boss",
            badge: "PVE",
            imageName: "dungeon",
            accent: GunnyTheme.gold
        )
        dungeonCard.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapCreateDungeonRoom)))

        let shopCard = GunnyTheme.makeBuildingCard(
            title: "🛒 Cửa Hàng",
            subtitle: "Mua & Thử Đồ",
            badge: "SHOP",
            imageName: "auction",
            accent: GunnyTheme.sky
        )
        shopCard.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapOpenShop)))

        let forgeCard = GunnyTheme.makeBuildingCard(
            title: "⚒ Tiệm Rèn",
            subtitle: "Cường hoá & Hợp",
            badge: nil,
            imageName: "consortia",
            accent: GunnyTheme.emerald
        )
        forgeCard.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapOpenForge)))

        let buildingRow = UIStackView(arrangedSubviews: [arenaCard, dungeonCard, shopCard, forgeCard])
        buildingRow.translatesAutoresizingMaskIntoConstraints = false
        buildingRow.axis = .horizontal
        buildingRow.spacing = 6
        buildingRow.distribution = .fillEqually

        let createPvPBtn = GunnyTheme.makeActionButton(title: "🥊 Khiêu Chiến PvP", bg: GunnyTheme.crimson, fontSize: 12)
        createPvPBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        createPvPBtn.addTarget(self, action: #selector(tapCreateChallengeRoom), for: .touchUpInside)

        let refreshBtn = GunnyTheme.makeActionButton(title: "🔄 Làm mới DS Phòng", bg: GunnyTheme.sky, fontSize: 12)
        refreshBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        refreshBtn.addTarget(self, action: #selector(tapRefreshRooms), for: .touchUpInside)

        let roomActionRow = UIStackView(arrangedSubviews: [createPvPBtn, refreshBtn])
        roomActionRow.translatesAutoresizingMaskIntoConstraints = false
        roomActionRow.axis = .horizontal
        roomActionRow.spacing = 6
        roomActionRow.distribution = .fillEqually

        roomTable.translatesAutoresizingMaskIntoConstraints = false
        roomTable.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.55)
        roomTable.layer.cornerRadius = 10
        roomTable.separatorColor = GunnyTheme.woodBorder.withAlphaComponent(0.35)
        roomTable.dataSource = self
        roomTable.delegate = self
        roomTable.rowHeight = 50

        centerCard.addSubview(buildingRow)
        centerCard.addSubview(roomActionRow)
        centerCard.addSubview(roomTable)

        // Right Chat Panel (26%)
        let rightCard = GunnyTheme.makePanel(corner: 16, borderGold: false)
        view.addSubview(rightCard)

        chatTextView.translatesAutoresizingMaskIntoConstraints = false
        chatTextView.backgroundColor = UIColor(red: 0.07, green: 0.04, blue: 0.02, alpha: 0.78)
        chatTextView.textColor = .white
        chatTextView.font = .systemFont(ofSize: 12, weight: .regular)
        chatTextView.isEditable = false
        chatTextView.layer.cornerRadius = 10
        chatTextView.layer.borderWidth = 1
        chatTextView.layer.borderColor = GunnyTheme.woodBorder.withAlphaComponent(0.45).cgColor

        chatInput.translatesAutoresizingMaskIntoConstraints = false
        chatInput.backgroundColor = UIColor(red: 0.08, green: 0.04, blue: 0.02, alpha: 0.90)
        chatInput.textColor = .white
        chatInput.font = .systemFont(ofSize: 12)
        chatInput.layer.cornerRadius = 8
        chatInput.layer.borderWidth = 1
        chatInput.layer.borderColor = GunnyTheme.woodBorder.withAlphaComponent(0.55).cgColor
        chatInput.attributedPlaceholder = NSAttributedString(
            string: "Chat sảnh...",
            attributes: [.foregroundColor: GunnyTheme.textMuted.withAlphaComponent(0.6)]
        )
        chatInput.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 8))
        chatInput.leftViewMode = .always

        let sendBtn = GunnyTheme.makeActionButton(title: "Gửi", bg: GunnyTheme.emerald, fontSize: 12)
        sendBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        sendBtn.addTarget(self, action: #selector(tapSendChat), for: .touchUpInside)

        let chatRow = UIStackView(arrangedSubviews: [chatInput, sendBtn])
        chatRow.translatesAutoresizingMaskIntoConstraints = false
        chatRow.axis = .horizontal
        chatRow.spacing = 6
        sendBtn.setContentHuggingPriority(.required, for: .horizontal)

        rightCard.addSubview(chatTextView)
        rightCard.addSubview(chatRow)

        // Bottom Feature Dock
        let shopDockBtn = GunnyTheme.makeActionButton(title: "🛒 Cửa Hàng", bg: GunnyTheme.amber, fontSize: 12)
        shopDockBtn.addTarget(self, action: #selector(tapOpenShop), for: .touchUpInside)

        let forgeDockBtn = GunnyTheme.makeActionButton(title: "⚒ Tiệm Rèn", bg: UIColor(red: 0.56, green: 0.28, blue: 0.12, alpha: 1.0), fontSize: 12)
        forgeDockBtn.addTarget(self, action: #selector(tapOpenForge), for: .touchUpInside)

        let bagBtn = GunnyTheme.makeActionButton(title: "🎒 Túi Đồ", bg: UIColor(red: 0.22, green: 0.36, blue: 0.58, alpha: 1.0), fontSize: 12)
        bagBtn.addTarget(self, action: #selector(tapOpenBag), for: .touchUpInside)

        questBtn.addTarget(self, action: #selector(tapOpenQuests), for: .touchUpInside)

        let mailBtn = GunnyTheme.makeActionButton(title: "✉️ Hòm Thư", bg: UIColor(red: 0.16, green: 0.46, blue: 0.36, alpha: 1.0), fontSize: 12)
        mailBtn.addTarget(self, action: #selector(tapOpenMail), for: .touchUpInside)

        let botBtn = GunnyTheme.makeActionButton(title: "🤖 Tool & Bot", bg: UIColor(red: 0.45, green: 0.22, blue: 0.56, alpha: 1.0), fontSize: 12)
        botBtn.isHidden = !(GameSession.shared.endpoint?.isHostAuthorized ?? false)
        botBtn.addTarget(self, action: #selector(tapOpenHostTool), for: .touchUpInside)

        let outBtn = GunnyTheme.makeActionButton(title: "🚪 Thoát", bg: UIColor(red: 0.28, green: 0.18, blue: 0.14, alpha: 0.95), fontSize: 12)
        outBtn.addTarget(self, action: #selector(tapLogout), for: .touchUpInside)

        let dockButtons = [shopDockBtn, forgeDockBtn, bagBtn, questBtn, mailBtn, botBtn, outBtn]
        for btn in dockButtons {
            btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.titleLabel?.minimumScaleFactor = 0.70
        }

        let dock = UIStackView(arrangedSubviews: dockButtons)
        dock.translatesAutoresizingMaskIntoConstraints = false
        dock.axis = .horizontal
        dock.spacing = 6
        dock.distribution = .fillEqually
        view.addSubview(dock)

        NSLayoutConstraint.activate([
            bgImageView.topAnchor.constraint(equalTo: view.topAnchor),
            bgImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bgImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bgImageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            bgOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            bgOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bgOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bgOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            topBar.topAnchor.constraint(equalTo: safe.topAnchor, constant: 6),
            topBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 10),
            topBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -10),
            topBar.heightAnchor.constraint(equalToConstant: 40),

            logoLbl.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 12),
            logoLbl.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            audioToggleBtn.leadingAnchor.constraint(greaterThanOrEqualTo: logoLbl.trailingAnchor, constant: 8),
            audioToggleBtn.trailingAnchor.constraint(equalTo: currencyLabel.leadingAnchor, constant: -10),
            audioToggleBtn.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            currencyLabel.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -12),
            currencyLabel.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),

            dock.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -6),
            dock.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            dock.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            dock.heightAnchor.constraint(equalToConstant: 40),

            leftCard.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 8),
            leftCard.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            leftCard.bottomAnchor.constraint(equalTo: dock.topAnchor, constant: -8),
            leftCard.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.23),

            nameLabel.topAnchor.constraint(equalTo: leftCard.topAnchor, constant: 8),
            nameLabel.leadingAnchor.constraint(equalTo: leftCard.leadingAnchor, constant: 6),
            nameLabel.trailingAnchor.constraint(equalTo: leftCard.trailingAnchor, constant: -6),

            powerLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            powerLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            powerLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            avatarView.topAnchor.constraint(equalTo: powerLabel.bottomAnchor, constant: 2),
            avatarView.centerXAnchor.constraint(equalTo: leftCard.centerXAnchor),
            avatarView.widthAnchor.constraint(equalTo: leftCard.widthAnchor, multiplier: 0.88),
            avatarView.bottomAnchor.constraint(equalTo: statsLabel.topAnchor, constant: -2),

            statsLabel.bottomAnchor.constraint(equalTo: winRateLabel.topAnchor, constant: -2),
            statsLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            statsLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            winRateLabel.bottomAnchor.constraint(equalTo: leftCard.bottomAnchor, constant: -6),
            winRateLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            winRateLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            rightCard.topAnchor.constraint(equalTo: leftCard.topAnchor),
            rightCard.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            rightCard.bottomAnchor.constraint(equalTo: leftCard.bottomAnchor),
            rightCard.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.26),

            centerCard.topAnchor.constraint(equalTo: leftCard.topAnchor),
            centerCard.leadingAnchor.constraint(equalTo: leftCard.trailingAnchor, constant: 8),
            centerCard.trailingAnchor.constraint(equalTo: rightCard.leadingAnchor, constant: -8),
            centerCard.bottomAnchor.constraint(equalTo: leftCard.bottomAnchor),

            buildingRow.topAnchor.constraint(equalTo: centerCard.topAnchor, constant: 8),
            buildingRow.leadingAnchor.constraint(equalTo: centerCard.leadingAnchor, constant: 8),
            buildingRow.trailingAnchor.constraint(equalTo: centerCard.trailingAnchor, constant: -8),
            buildingRow.heightAnchor.constraint(equalToConstant: 84),

            roomActionRow.topAnchor.constraint(equalTo: buildingRow.bottomAnchor, constant: 6),
            roomActionRow.leadingAnchor.constraint(equalTo: buildingRow.leadingAnchor),
            roomActionRow.trailingAnchor.constraint(equalTo: buildingRow.trailingAnchor),
            roomActionRow.heightAnchor.constraint(equalToConstant: 32),

            roomTable.topAnchor.constraint(equalTo: roomActionRow.bottomAnchor, constant: 6),
            roomTable.leadingAnchor.constraint(equalTo: buildingRow.leadingAnchor),
            roomTable.trailingAnchor.constraint(equalTo: buildingRow.trailingAnchor),
            roomTable.bottomAnchor.constraint(equalTo: centerCard.bottomAnchor, constant: -8),

            chatTextView.topAnchor.constraint(equalTo: rightCard.topAnchor, constant: 8),
            chatTextView.leadingAnchor.constraint(equalTo: rightCard.leadingAnchor, constant: 8),
            chatTextView.trailingAnchor.constraint(equalTo: rightCard.trailingAnchor, constant: -8),
            chatTextView.bottomAnchor.constraint(equalTo: chatRow.topAnchor, constant: -6),

            chatRow.leadingAnchor.constraint(equalTo: chatTextView.leadingAnchor),
            chatRow.trailingAnchor.constraint(equalTo: chatTextView.trailingAnchor),
            chatRow.bottomAnchor.constraint(equalTo: rightCard.bottomAnchor, constant: -8),
            chatInput.heightAnchor.constraint(equalToConstant: 34)
        ])
    }

    private func bindSession() {
        let gs = GameSession.shared
        gs.onPlayerUpdated = { [weak self] in
            self?.refreshPlayerHUD()
        }
        gs.onRoomListUpdated = { [weak self] in
            self?.roomTable.reloadData()
        }
        gs.onChatUpdated = { [weak self] in
            self?.refreshChatLog()
        }

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(handlePlayerNotification), name: .gunnyPlayerUpdated, object: nil)
        nc.addObserver(self, selector: #selector(handleQuestNotification), name: .gunnyQuestsUpdated, object: nil)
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

    private func refreshPlayerHUD() {
        let p = GameSession.shared.selfPlayer
        nameLabel.text = "\(p.nickName) • Lv.\(p.grade)"
        powerLabel.text = "⚡️ Lực chiến: \(GunnyTheme.formatNumber(p.fightPower))"
        statsLabel.text = "Công \(p.attack) • Thủ \(p.defence)\nNhanh \(p.agility) • May \(p.luck)"
        let winPct = p.totalCount > 0 ? Int((Double(p.winCount) / Double(p.totalCount)) * 100.0) : 0
        winRateLabel.text = "🏆 Thắng: \(p.winCount)/\(p.totalCount) (\(winPct)%)"
        currencyLabel.text = "💎 Xu: \(GunnyTheme.formatNumber(p.money))   🪙 Vàng: \(GunnyTheme.formatNumber(p.gold))   🎁 Lễ kim: \(GunnyTheme.formatNumber(p.giftToken))   🏅 Huân chương: \(GunnyTheme.formatNumber(p.medal))"
        avatarView.configure(with: p)
    }

    private func refreshQuestBadge() {
        let cnt = GameSession.shared.claimableQuestCount
        if cnt > 0 {
            questBtn.setTitle("📜 Nhiệm Vụ (\(cnt))", for: .normal)
            questBtn.backgroundColor = GunnyTheme.crimson
            questBtn.setTitleColor(GunnyTheme.gold, for: .normal)
            questBtn.layer.borderColor = GunnyTheme.gold.cgColor
        } else {
            questBtn.setTitle("📜 Nhiệm Vụ", for: .normal)
            questBtn.backgroundColor = GunnyTheme.woodWarm
            questBtn.setTitleColor(.white, for: .normal)
            questBtn.layer.borderColor = UIColor(red: 1.0, green: 0.88, blue: 0.62, alpha: 0.34).cgColor
        }
    }

    private func refreshChatLog() {
        let lines = GameSession.shared.chatMessages.map { item -> String in
            item.isSystem ? "📢 \(item.message)" : "[\(item.sender)]: \(item.message)"
        }
        chatTextView.text = lines.isEmpty ? "Chào mừng đến Gunny 3.0 Native iOS (60/120 FPS)!" : lines.joined(separator: "\n")
        if chatTextView.text.count > 4 {
            let bottom = NSRange(location: max(0, chatTextView.text.count - 1), length: 1)
            chatTextView.scrollRangeToVisible(bottom)
        }
    }

    // MARK: - TableView

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        max(1, GameSession.shared.hallRooms.count)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "RoomCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "RoomCell")
        cell.backgroundColor = .clear
        cell.textLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        cell.detailTextLabel?.font = .systemFont(ofSize: 11, weight: .semibold)

        let rooms = GameSession.shared.hallRooms
        if rooms.isEmpty {
            cell.textLabel?.textColor = GunnyTheme.textMuted
            cell.textLabel?.text = "Chưa có phòng đang mở — chạm [⚔️ Đấu Trường] hoặc [🌋 Ải Viễn Chinh]!"
            cell.detailTextLabel?.text = nil
            cell.selectionStyle = .none
            return cell
        }

        let r = rooms[indexPath.row]
        let statusTxt = r.isPlaying ? "🔥 Đang bắn" : "🟢 Đang chờ"
        cell.textLabel?.textColor = .white
        cell.textLabel?.text = "#\(r.id) \(r.name) (\(r.totalPlayer)/\(max(2, r.placeCount)))"

        if r.type == 4 {
            let pveName = AssetManager.shared.pveDungeons.first(where: { $0.id == r.mapId })?.name
                ?? (r.mapId > 0 && r.mapId != 10000 ? "Ải #\(r.mapId)" : "Chưa chọn ải")
            let hardNames = ["Dễ", "Thường", "Khó", "Anh Hùng"]
            let hardName = (r.hardLevel >= 0 && r.hardLevel < hardNames.count) ? hardNames[r.hardLevel] : "Dễ"
            cell.detailTextLabel?.textColor = GunnyTheme.gold
            cell.detailTextLabel?.text = "🌋 PVE • \(pveName) (\(hardName)) • \(statusTxt)"
        } else {
            let modeTxt = r.type == 1 ? "Khiêu chiến" : "Thi đấu"
            let mapName = AssetManager.shared.maps[r.mapId]?.name ?? "Ngẫu nhiên"
            cell.detailTextLabel?.textColor = GunnyTheme.sky
            cell.detailTextLabel?.text = "⚔️ \(modeTxt) • Bản đồ: \(mapName) • \(statusTxt)"
        }
        cell.selectionStyle = .default
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let rooms = GameSession.shared.hallRooms
        guard indexPath.row < rooms.count else { return }
        GameSession.shared.joinRoom(roomId: rooms[indexPath.row].id)
    }

    // MARK: - Actions

    private func updateAudioToggleTitle() {
        let muted = GunnySoundManager.shared.isAllMuted
        audioToggleBtn.setTitle(muted ? "🔇 Nhạc: TẮT" : "🔊 Nhạc: BẬT", for: .normal)
    }

    @objc private func tapToggleAudio() {
        _ = GunnySoundManager.shared.toggleMuteAll()
        updateAudioToggleTitle()
        if !GunnySoundManager.shared.isAllMuted {
            GunnySoundManager.shared.playButtonClick()
        }
    }

    @objc private func tapCreateMatchRoom() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.createRoom(name: "Phòng Native iOS", roomType: 0, timeType: 2)
    }

    @objc private func tapCreateDungeonRoom() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.createDungeonRoom(name: "Ải Viễn Chinh")
    }

    @objc private func tapCreateChallengeRoom() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.createRoom(name: "Khiêu Chiến Native", roomType: 1, timeType: 2)
    }

    @objc private func tapRefreshRooms() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.requestHallRoomList()
    }

    @objc private func tapSendChat() {
        GunnySoundManager.shared.playButtonClick()
        guard let txt = chatInput.text, !txt.isEmpty else { return }
        GameSession.shared.sendHallOrRoomChat(txt)
        chatInput.text = ""
        chatInput.resignFirstResponder()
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

    @objc private func tapOpenHostTool() {
        GunnySoundManager.shared.playButtonClick()
        present(HostBotPanelViewController(), animated: true)
    }

    @objc private func tapLogout() {
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.logout()
    }
}
