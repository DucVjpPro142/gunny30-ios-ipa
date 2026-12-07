import UIKit

final class HallViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let avatarView = ChibiAvatarView()
    private let nameLabel = UILabel()
    private let powerLabel = UILabel()
    private let statsLabel = UILabel()
    private let currencyLabel = UILabel()

    private let roomTable = UITableView(frame: .zero, style: .plain)
    private let chatTextView = UITextView()
    private let chatInput = UITextField()
    private let audioToggleBtn = GunnyTheme.makeActionButton(title: "🔊 Nhạc: BẬT", bg: GunnyTheme.cardBg, fontSize: 11)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = GunnyTheme.bgDeep
        buildLayout()
        bindSession()
        refreshPlayerHUD()
        refreshChatLog()
        updateAudioToggleTitle()
        GameSession.shared.requestHallRoomList()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        GunnySoundManager.shared.playHallMusic()
        updateAudioToggleTitle()
    }

    private func buildLayout() {
        let safe = view.safeAreaLayoutGuide

        // Top Bar
        let topBar = GunnyTheme.makePanel(corner: 14, borderGold: true)
        view.addSubview(topBar)

        let logoLbl = UILabel()
        logoLbl.translatesAutoresizingMaskIntoConstraints = false
        logoLbl.text = "🏰 QUẢNG TRƯỜNG GUNNY NATIVE"
        logoLbl.font = .systemFont(ofSize: 16, weight: .black)
        logoLbl.textColor = GunnyTheme.gold
        logoLbl.adjustsFontSizeToFitWidth = true
        logoLbl.minimumScaleFactor = 0.75

        audioToggleBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        audioToggleBtn.addTarget(self, action: #selector(tapToggleAudio), for: .touchUpInside)
        audioToggleBtn.setContentHuggingPriority(.required, for: .horizontal)
        audioToggleBtn.setContentCompressionResistancePriority(.required, for: .horizontal)

        currencyLabel.translatesAutoresizingMaskIntoConstraints = false
        currencyLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        currencyLabel.textColor = .white
        currencyLabel.textAlignment = .right
        currencyLabel.adjustsFontSizeToFitWidth = true
        currencyLabel.minimumScaleFactor = 0.75

        topBar.addSubview(logoLbl)
        topBar.addSubview(audioToggleBtn)
        topBar.addSubview(currencyLabel)

        // Left Character Panel
        let leftCard = GunnyTheme.makePanel(corner: 16, borderGold: false)
        view.addSubview(leftCard)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 15, weight: .heavy)
        nameLabel.textColor = .white
        nameLabel.textAlignment = .center

        powerLabel.translatesAutoresizingMaskIntoConstraints = false
        powerLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .black)
        powerLabel.textColor = GunnyTheme.gold
        powerLabel.textAlignment = .center

        statsLabel.translatesAutoresizingMaskIntoConstraints = false
        statsLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        statsLabel.textColor = GunnyTheme.textMuted
        statsLabel.numberOfLines = 2
        statsLabel.textAlignment = .center

        for v in [avatarView, nameLabel, powerLabel, statsLabel] {
            leftCard.addSubview(v)
        }

        // Center Room List Panel
        let centerCard = GunnyTheme.makePanel(corner: 16, borderGold: false)
        view.addSubview(centerCard)

        let createMatchBtn = GunnyTheme.makeActionButton(title: "⚔️ Tạo Phòng (Đấu/Bot)", bg: GunnyTheme.amber, fontSize: 13)
        createMatchBtn.addTarget(self, action: #selector(tapCreateMatchRoom), for: .touchUpInside)

        let createPvPBtn = GunnyTheme.makeActionButton(title: "🥊 Phòng Khiêu Chiến", bg: GunnyTheme.crimson, fontSize: 13)
        createPvPBtn.addTarget(self, action: #selector(tapCreateChallengeRoom), for: .touchUpInside)

        let refreshBtn = GunnyTheme.makeActionButton(title: "🔄 Làm mới", bg: GunnyTheme.sky, fontSize: 12)
        refreshBtn.addTarget(self, action: #selector(tapRefreshRooms), for: .touchUpInside)

        let roomActionRow = UIStackView(arrangedSubviews: [createMatchBtn, createPvPBtn, refreshBtn])
        roomActionRow.translatesAutoresizingMaskIntoConstraints = false
        roomActionRow.axis = .horizontal
        roomActionRow.spacing = 6
        roomActionRow.distribution = .fillProportionally

        roomTable.translatesAutoresizingMaskIntoConstraints = false
        roomTable.backgroundColor = .clear
        roomTable.separatorColor = UIColor(white: 1.0, alpha: 0.08)
        roomTable.dataSource = self
        roomTable.delegate = self
        roomTable.rowHeight = 52

        centerCard.addSubview(roomActionRow)
        centerCard.addSubview(roomTable)

        // Right Chat + Dock Panel
        let rightCard = GunnyTheme.makePanel(corner: 16, borderGold: false)
        view.addSubview(rightCard)

        chatTextView.translatesAutoresizingMaskIntoConstraints = false
        chatTextView.backgroundColor = UIColor(white: 0.04, alpha: 0.7)
        chatTextView.textColor = .white
        chatTextView.font = .systemFont(ofSize: 12, weight: .regular)
        chatTextView.isEditable = false
        chatTextView.layer.cornerRadius = 10

        chatInput.translatesAutoresizingMaskIntoConstraints = false
        chatInput.backgroundColor = UIColor(white: 0.06, alpha: 0.9)
        chatInput.textColor = .white
        chatInput.font = .systemFont(ofSize: 12)
        chatInput.layer.cornerRadius = 8
        chatInput.attributedPlaceholder = NSAttributedString(string: "Chat sảnh...", attributes: [.foregroundColor: UIColor.gray])
        chatInput.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 8))
        chatInput.leftViewMode = .always

        let sendBtn = GunnyTheme.makeActionButton(title: "Gửi", bg: GunnyTheme.emerald, fontSize: 12)
        sendBtn.addTarget(self, action: #selector(tapSendChat), for: .touchUpInside)

        let chatRow = UIStackView(arrangedSubviews: [chatInput, sendBtn])
        chatRow.translatesAutoresizingMaskIntoConstraints = false
        chatRow.axis = .horizontal
        chatRow.spacing = 6
        sendBtn.setContentHuggingPriority(.required, for: .horizontal)

        rightCard.addSubview(chatTextView)
        rightCard.addSubview(chatRow)

        // Bottom Feature Dock
        let bagBtn = GunnyTheme.makeActionButton(title: "🎒 Túi Đồ", bg: UIColor(red: 0.22, green: 0.34, blue: 0.58, alpha: 1.0), fontSize: 13)
        bagBtn.addTarget(self, action: #selector(tapOpenBag), for: .touchUpInside)

        let forgeBtn = GunnyTheme.makeActionButton(title: "⚒ Tiệm Rèn", bg: UIColor(red: 0.52, green: 0.28, blue: 0.14, alpha: 1.0), fontSize: 13)
        forgeBtn.addTarget(self, action: #selector(tapOpenForge), for: .touchUpInside)

        let mailBtn = GunnyTheme.makeActionButton(title: "✉️ Hòm Thư", bg: UIColor(red: 0.18, green: 0.44, blue: 0.38, alpha: 1.0), fontSize: 13)
        mailBtn.addTarget(self, action: #selector(tapOpenMail), for: .touchUpInside)

        let botBtn = GunnyTheme.makeActionButton(title: "🤖 Tool & Bot", bg: UIColor(red: 0.45, green: 0.22, blue: 0.56, alpha: 1.0), fontSize: 13)
        botBtn.isHidden = !(GameSession.shared.endpoint?.isHostAuthorized ?? false)
        botBtn.addTarget(self, action: #selector(tapOpenHostTool), for: .touchUpInside)

        let outBtn = GunnyTheme.makeActionButton(title: "🚪 Thoát", bg: UIColor(white: 0.22, alpha: 0.9), fontSize: 13)
        outBtn.addTarget(self, action: #selector(tapLogout), for: .touchUpInside)

        let dock = UIStackView(arrangedSubviews: [bagBtn, forgeBtn, mailBtn, botBtn, outBtn])
        dock.translatesAutoresizingMaskIntoConstraints = false
        dock.axis = .horizontal
        dock.spacing = 8
        dock.distribution = .fillEqually
        view.addSubview(dock)

        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: safe.topAnchor, constant: 6),
            topBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 10),
            topBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -10),
            topBar.heightAnchor.constraint(equalToConstant: 40),

            logoLbl.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 14),
            logoLbl.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            audioToggleBtn.leadingAnchor.constraint(greaterThanOrEqualTo: logoLbl.trailingAnchor, constant: 10),
            audioToggleBtn.trailingAnchor.constraint(equalTo: currencyLabel.leadingAnchor, constant: -10),
            audioToggleBtn.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            currencyLabel.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -14),
            currencyLabel.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),

            dock.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -6),
            dock.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            dock.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            dock.heightAnchor.constraint(equalToConstant: 40),

            leftCard.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 8),
            leftCard.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            leftCard.bottomAnchor.constraint(equalTo: dock.topAnchor, constant: -8),
            leftCard.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.24),

            nameLabel.topAnchor.constraint(equalTo: leftCard.topAnchor, constant: 10),
            nameLabel.leadingAnchor.constraint(equalTo: leftCard.leadingAnchor, constant: 6),
            nameLabel.trailingAnchor.constraint(equalTo: leftCard.trailingAnchor, constant: -6),

            powerLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            powerLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            powerLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            avatarView.topAnchor.constraint(equalTo: powerLabel.bottomAnchor, constant: 4),
            avatarView.centerXAnchor.constraint(equalTo: leftCard.centerXAnchor),
            avatarView.widthAnchor.constraint(equalTo: leftCard.widthAnchor, multiplier: 0.88),
            avatarView.bottomAnchor.constraint(equalTo: statsLabel.topAnchor, constant: -4),

            statsLabel.bottomAnchor.constraint(equalTo: leftCard.bottomAnchor, constant: -8),
            statsLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            statsLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            rightCard.topAnchor.constraint(equalTo: leftCard.topAnchor),
            rightCard.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            rightCard.bottomAnchor.constraint(equalTo: leftCard.bottomAnchor),
            rightCard.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.27),

            centerCard.topAnchor.constraint(equalTo: leftCard.topAnchor),
            centerCard.leadingAnchor.constraint(equalTo: leftCard.trailingAnchor, constant: 8),
            centerCard.trailingAnchor.constraint(equalTo: rightCard.leadingAnchor, constant: -8),
            centerCard.bottomAnchor.constraint(equalTo: leftCard.bottomAnchor),

            roomActionRow.topAnchor.constraint(equalTo: centerCard.topAnchor, constant: 8),
            roomActionRow.leadingAnchor.constraint(equalTo: centerCard.leadingAnchor, constant: 8),
            roomActionRow.trailingAnchor.constraint(equalTo: centerCard.trailingAnchor, constant: -8),
            roomActionRow.heightAnchor.constraint(equalToConstant: 36),

            roomTable.topAnchor.constraint(equalTo: roomActionRow.bottomAnchor, constant: 6),
            roomTable.leadingAnchor.constraint(equalTo: centerCard.leadingAnchor, constant: 6),
            roomTable.trailingAnchor.constraint(equalTo: centerCard.trailingAnchor, constant: -6),
            roomTable.bottomAnchor.constraint(equalTo: centerCard.bottomAnchor, constant: -6),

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
    }

    private func refreshPlayerHUD() {
        let p = GameSession.shared.selfPlayer
        nameLabel.text = "\(p.nickName) • Lv.\(p.grade)"
        powerLabel.text = "⚡️ Lực chiến: \(GunnyTheme.formatNumber(p.fightPower))"
        statsLabel.text = "Công \(p.attack) • Thủ \(p.defence)\nNhanh \(p.agility) • May \(p.luck)"
        currencyLabel.text = "💎 Xu: \(GunnyTheme.formatNumber(p.money))   🪙 Vàng: \(GunnyTheme.formatNumber(p.gold))   🎁 Lễ kim: \(GunnyTheme.formatNumber(p.giftToken))"
        avatarView.configure(with: p)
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
        cell.detailTextLabel?.font = .systemFont(ofSize: 11, weight: .medium)

        let rooms = GameSession.shared.hallRooms
        if rooms.isEmpty {
            cell.textLabel?.textColor = GunnyTheme.textMuted
            cell.textLabel?.text = "Chưa có phòng đang mở — bấm [⚔️ Tạo Phòng] để bắn với Bot hoặc Bạn bè!"
            cell.detailTextLabel?.text = nil
            cell.selectionStyle = .none
            return cell
        }

        let r = rooms[indexPath.row]
        let modeTxt = r.type == 1 ? "Khiêu chiến" : "Thi đấu"
        let statusTxt = r.isPlaying ? "🔥 Đang bắn" : "🟢 Đang chờ"
        let mapName = AssetManager.shared.maps[r.mapId]?.name ?? "Ngẫu nhiên"
        cell.textLabel?.textColor = .white
        cell.textLabel?.text = "#\(r.id) \(r.name) (\(r.totalPlayer)/\(max(2, r.placeCount)))"
        cell.detailTextLabel?.textColor = GunnyTheme.sky
        cell.detailTextLabel?.text = "\(modeTxt) • Bản đồ: \(mapName) • \(statusTxt)"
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

    @objc private func tapOpenBag() {
        GunnySoundManager.shared.playButtonClick()
        present(BagEquipViewController(), animated: true)
    }

    @objc private func tapOpenForge() {
        GunnySoundManager.shared.playButtonClick()
        present(ForgeViewController(), animated: true)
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
