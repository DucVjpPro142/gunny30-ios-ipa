import UIKit

final class HostBotPanelViewController: UIViewController {
    private let diffSeg = UISegmentedControl(items: ["Lv.1 Gà", "Lv.2 Thường", "Lv.3 Cao Thủ", "Lv.4 Ác Mộng", "Lv.5 Thần Chết"])
    private let equipSeg = UISegmentedControl(items: ["🎲 Random Túi Theo Bậc", "🪞 Copy Chủ Phòng"])
    private let countSeg = UISegmentedControl(items: ["Tự động", "1v1", "1v2", "1v3", "1v4"])

    private let godSwitch = UISwitch()
    private let powSwitch = UISwitch()
    private let guideSwitch = UISwitch()
    private let statusLbl = UILabel()

    private let diffKeys = ["easy", "normal", "hard", "nightmare", "god"]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.02, alpha: 0.92)
        buildUI()
        loadCurrentSettings()
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "🤖 TOOL CHỦ PHÒNG & BOT 5 CẤP ĐỘ"
        titleLbl.font = .systemFont(ofSize: 17, weight: .black)
        titleLbl.textColor = GunnyTheme.gold

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 13)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        for seg in [diffSeg, equipSeg, countSeg] {
            seg.translatesAutoresizingMaskIntoConstraints = false
            seg.selectedSegmentTintColor = GunnyTheme.amber
            seg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 11, weight: .bold)], for: .normal)
            seg.addTarget(self, action: #selector(saveBotSettings), for: .valueChanged)
        }
        diffSeg.selectedSegmentIndex = 1
        equipSeg.selectedSegmentIndex = 0
        countSeg.selectedSegmentIndex = 0

        let togglesRow = UIStackView(arrangedSubviews: [
            makeToggleBox("🛡 Bất tử", sw: godSwitch),
            makeToggleBox("💥 Đầy Nộ POW", sw: powSwitch),
            makeToggleBox("📏 Vạch Căn Chuẩn", sw: guideSwitch)
        ])
        togglesRow.translatesAutoresizingMaskIntoConstraints = false
        togglesRow.axis = .horizontal
        togglesRow.distribution = .fillEqually
        togglesRow.spacing = 10
        guideSwitch.isOn = true

        for sw in [godSwitch, powSwitch, guideSwitch] {
            sw.addTarget(self, action: #selector(saveHostCheats), for: .valueChanged)
        }

        let buffMoneyBtn = GunnyTheme.makeActionButton(title: "💎 Bơm +50M Xu/Vàng/Lễ Kim", bg: GunnyTheme.emerald, fontSize: 13)
        buffMoneyBtn.addTarget(self, action: #selector(tapBuffCurrency), for: .touchUpInside)

        let sendStoneBtn = GunnyTheme.makeActionButton(title: "🪨 Gửi 999 Đá Cường Hoá 5", bg: GunnyTheme.sky, fontSize: 13)
        sendStoneBtn.addTarget(self, action: #selector(tapSendStones), for: .touchUpInside)

        let sendBoomBtn = GunnyTheme.makeActionButton(title: "🔥 Gửi Super Boomerang +15", bg: UIColor(red: 0.58, green: 0.24, blue: 0.65, alpha: 1.0), fontSize: 13)
        sendBoomBtn.addTarget(self, action: #selector(tapSendBoomerang), for: .touchUpInside)

        let giftRow = UIStackView(arrangedSubviews: [buffMoneyBtn, sendStoneBtn, sendBoomBtn])
        giftRow.translatesAutoresizingMaskIntoConstraints = false
        giftRow.axis = .horizontal
        giftRow.distribution = .fillEqually
        giftRow.spacing = 8

        statusLbl.translatesAutoresizingMaskIntoConstraints = false
        statusLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        statusLbl.textColor = GunnyTheme.gold
        statusLbl.textAlignment = .center
        statusLbl.text = "Càng lên bậc cao, Bot càng tự bốc ngẫu nhiên Full Túi Đồ (Vũ khí, Cánh, Nhẫn, Châu báu, Pet) mạnh hơn!"

        let sec1 = makeSectionTitle("1. Độ khó AI & Kho đồ Random của Bot:")
        let sec2 = makeSectionTitle("2. Chế độ mặc đồ & Số lượng Bot (Solo 1v1..1v4):")

        let subRow = UIStackView(arrangedSubviews: [equipSeg, countSeg])
        subRow.translatesAutoresizingMaskIntoConstraints = false
        subRow.axis = .horizontal
        subRow.spacing = 10
        subRow.distribution = .fillEqually

        for v in [titleLbl, closeBtn, sec1, diffSeg, sec2, subRow, togglesRow, giftRow, statusLbl] {
            panel.addSubview(v)
        }

        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 18),
            panel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -18),
            panel.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            panel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -10),

            titleLbl.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),
            titleLbl.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 16),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),

            sec1.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 12),
            sec1.leadingAnchor.constraint(equalTo: titleLbl.leadingAnchor),

            diffSeg.topAnchor.constraint(equalTo: sec1.bottomAnchor, constant: 6),
            diffSeg.leadingAnchor.constraint(equalTo: titleLbl.leadingAnchor),
            diffSeg.trailingAnchor.constraint(equalTo: closeBtn.trailingAnchor),
            diffSeg.heightAnchor.constraint(equalToConstant: 34),

            sec2.topAnchor.constraint(equalTo: diffSeg.bottomAnchor, constant: 10),
            sec2.leadingAnchor.constraint(equalTo: titleLbl.leadingAnchor),

            subRow.topAnchor.constraint(equalTo: sec2.bottomAnchor, constant: 6),
            subRow.leadingAnchor.constraint(equalTo: diffSeg.leadingAnchor),
            subRow.trailingAnchor.constraint(equalTo: diffSeg.trailingAnchor),
            subRow.heightAnchor.constraint(equalToConstant: 34),

            togglesRow.topAnchor.constraint(equalTo: subRow.bottomAnchor, constant: 12),
            togglesRow.leadingAnchor.constraint(equalTo: diffSeg.leadingAnchor),
            togglesRow.trailingAnchor.constraint(equalTo: diffSeg.trailingAnchor),
            togglesRow.heightAnchor.constraint(equalToConstant: 44),

            giftRow.topAnchor.constraint(equalTo: togglesRow.bottomAnchor, constant: 12),
            giftRow.leadingAnchor.constraint(equalTo: diffSeg.leadingAnchor),
            giftRow.trailingAnchor.constraint(equalTo: diffSeg.trailingAnchor),
            giftRow.heightAnchor.constraint(equalToConstant: 40),

            statusLbl.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -10),
            statusLbl.leadingAnchor.constraint(equalTo: diffSeg.leadingAnchor),
            statusLbl.trailingAnchor.constraint(equalTo: diffSeg.trailingAnchor)
        ])
    }

    private func makeSectionTitle(_ txt: String) -> UILabel {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.text = txt
        l.font = .systemFont(ofSize: 12, weight: .bold)
        l.textColor = GunnyTheme.sky
        return l
    }

    private func makeToggleBox(_ title: String, sw: UISwitch) -> UIView {
        let box = UIView()
        box.backgroundColor = UIColor(white: 0.05, alpha: 0.8)
        box.layer.cornerRadius = 10
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.text = title
        l.font = .systemFont(ofSize: 12, weight: .bold)
        l.textColor = .white
        sw.translatesAutoresizingMaskIntoConstraints = false
        sw.onTintColor = GunnyTheme.emerald
        box.addSubview(l)
        box.addSubview(sw)
        NSLayoutConstraint.activate([
            l.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
            l.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            sw.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
            sw.centerYAnchor.constraint(equalTo: box.centerYAnchor)
        ])
        return box
    }

    private func loadCurrentSettings() {
        guard let ep = GameSession.shared.endpoint else { return }
        let user = GameSession.shared.selfPlayer.userName
        GameSession.shared.api.callHostCheat(endpoint: ep, query: ["action": "get_bot_config"]) { [weak self] json in
            guard let self = self, let bot = json?["bot"] as? [String: Any] else { return }
            if let d = bot["difficulty"] as? String, let idx = self.diffKeys.firstIndex(of: d) {
                self.diffSeg.selectedSegmentIndex = idx
            }
            let em = bot["equip_mode"] as? String ?? "tiered_random"
            self.equipSeg.selectedSegmentIndex = (em == "mirror_host") ? 1 : 0
            let cnt = bot["bot_count"] as? Int ?? 0
            self.countSeg.selectedSegmentIndex = max(0, min(4, cnt))
        }
        GameSession.shared.api.callHostCheat(endpoint: ep, query: ["action": "status", "user": user]) { [weak self] json in
            guard let self = self, let ch = json?["cheats"] as? [String: Any] else { return }
            self.godSwitch.isOn = ch["god_mode"] as? Bool ?? false
            self.powSwitch.isOn = ch["full_pow"] as? Bool ?? false
            self.guideSwitch.isOn = ch["aim_guide"] as? Bool ?? true
        }
    }

    @objc private func saveBotSettings() {
        guard let ep = GameSession.shared.endpoint else { return }
        let diff = diffKeys[max(0, min(diffKeys.count - 1, diffSeg.selectedSegmentIndex))]
        let em = equipSeg.selectedSegmentIndex == 1 ? "mirror_host" : "tiered_random"
        let cnt = String(countSeg.selectedSegmentIndex)
        GameSession.shared.api.callHostCheat(endpoint: ep, query: [
            "action": "set_bot_config",
            "difficulty": diff,
            "equip_mode": em,
            "bot_count": cnt,
            "instant_match": "true"
        ]) { [weak self] json in
            self?.statusLbl.text = (json?["message"] as? String) ?? "✅ Đã lưu cấu hình Bot 5 cấp độ!"
        }
    }

    @objc private func saveHostCheats() {
        guard let ep = GameSession.shared.endpoint else { return }
        let user = GameSession.shared.selfPlayer.userName
        GameSession.shared.api.callHostCheat(endpoint: ep, query: [
            "action": "set_cheats",
            "user": user,
            "god_mode": godSwitch.isOn ? "true" : "false",
            "full_pow": powSwitch.isOn ? "true" : "false",
            "aim_guide": guideSwitch.isOn ? "true" : "false"
        ]) { [weak self] _ in
            self?.statusLbl.text = "✅ Đã cập nhật quyền trợ giúp Chủ Phòng!"
        }
    }

    @objc private func tapBuffCurrency() {
        guard let ep = GameSession.shared.endpoint else { return }
        let user = GameSession.shared.selfPlayer.userName
        GameSession.shared.api.callHostCheat(endpoint: ep, query: [
            "action": "buff_currency",
            "user": user,
            "money": "50000000",
            "gold": "50000000",
            "gift": "5000000",
            "medal": "1000"
        ]) { [weak self] json in
            self?.statusLbl.text = (json?["message"] as? String) ?? "✅ Đã gửi 50M Xu/Vàng vào Hòm Thư!"
        }
    }

    @objc private func tapSendStones() {
        sendQuickMailItem(templateId: 11025, count: 999, strength: 0, label: "999 Đá Cường Hoá Cấp 5")
    }

    @objc private func tapSendBoomerang() {
        sendQuickMailItem(templateId: 7024, count: 1, strength: 15, label: "Super Boomerang +15 Max Chỉ Số")
    }

    private func sendQuickMailItem(templateId: Int, count: Int, strength: Int, label: String) {
        guard let ep = GameSession.shared.endpoint else { return }
        let user = GameSession.shared.selfPlayer.userName
        GameSession.shared.api.callHostCheat(endpoint: ep, query: [
            "action": "send_item",
            "user": user,
            "template_id": String(templateId),
            "count": String(count),
            "strengthen": String(strength),
            "attack": strength > 0 ? "50" : "0",
            "defence": strength > 0 ? "50" : "0",
            "agility": strength > 0 ? "50" : "0",
            "luck": strength > 0 ? "50" : "0"
        ]) { [weak self] json in
            self?.statusLbl.text = (json?["message"] as? String) ?? "✅ Đã gửi \(label) vào Hòm Thư!"
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}
