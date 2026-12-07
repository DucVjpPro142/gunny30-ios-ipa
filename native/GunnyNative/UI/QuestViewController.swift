import UIKit

final class QuestViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    // Header
    private let tabSeg = UISegmentedControl(items: ["🎁 Nhận thưởng", "📜 Chính tuyến", "📅 Hàng ngày", "🌟 Phụ tuyến"])
    private let refreshBtn = GunnyTheme.makeActionButton(title: "🔄 Làm mới", bg: GunnyTheme.sky, fontSize: 12)

    // Left Column (38%)
    private let questTable = UITableView(frame: .zero, style: .plain)
    private let emptyListLabel = UILabel()

    // Right Column (62%)
    private let detailPanel = GunnyTheme.makePanel(corner: 14, borderGold: false)
    private let questTitleLabel = UILabel()
    private let levelReqLabel = UILabel()
    private let questDescLabel = UILabel()
    private let conditionsScroll = UIScrollView()
    private let conditionsStack = UIStackView()
    private let currencyRewardLabel = UILabel()
    private let itemRewardsScroll = UIScrollView()
    private let itemRewardsStack = UIStackView()
    private let claimButton = GunnyTheme.makeActionButton(title: "🎁 NHẬN THƯỞNG", bg: GunnyTheme.emerald, fontSize: 15)

    // Local Toast
    private let toastLabel = UILabel()
    private var toastGen = 0

    // State
    private var filteredQuests: [QuestEntry] = []
    private var selectedQuestId: Int?
    private var selectedRewardItemId: Int = 0
    private var isClaimCooldown = false
    private var rewardCardViews: [(templateId: Int, isSelectable: Bool, card: QuestRewardCardView)] = []

    private var observers: [NSObjectProtocol] = []

    deinit {
        for obs in observers {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.02, alpha: 0.90)
        buildUI()
        registerObservers()
        GameSession.shared.refreshQuests(autoAcceptUnlocked: true) { [weak self] in
            self?.reloadQuestList()
        }
        reloadQuestList()
    }

    private func registerObservers() {
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: .gunnyQuestsUpdated, object: nil, queue: .main) { [weak self] _ in
            self?.reloadQuestList()
        })
        observers.append(nc.addObserver(forName: .gunnyPlayerUpdated, object: nil, queue: .main) { [weak self] _ in
            self?.reloadQuestDetail()
        })
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "📜 NHIỆM VỤ & PHẦN THƯỞNG"
        titleLbl.font = .systemFont(ofSize: 16, weight: .black)
        titleLbl.textColor = GunnyTheme.gold
        titleLbl.setContentHuggingPriority(.required, for: .horizontal)

        tabSeg.translatesAutoresizingMaskIntoConstraints = false
        tabSeg.selectedSegmentIndex = 0
        tabSeg.selectedSegmentTintColor = GunnyTheme.amber
        tabSeg.backgroundColor = UIColor(white: 0.08, alpha: 0.9)
        tabSeg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 11, weight: .bold)], for: .normal)
        tabSeg.addTarget(self, action: #selector(onTabChanged), for: .valueChanged)

        refreshBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        refreshBtn.addTarget(self, action: #selector(tapRefresh), for: .touchUpInside)
        refreshBtn.setContentHuggingPriority(.required, for: .horizontal)

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 12)
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeBtn.setContentHuggingPriority(.required, for: .horizontal)

        questTable.translatesAutoresizingMaskIntoConstraints = false
        questTable.backgroundColor = UIColor(white: 0.04, alpha: 0.82)
        questTable.layer.cornerRadius = 12
        questTable.separatorColor = UIColor(white: 1.0, alpha: 0.08)
        questTable.dataSource = self
        questTable.delegate = self
        questTable.rowHeight = 54

        emptyListLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyListLabel.font = .systemFont(ofSize: 12.5, weight: .semibold)
        emptyListLabel.textColor = GunnyTheme.textMuted
        emptyListLabel.textAlignment = .center
        emptyListLabel.numberOfLines = 2
        emptyListLabel.text = "Chưa có nhiệm vụ nào trong mục này."
        emptyListLabel.isHidden = true

        detailPanel.backgroundColor = UIColor(white: 0.05, alpha: 0.85)

        questTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        questTitleLabel.font = .systemFont(ofSize: 15, weight: .black)
        questTitleLabel.textColor = GunnyTheme.gold
        questTitleLabel.numberOfLines = 2

        levelReqLabel.translatesAutoresizingMaskIntoConstraints = false
        levelReqLabel.font = .systemFont(ofSize: 11, weight: .bold)
        levelReqLabel.textColor = GunnyTheme.sky

        questDescLabel.translatesAutoresizingMaskIntoConstraints = false
        questDescLabel.font = .systemFont(ofSize: 12, weight: .regular)
        questDescLabel.textColor = UIColor(white: 0.88, alpha: 1.0)
        questDescLabel.numberOfLines = 3

        let condHeader = UILabel()
        condHeader.translatesAutoresizingMaskIntoConstraints = false
        condHeader.text = "🎯 Điều kiện hoàn thành"
        condHeader.font = .systemFont(ofSize: 11.5, weight: .heavy)
        condHeader.textColor = GunnyTheme.sky

        conditionsScroll.translatesAutoresizingMaskIntoConstraints = false
        conditionsScroll.backgroundColor = UIColor(white: 0.03, alpha: 0.7)
        conditionsScroll.layer.cornerRadius = 10

        conditionsStack.translatesAutoresizingMaskIntoConstraints = false
        conditionsStack.axis = .vertical
        conditionsStack.spacing = 6
        conditionsScroll.addSubview(conditionsStack)

        let rewardBox = GunnyTheme.makePanel(corner: 10, borderGold: false)
        rewardBox.backgroundColor = UIColor(white: 0.03, alpha: 0.78)

        let rewardHeader = UILabel()
        rewardHeader.translatesAutoresizingMaskIntoConstraints = false
        rewardHeader.text = "🎁 Phần thưởng"
        rewardHeader.font = .systemFont(ofSize: 11.5, weight: .heavy)
        rewardHeader.textColor = GunnyTheme.gold

        currencyRewardLabel.translatesAutoresizingMaskIntoConstraints = false
        currencyRewardLabel.font = .systemFont(ofSize: 11.5, weight: .bold)
        currencyRewardLabel.textColor = .white
        currencyRewardLabel.numberOfLines = 2

        itemRewardsScroll.translatesAutoresizingMaskIntoConstraints = false
        itemRewardsScroll.showsHorizontalScrollIndicator = false

        itemRewardsStack.translatesAutoresizingMaskIntoConstraints = false
        itemRewardsStack.axis = .horizontal
        itemRewardsStack.spacing = 8
        itemRewardsStack.alignment = .center
        itemRewardsScroll.addSubview(itemRewardsStack)

        rewardBox.addSubview(rewardHeader)
        rewardBox.addSubview(currencyRewardLabel)
        rewardBox.addSubview(itemRewardsScroll)

        claimButton.addTarget(self, action: #selector(tapClaimQuest), for: .touchUpInside)

        for v in [questTitleLabel, levelReqLabel, questDescLabel, condHeader, conditionsScroll, rewardBox, claimButton] {
            detailPanel.addSubview(v)
        }

        toastLabel.translatesAutoresizingMaskIntoConstraints = false
        toastLabel.backgroundColor = UIColor(red: 0.12, green: 0.16, blue: 0.26, alpha: 0.96)
        toastLabel.textColor = GunnyTheme.gold
        toastLabel.font = .systemFont(ofSize: 12.5, weight: .bold)
        toastLabel.textAlignment = .center
        toastLabel.layer.cornerRadius = 11
        toastLabel.layer.borderWidth = 1.2
        toastLabel.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.65).cgColor
        toastLabel.clipsToBounds = true
        toastLabel.alpha = 0

        for v in [titleLbl, tabSeg, refreshBtn, closeBtn, questTable, emptyListLabel, detailPanel, toastLabel] {
            panel.addSubview(v)
        }

        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),
            panel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
            panel.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
            panel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8),

            titleLbl.topAnchor.constraint(equalTo: panel.topAnchor, constant: 10),
            titleLbl.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),

            refreshBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            refreshBtn.trailingAnchor.constraint(equalTo: closeBtn.leadingAnchor, constant: -8),

            tabSeg.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            tabSeg.leadingAnchor.constraint(greaterThanOrEqualTo: titleLbl.trailingAnchor, constant: 8),
            tabSeg.trailingAnchor.constraint(lessThanOrEqualTo: refreshBtn.leadingAnchor, constant: -8),
            tabSeg.heightAnchor.constraint(equalToConstant: 30),

            questTable.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 10),
            questTable.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 12),
            questTable.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -12),
            questTable.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.38),

            emptyListLabel.centerXAnchor.constraint(equalTo: questTable.centerXAnchor),
            emptyListLabel.centerYAnchor.constraint(equalTo: questTable.centerYAnchor),
            emptyListLabel.leadingAnchor.constraint(equalTo: questTable.leadingAnchor, constant: 12),
            emptyListLabel.trailingAnchor.constraint(equalTo: questTable.trailingAnchor, constant: -12),

            detailPanel.topAnchor.constraint(equalTo: questTable.topAnchor),
            detailPanel.leadingAnchor.constraint(equalTo: questTable.trailingAnchor, constant: 10),
            detailPanel.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),
            detailPanel.bottomAnchor.constraint(equalTo: questTable.bottomAnchor),

            questTitleLabel.topAnchor.constraint(equalTo: detailPanel.topAnchor, constant: 10),
            questTitleLabel.leadingAnchor.constraint(equalTo: detailPanel.leadingAnchor, constant: 12),
            questTitleLabel.trailingAnchor.constraint(equalTo: detailPanel.trailingAnchor, constant: -12),

            levelReqLabel.topAnchor.constraint(equalTo: questTitleLabel.bottomAnchor, constant: 2),
            levelReqLabel.leadingAnchor.constraint(equalTo: questTitleLabel.leadingAnchor),
            levelReqLabel.trailingAnchor.constraint(equalTo: questTitleLabel.trailingAnchor),

            questDescLabel.topAnchor.constraint(equalTo: levelReqLabel.bottomAnchor, constant: 4),
            questDescLabel.leadingAnchor.constraint(equalTo: questTitleLabel.leadingAnchor),
            questDescLabel.trailingAnchor.constraint(equalTo: questTitleLabel.trailingAnchor),

            condHeader.topAnchor.constraint(equalTo: questDescLabel.bottomAnchor, constant: 8),
            condHeader.leadingAnchor.constraint(equalTo: questTitleLabel.leadingAnchor),

            conditionsScroll.topAnchor.constraint(equalTo: condHeader.bottomAnchor, constant: 4),
            conditionsScroll.leadingAnchor.constraint(equalTo: questTitleLabel.leadingAnchor),
            conditionsScroll.trailingAnchor.constraint(equalTo: questTitleLabel.trailingAnchor),
            conditionsScroll.bottomAnchor.constraint(equalTo: rewardBox.topAnchor, constant: -8),

            conditionsStack.topAnchor.constraint(equalTo: conditionsScroll.topAnchor, constant: 8),
            conditionsStack.bottomAnchor.constraint(equalTo: conditionsScroll.bottomAnchor, constant: -8),
            conditionsStack.leadingAnchor.constraint(equalTo: conditionsScroll.leadingAnchor, constant: 8),
            conditionsStack.trailingAnchor.constraint(equalTo: conditionsScroll.trailingAnchor, constant: -8),
            conditionsStack.widthAnchor.constraint(equalTo: conditionsScroll.widthAnchor, constant: -16),

            rewardBox.leadingAnchor.constraint(equalTo: questTitleLabel.leadingAnchor),
            rewardBox.trailingAnchor.constraint(equalTo: questTitleLabel.trailingAnchor),
            rewardBox.bottomAnchor.constraint(equalTo: claimButton.topAnchor, constant: -8),
            rewardBox.heightAnchor.constraint(equalToConstant: 120),

            rewardHeader.topAnchor.constraint(equalTo: rewardBox.topAnchor, constant: 6),
            rewardHeader.leadingAnchor.constraint(equalTo: rewardBox.leadingAnchor, constant: 10),

            currencyRewardLabel.topAnchor.constraint(equalTo: rewardBox.topAnchor, constant: 6),
            currencyRewardLabel.leadingAnchor.constraint(equalTo: rewardHeader.trailingAnchor, constant: 8),
            currencyRewardLabel.trailingAnchor.constraint(equalTo: rewardBox.trailingAnchor, constant: -10),

            itemRewardsScroll.topAnchor.constraint(equalTo: currencyRewardLabel.bottomAnchor, constant: 6),
            itemRewardsScroll.leadingAnchor.constraint(equalTo: rewardBox.leadingAnchor, constant: 8),
            itemRewardsScroll.trailingAnchor.constraint(equalTo: rewardBox.trailingAnchor, constant: -8),
            itemRewardsScroll.bottomAnchor.constraint(equalTo: rewardBox.bottomAnchor, constant: -6),

            itemRewardsStack.topAnchor.constraint(equalTo: itemRewardsScroll.topAnchor),
            itemRewardsStack.bottomAnchor.constraint(equalTo: itemRewardsScroll.bottomAnchor),
            itemRewardsStack.leadingAnchor.constraint(equalTo: itemRewardsScroll.leadingAnchor),
            itemRewardsStack.trailingAnchor.constraint(equalTo: itemRewardsScroll.trailingAnchor),
            itemRewardsStack.heightAnchor.constraint(equalTo: itemRewardsScroll.heightAnchor),

            claimButton.bottomAnchor.constraint(equalTo: detailPanel.bottomAnchor, constant: -10),
            claimButton.leadingAnchor.constraint(equalTo: questTitleLabel.leadingAnchor),
            claimButton.trailingAnchor.constraint(equalTo: questTitleLabel.trailingAnchor),
            claimButton.heightAnchor.constraint(equalToConstant: 40),

            toastLabel.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
            toastLabel.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 4),
            toastLabel.widthAnchor.constraint(lessThanOrEqualTo: panel.widthAnchor, multiplier: 0.72),
            toastLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 30)
        ])
    }

    private func reloadQuestList() {
        let allEntries = GameSession.shared.mergedQuestEntries()
        let tabIdx = tabSeg.selectedSegmentIndex

        filteredQuests = allEntries.filter { q in
            switch tabIdx {
            case 0:
                return q.canClaim && !q.isComplete
            case 1:
                return q.questType == 0 && !q.isComplete
            case 2:
                return q.questType == 2 && !q.isComplete
            default:
                return (q.questType == 1 || q.questType >= 3) && !q.isComplete
            }
        }

        emptyListLabel.isHidden = !filteredQuests.isEmpty
        questTable.reloadData()

        if let curId = selectedQuestId, filteredQuests.contains(where: { $0.id == curId }) {
            // keep current selection
        } else {
            selectedQuestId = filteredQuests.first?.id
            resetDefaultRewardSelection()
        }
        reloadQuestDetail()
    }

    private func currentSelectedQuest() -> QuestEntry? {
        guard let id = selectedQuestId else { return nil }
        return filteredQuests.first(where: { $0.id == id })
    }

    private func resetDefaultRewardSelection() {
        guard let q = currentSelectedQuest() else {
            selectedRewardItemId = 0
            return
        }
        let selectable = q.itemRewards.filter { $0.isSelect }
        if selectable.isEmpty {
            selectedRewardItemId = 0
            return
        }
        let targetSex = GameSession.shared.selfPlayer.sex ? 1 : 2
        if let sexMatch = selectable.first(where: { r in
            guard let tpl = AssetManager.shared.items[r.templateId] else { return false }
            return tpl.needSex == 0 || tpl.needSex == targetSex
        }) {
            selectedRewardItemId = sexMatch.templateId
        } else {
            selectedRewardItemId = selectable.first?.templateId ?? 0
        }
    }

    private func reloadQuestDetail() {
        for sub in conditionsStack.arrangedSubviews {
            conditionsStack.removeArrangedSubview(sub)
            sub.removeFromSuperview()
        }
        for sub in itemRewardsStack.arrangedSubviews {
            itemRewardsStack.removeArrangedSubview(sub)
            sub.removeFromSuperview()
        }
        rewardCardViews.removeAll()

        guard let q = currentSelectedQuest() else {
            questTitleLabel.text = "Chọn nhiệm vụ bên trái"
            levelReqLabel.text = ""
            questDescLabel.text = "Hoàn thành điều kiện nhiệm vụ để nhận EXP, Vàng, Xu, Lễ kim và trang bị."
            currencyRewardLabel.text = ""
            claimButton.isEnabled = false
            claimButton.alpha = 0.5
            return
        }

        questTitleLabel.text = q.canClaim ? "🎁 \(q.title)" : "📜 \(q.title)"
        let maxLvTxt = q.needMaxLevel > 0 ? " - \(q.needMaxLevel)" : "+"
        levelReqLabel.text = "Yêu cầu cấp: \(q.needMinLevel)\(maxLvTxt) • \(q.isAccepted ? "Đã nhận" : "Chưa nhận")"

        let desc = !q.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? q.detail : q.objective
        questDescLabel.text = desc.isEmpty ? "Hoàn thành nhiệm vụ để nhận thưởng." : desc

        if q.conditions.isEmpty {
            let lbl = UILabel()
            lbl.text = "Không có điều kiện bổ sung."
            lbl.font = .systemFont(ofSize: 11.5, weight: .medium)
            lbl.textColor = GunnyTheme.textMuted
            conditionsStack.addArrangedSubview(lbl)
        } else {
            for c in q.conditions {
                conditionsStack.addArrangedSubview(makeConditionRow(c))
            }
        }

        var parts: [String] = []
        if q.gp > 0 { parts.append("✨ EXP: \(GunnyTheme.formatNumber(q.gp))") }
        if q.gold > 0 { parts.append("🪙 Vàng: \(GunnyTheme.formatNumber(q.gold))") }
        if q.money > 0 { parts.append("💎 Xu: \(GunnyTheme.formatNumber(q.money))") }
        if q.giftToken > 0 { parts.append("🎁 Lễ kim: \(GunnyTheme.formatNumber(q.giftToken))") }
        if q.medal > 0 { parts.append("🏅 Huân chương: \(GunnyTheme.formatNumber(q.medal))") }
        if q.offer > 0 { parts.append("🎖 Công trạng: \(GunnyTheme.formatNumber(q.offer))") }
        currencyRewardLabel.text = parts.isEmpty ? "Vật phẩm bên dưới:" : parts.joined(separator: "   ")

        let hasSelectable = q.itemRewards.contains(where: { $0.isSelect })
        if hasSelectable && !q.itemRewards.contains(where: { $0.isSelect && $0.templateId == selectedRewardItemId }) {
            resetDefaultRewardSelection()
        }

        for r in q.itemRewards {
            let card = QuestRewardCardView(reward: r, isSelected: r.isSelect && r.templateId == selectedRewardItemId)
            card.onTap = { [weak self] tid in
                guard let self = self, r.isSelect else { return }
                self.selectedRewardItemId = tid
                self.refreshRewardCardSelections()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            itemRewardsStack.addArrangedSubview(card)
            rewardCardViews.append((r.templateId, r.isSelect, card))
        }

        let canClaimNow = q.canClaim && !q.isComplete && !isClaimCooldown
        claimButton.isEnabled = canClaimNow
        claimButton.alpha = canClaimNow ? 1.0 : 0.48
        claimButton.setTitle(q.canClaim ? "🎁 NHẬN THƯỞNG" : "⏳ Chưa hoàn thành", for: .normal)
    }

    private func refreshRewardCardSelections() {
        for entry in rewardCardViews {
            entry.card.setSelected(entry.isSelectable && entry.templateId == selectedRewardItemId)
        }
    }

    private func makeConditionRow(_ c: QuestConditionItem) -> UIView {
        let box = UIView()
        box.translatesAutoresizingMaskIntoConstraints = false
        box.backgroundColor = UIColor(white: 0.10, alpha: 0.85)
        box.layer.cornerRadius = 8

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = c.isOptional ? "[Tuỳ chọn] \(c.title)" : c.title
        titleLbl.font = .systemFont(ofSize: 11.5, weight: .semibold)
        titleLbl.textColor = c.isComplete ? GunnyTheme.emerald : .white
        titleLbl.numberOfLines = 2

        let countLbl = UILabel()
        countLbl.translatesAutoresizingMaskIntoConstraints = false
        countLbl.text = c.isComplete ? "\(c.current)/\(c.target) ✅" : "\(c.current)/\(c.target)"
        countLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .black)
        countLbl.textColor = c.isComplete ? GunnyTheme.emerald : GunnyTheme.gold
        countLbl.setContentHuggingPriority(.required, for: .horizontal)
        countLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let prog = UIProgressView(progressViewStyle: .default)
        prog.translatesAutoresizingMaskIntoConstraints = false
        let ratio = Float(c.current) / Float(max(1, c.target))
        prog.progress = min(1.0, max(0.0, ratio))
        prog.progressTintColor = c.isComplete ? GunnyTheme.emerald : GunnyTheme.sky
        prog.trackTintColor = UIColor(white: 1.0, alpha: 0.14)

        box.addSubview(titleLbl)
        box.addSubview(countLbl)
        box.addSubview(prog)

        NSLayoutConstraint.activate([
            titleLbl.topAnchor.constraint(equalTo: box.topAnchor, constant: 6),
            titleLbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 8),
            titleLbl.trailingAnchor.constraint(lessThanOrEqualTo: countLbl.leadingAnchor, constant: -8),

            countLbl.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            countLbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -8),

            prog.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 5),
            prog.leadingAnchor.constraint(equalTo: titleLbl.leadingAnchor),
            prog.trailingAnchor.constraint(equalTo: countLbl.trailingAnchor),
            prog.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -6),
            prog.heightAnchor.constraint(equalToConstant: 4)
        ])

        return box
    }

    private func showLocalToast(_ text: String) {
        toastGen += 1
        let gen = toastGen
        toastLabel.text = "  \(text)  "
        toastLabel.superview?.bringSubviewToFront(toastLabel)
        UIView.animate(withDuration: 0.16) {
            self.toastLabel.alpha = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            guard let self = self, self.toastGen == gen else { return }
            UIView.animate(withDuration: 0.28) {
                self.toastLabel.alpha = 0
            }
        }
    }

    // MARK: - UITableView

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        filteredQuests.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "QuestCell")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "QuestCell")
        let q = filteredQuests[indexPath.row]
        let isSelected = (q.id == selectedQuestId)
        cell.backgroundColor = isSelected ? UIColor(red: 0.22, green: 0.26, blue: 0.40, alpha: 0.9) : .clear

        let doneCount = q.conditions.filter { $0.isComplete }.count
        let totalCount = q.conditions.count
        let statusIcon = q.canClaim ? "🎁 " : "📜 "
        cell.textLabel?.text = "\(statusIcon)\(q.title)"
        cell.textLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        cell.textLabel?.textColor = q.canClaim ? GunnyTheme.gold : .white

        let badgeText = q.canClaim
            ? "✓ Hoàn thành (\(doneCount)/\(max(1, totalCount)))"
            : "Tiến độ: \(doneCount)/\(max(1, totalCount)) • Lv.\(q.needMinLevel)+"
        cell.detailTextLabel?.text = badgeText
        cell.detailTextLabel?.font = .systemFont(ofSize: 10.5, weight: .semibold)
        cell.detailTextLabel?.textColor = q.canClaim ? GunnyTheme.emerald : GunnyTheme.sky

        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let q = filteredQuests[indexPath.row]
        selectedQuestId = q.id
        resetDefaultRewardSelection()
        questTable.reloadData()
        reloadQuestDetail()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    // MARK: - Actions

    @objc private func onTabChanged() {
        GunnySoundManager.shared.playButtonClick()
        selectedQuestId = nil
        reloadQuestList()
    }

    @objc private func tapRefresh() {
        GunnySoundManager.shared.playButtonClick()
        showLocalToast("🔄 Đang đồng bộ nhiệm vụ...")
        GameSession.shared.refreshQuests(autoAcceptUnlocked: true) { [weak self] in
            self?.reloadQuestList()
        }
    }

    @objc private func tapClaimQuest() {
        guard !isClaimCooldown, let q = currentSelectedQuest(), q.canClaim, !q.isComplete else { return }
        isClaimCooldown = true
        claimButton.isEnabled = false
        claimButton.alpha = 0.48

        let hasSelectable = q.itemRewards.contains(where: { $0.isSelect })
        let rewardId = hasSelectable ? selectedRewardItemId : 0

        UINotificationFeedbackGenerator().notificationOccurred(.success)
        showLocalToast("🎁 Đang nhận thưởng...")
        GameSession.shared.claimQuest(questId: q.id, selectedRewardItemId: rewardId)

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in
            guard let self = self else { return }
            self.isClaimCooldown = false
            self.reloadQuestDetail()
        }
    }

    @objc private func closeTapped() {
        GunnySoundManager.shared.playBackClick()
        dismiss(animated: true)
    }
}

private final class QuestRewardCardView: UIView {
    var onTap: ((Int) -> Void)?

    private let templateId: Int
    private let isSelectable: Bool
    private let iconView = UIImageView()
    private let countLabel = UILabel()
    private let nameLabel = UILabel()
    private let selectBadge = UILabel()

    init(reward: QuestRewardItem, isSelected: Bool) {
        self.templateId = reward.templateId
        self.isSelectable = reward.isSelect
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = GunnyTheme.cardBg
        layer.cornerRadius = 10
        layer.borderWidth = 1.4

        let tpl = AssetManager.shared.items[reward.templateId]

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit

        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .black)
        countLabel.textColor = GunnyTheme.gold
        countLabel.backgroundColor = UIColor(white: 0.0, alpha: 0.78)
        countLabel.layer.cornerRadius = 4
        countLabel.clipsToBounds = true
        countLabel.text = " x\(max(1, reward.count)) "

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 9, weight: .bold)
        nameLabel.textColor = .white
        nameLabel.textAlignment = .center
        nameLabel.numberOfLines = 1
        nameLabel.text = tpl?.name ?? "#\(reward.templateId)"

        selectBadge.translatesAutoresizingMaskIntoConstraints = false
        selectBadge.font = .systemFont(ofSize: 8.5, weight: .black)
        selectBadge.textColor = .black
        selectBadge.backgroundColor = GunnyTheme.gold
        selectBadge.layer.cornerRadius = 4
        selectBadge.clipsToBounds = true
        selectBadge.text = " ✓ Đã chọn "
        selectBadge.isHidden = true

        addSubview(iconView)
        addSubview(countLabel)
        addSubview(nameLabel)
        addSubview(selectBadge)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 78),
            heightAnchor.constraint(equalToConstant: 74),

            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 38),
            iconView.heightAnchor.constraint(equalToConstant: 38),

            countLabel.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            countLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),

            selectBadge.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            selectBadge.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 3),

            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 3),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),
            nameLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4)
        ])

        if let tpl = tpl {
            AssetManager.shared.loadImage(relativePath: AssetManager.shared.iconPath(for: tpl)) { [weak self] img in
                self?.iconView.image = img
            }
        }

        if isSelectable {
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
            addGestureRecognizer(tap)
            isUserInteractionEnabled = true
        }
        setSelected(isSelected)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSelected(_ selected: Bool) {
        let tpl = AssetManager.shared.items[templateId]
        let qColor = GunnyTheme.qualityColor(tpl?.quality ?? 1)
        if isSelectable && selected {
            layer.borderColor = GunnyTheme.gold.cgColor
            layer.borderWidth = 2.4
            selectBadge.isHidden = false
            backgroundColor = UIColor(red: 0.24, green: 0.27, blue: 0.36, alpha: 0.98)
        } else {
            layer.borderColor = qColor.withAlphaComponent(0.6).cgColor
            layer.borderWidth = 1.2
            selectBadge.isHidden = true
            backgroundColor = GunnyTheme.cardBg
        }
    }

    @objc private func handleTap() {
        onTap?(templateId)
    }
}
