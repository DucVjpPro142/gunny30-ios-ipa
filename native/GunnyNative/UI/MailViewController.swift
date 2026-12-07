import UIKit

final class MailViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let detailView = UITextView()
    private let claimOneBtn = GunnyTheme.makeActionButton(title: "📥 Nhận Thư Này", bg: GunnyTheme.emerald, fontSize: 13)
    private var mails: [MailEntry] = []
    private var selectedMail: MailEntry?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.02, alpha: 0.90)
        buildUI()
        fetchMailList()
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "✉️ HÒM THƯ & NHẬN ĐỒ NATIVE"
        titleLbl.font = .systemFont(ofSize: 17, weight: .black)
        titleLbl.textColor = GunnyTheme.gold

        let claimAllBtn = GunnyTheme.makeActionButton(title: "⚡️ Nhận Tất Cả Đính Kèm", bg: GunnyTheme.amber, fontSize: 13)
        claimAllBtn.addTarget(self, action: #selector(tapClaimAll), for: .touchUpInside)

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 13)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = UIColor(white: 0.04, alpha: 0.8)
        tableView.layer.cornerRadius = 12
        tableView.separatorColor = UIColor(white: 1.0, alpha: 0.08)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 52

        detailView.translatesAutoresizingMaskIntoConstraints = false
        detailView.backgroundColor = UIColor(white: 0.04, alpha: 0.8)
        detailView.textColor = .white
        detailView.font = .systemFont(ofSize: 13, weight: .medium)
        detailView.isEditable = false
        detailView.layer.cornerRadius = 12
        detailView.text = "Chọn một bức thư bên trái để xem nội dung và nhận vật phẩm."

        claimOneBtn.isHidden = true
        claimOneBtn.addTarget(self, action: #selector(tapClaimSelected), for: .touchUpInside)

        for v in [titleLbl, claimAllBtn, closeBtn, tableView, detailView, claimOneBtn] {
            panel.addSubview(v)
        }

        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 14),
            panel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -14),
            panel.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            panel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -10),

            titleLbl.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),
            titleLbl.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 16),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),

            claimAllBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            claimAllBtn.trailingAnchor.constraint(equalTo: closeBtn.leadingAnchor, constant: -10),

            tableView.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 12),
            tableView.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            tableView.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -14),
            tableView.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.48),

            detailView.topAnchor.constraint(equalTo: tableView.topAnchor),
            detailView.leadingAnchor.constraint(equalTo: tableView.trailingAnchor, constant: 12),
            detailView.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            detailView.bottomAnchor.constraint(equalTo: claimOneBtn.topAnchor, constant: -10),

            claimOneBtn.trailingAnchor.constraint(equalTo: detailView.trailingAnchor),
            claimOneBtn.bottomAnchor.constraint(equalTo: tableView.bottomAnchor),
            claimOneBtn.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    private func fetchMailList() {
        guard let ep = GameSession.shared.endpoint else { return }
        GameSession.shared.api.fetchMails(endpoint: ep, userId: GameSession.shared.selfPlayer.id) { [weak self] list in
            self?.mails = list
            self?.tableView.reloadData()
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        mails.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "MailCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "MailCell")
        cell.backgroundColor = .clear
        let m = mails[indexPath.row]
        let icon = m.hasAttachments ? "🎁 " : "✉️ "
        cell.textLabel?.textColor = m.hasAttachments ? GunnyTheme.gold : .white
        cell.textLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        cell.textLabel?.text = "\(icon)\(m.title)"
        cell.detailTextLabel?.textColor = GunnyTheme.textMuted
        cell.detailTextLabel?.font = .systemFont(ofSize: 11)
        cell.detailTextLabel?.text = "\(m.sender) • \(m.sendTime) • \(m.annexSummary)"
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let m = mails[indexPath.row]
        selectedMail = m
        detailView.text = """
        Tiêu đề: \(m.title)
        Người gửi: \(m.sender) (\(m.sendTime))

        \(m.content)

        Đính kèm: \(m.annexSummary.isEmpty ? "Không có vật phẩm" : m.annexSummary)
        Xu: \(m.money) | Vàng: \(m.gold) | Lễ kim: \(m.giftToken)
        """
        claimOneBtn.isHidden = !m.hasAttachments
    }

    @objc private func tapClaimSelected() {
        guard let m = selectedMail else { return }
        GameSession.shared.claimMailAttachments(mailId: m.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.fetchMailList()
        }
    }

    @objc private func tapClaimAll() {
        let attachMails = mails.filter { $0.hasAttachments }
        for (idx, m) in attachMails.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(idx) * 0.12) {
                GameSession.shared.claimMailAttachments(mailId: m.id)
            }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(attachMails.count) * 0.14 + 0.5) { [weak self] in
            self?.fetchMailList()
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}
