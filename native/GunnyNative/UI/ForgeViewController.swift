import UIKit

final class ForgeViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private struct FusionGroup {
        let templateId: Int
        let template: ItemTemplate
        let sources: [InventoryItem]
        let totalCount: Int
    }

    private enum ForgeTab: Int {
        case strengthen = 0
        case compose = 1
        case fusion = 2
    }

    // Header
    private let tabSeg = UISegmentedControl(items: ["🔥 Cường Hoá", "💎 Hợp Thành", "⚗️ Dung Luyện"])
    private let goldLabel = UILabel()

    // Columns
    private let leftHeaderLabel = UILabel()
    private let rightHeaderLabel = UILabel()
    private let equipTable = UITableView(frame: .zero, style: .plain)
    private let materialTable = UITableView(frame: .zero, style: .plain)

    // Center Forge Workspace
    private let centerBox = GunnyTheme.makePanel(corner: 14, borderGold: false)
    private let targetIconView = UIImageView()
    private let targetEquipLabel = UILabel()
    private let slotGridStack = UIStackView()
    private var slotCards: [ForgeSlotBadgeView] = []
    private let detailStatusLabel = UILabel()
    private let warningLabel = UILabel()
    private let rateLabel = UILabel()
    private let fusionResultCard = ForgeSlotBadgeView(title: "Kết quả")
    private let forgeButton = GunnyTheme.makeActionButton(title: "🔥 CƯỜNG HOÁ NGAY", bg: GunnyTheme.amber, fontSize: 15)
    private let clearButton = GunnyTheme.makeActionButton(title: "🧹 Trả đồ về túi", bg: UIColor(white: 0.25, alpha: 0.92), fontSize: 12)

    // VFX Overlay
    private let vfxOverlay = UIView()
    private let vfxIconLabel = UILabel()
    private let vfxTitleLabel = UILabel()
    private let vfxMsgLabel = UILabel()
    private var vfxGeneration = 0

    // Data sources
    private var currentTab: ForgeTab = .strengthen
    private var strengthenEquips: [InventoryItem] = []
    private var strengthenMaterials: [InventoryItem] = []
    private var composeEquips: [InventoryItem] = []
    private var composeMaterials: [InventoryItem] = []
    private var fusionGroups: [FusionGroup] = []
    private var lastPreviewSignature = ""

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
        refreshGoldHUD()
        reloadForgeState()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        GameSession.shared.clearStoreBag()
    }

    private func registerObservers() {
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: .gunnyInventoryUpdated, object: nil, queue: .main) { [weak self] _ in
            self?.reloadForgeState()
        })
        observers.append(nc.addObserver(forName: .gunnyPlayerUpdated, object: nil, queue: .main) { [weak self] _ in
            self?.refreshGoldHUD()
        })
        observers.append(nc.addObserver(forName: .gunnyFusionPreview, object: nil, queue: .main) { [weak self] _ in
            self?.reloadForgeState()
        })
        observers.append(nc.addObserver(forName: .gunnyForgeResult, object: nil, queue: .main) { [weak self] notif in
            guard let self = self else { return }
            let evt = (notif.object as? ForgeResultEvent)
                ?? notif.userInfo?.values.compactMap { $0 as? ForgeResultEvent }.first
            if let evt = evt {
                self.showForgeResultVFX(evt)
            }
            self.reloadForgeState()
        })
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "⚒ TIỆM RÈN GUNNY 3.0"
        titleLbl.font = .systemFont(ofSize: 16, weight: .black)
        titleLbl.textColor = GunnyTheme.gold
        titleLbl.setContentHuggingPriority(.required, for: .horizontal)

        tabSeg.translatesAutoresizingMaskIntoConstraints = false
        tabSeg.selectedSegmentIndex = 0
        tabSeg.selectedSegmentTintColor = GunnyTheme.amber
        tabSeg.backgroundColor = UIColor(white: 0.08, alpha: 0.9)
        tabSeg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 11.5, weight: .bold)], for: .normal)
        tabSeg.addTarget(self, action: #selector(onTabChanged), for: .valueChanged)

        goldLabel.translatesAutoresizingMaskIntoConstraints = false
        goldLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .black)
        goldLabel.textColor = GunnyTheme.gold
        goldLabel.textAlignment = .right
        goldLabel.setContentHuggingPriority(.required, for: .horizontal)

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 12)
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 12, bottom: 7, right: 12)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeBtn.setContentHuggingPriority(.required, for: .horizontal)

        for lbl in [leftHeaderLabel, rightHeaderLabel] {
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbl.textColor = GunnyTheme.sky
        }

        for t in [equipTable, materialTable] {
            t.translatesAutoresizingMaskIntoConstraints = false
            t.backgroundColor = UIColor(white: 0.04, alpha: 0.82)
            t.layer.cornerRadius = 12
            t.separatorColor = UIColor(white: 1.0, alpha: 0.08)
            t.dataSource = self
            t.delegate = self
            t.rowHeight = 46
        }

        centerBox.backgroundColor = UIColor(white: 0.05, alpha: 0.86)

        targetIconView.translatesAutoresizingMaskIntoConstraints = false
        targetIconView.contentMode = .scaleAspectFit
        targetIconView.backgroundColor = GunnyTheme.cardBg
        targetIconView.layer.cornerRadius = 10
        targetIconView.layer.borderWidth = 1.2
        targetIconView.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.45).cgColor

        targetEquipLabel.translatesAutoresizingMaskIntoConstraints = false
        targetEquipLabel.font = .systemFont(ofSize: 13, weight: .heavy)
        targetEquipLabel.textColor = .white
        targetEquipLabel.numberOfLines = 2
        targetEquipLabel.textAlignment = .center

        slotGridStack.translatesAutoresizingMaskIntoConstraints = false
        slotGridStack.axis = .horizontal
        slotGridStack.spacing = 6
        slotGridStack.distribution = .fillEqually

        for _ in 0..<5 {
            let badge = ForgeSlotBadgeView(title: "Ô")
            slotCards.append(badge)
            slotGridStack.addArrangedSubview(badge)
        }

        detailStatusLabel.translatesAutoresizingMaskIntoConstraints = false
        detailStatusLabel.font = .systemFont(ofSize: 11.5, weight: .semibold)
        detailStatusLabel.textColor = GunnyTheme.sky
        detailStatusLabel.numberOfLines = 3
        detailStatusLabel.textAlignment = .center

        warningLabel.translatesAutoresizingMaskIntoConstraints = false
        warningLabel.font = .systemFont(ofSize: 11, weight: .bold)
        warningLabel.textColor = GunnyTheme.crimson
        warningLabel.numberOfLines = 2
        warningLabel.textAlignment = .center
        warningLabel.isHidden = true

        rateLabel.translatesAutoresizingMaskIntoConstraints = false
        rateLabel.font = .monospacedDigitSystemFont(ofSize: 16, weight: .black)
        rateLabel.textColor = GunnyTheme.emerald
        rateLabel.textAlignment = .center
        rateLabel.adjustsFontSizeToFitWidth = true
        rateLabel.minimumScaleFactor = 0.75

        fusionResultCard.isHidden = true

        forgeButton.addTarget(self, action: #selector(tapPrimaryForgeAction), for: .touchUpInside)
        clearButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        clearButton.addTarget(self, action: #selector(tapClearForge), for: .touchUpInside)

        for v in [targetIconView, targetEquipLabel, slotGridStack, detailStatusLabel, warningLabel, rateLabel, fusionResultCard, forgeButton, clearButton] {
            centerBox.addSubview(v)
        }

        // VFX Result Overlay
        vfxOverlay.translatesAutoresizingMaskIntoConstraints = false
        vfxOverlay.backgroundColor = UIColor(red: 0.06, green: 0.08, blue: 0.14, alpha: 0.96)
        vfxOverlay.layer.cornerRadius = 18
        vfxOverlay.layer.borderWidth = 2.4
        vfxOverlay.layer.shadowColor = UIColor.black.cgColor
        vfxOverlay.layer.shadowOpacity = 0.55
        vfxOverlay.layer.shadowRadius = 16
        vfxOverlay.alpha = 0
        vfxOverlay.isUserInteractionEnabled = false

        vfxIconLabel.translatesAutoresizingMaskIntoConstraints = false
        vfxIconLabel.font = .systemFont(ofSize: 38)
        vfxIconLabel.textAlignment = .center

        vfxTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        vfxTitleLabel.font = .systemFont(ofSize: 18, weight: .black)
        vfxTitleLabel.textAlignment = .center

        vfxMsgLabel.translatesAutoresizingMaskIntoConstraints = false
        vfxMsgLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        vfxMsgLabel.textColor = .white
        vfxMsgLabel.textAlignment = .center
        vfxMsgLabel.numberOfLines = 3

        vfxOverlay.addSubview(vfxIconLabel)
        vfxOverlay.addSubview(vfxTitleLabel)
        vfxOverlay.addSubview(vfxMsgLabel)

        for v in [titleLbl, tabSeg, goldLabel, closeBtn, leftHeaderLabel, rightHeaderLabel, equipTable, materialTable, centerBox, vfxOverlay] {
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

            goldLabel.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            goldLabel.trailingAnchor.constraint(equalTo: closeBtn.leadingAnchor, constant: -10),

            tabSeg.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            tabSeg.leadingAnchor.constraint(greaterThanOrEqualTo: titleLbl.trailingAnchor, constant: 10),
            tabSeg.trailingAnchor.constraint(lessThanOrEqualTo: goldLabel.leadingAnchor, constant: -10),
            tabSeg.widthAnchor.constraint(lessThanOrEqualToConstant: 360),
            tabSeg.heightAnchor.constraint(equalToConstant: 30),

            leftHeaderLabel.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 10),
            leftHeaderLabel.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),

            rightHeaderLabel.topAnchor.constraint(equalTo: leftHeaderLabel.topAnchor),
            rightHeaderLabel.leadingAnchor.constraint(equalTo: materialTable.leadingAnchor, constant: 2),
            rightHeaderLabel.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),

            equipTable.topAnchor.constraint(equalTo: leftHeaderLabel.bottomAnchor, constant: 4),
            equipTable.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 12),
            equipTable.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -12),
            equipTable.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.30),

            materialTable.topAnchor.constraint(equalTo: equipTable.topAnchor),
            materialTable.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),
            materialTable.bottomAnchor.constraint(equalTo: equipTable.bottomAnchor),
            materialTable.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.30),

            centerBox.topAnchor.constraint(equalTo: leftHeaderLabel.topAnchor),
            centerBox.leadingAnchor.constraint(equalTo: equipTable.trailingAnchor, constant: 10),
            centerBox.trailingAnchor.constraint(equalTo: materialTable.leadingAnchor, constant: -10),
            centerBox.bottomAnchor.constraint(equalTo: equipTable.bottomAnchor),

            targetIconView.topAnchor.constraint(equalTo: centerBox.topAnchor, constant: 10),
            targetIconView.centerXAnchor.constraint(equalTo: centerBox.centerXAnchor),
            targetIconView.widthAnchor.constraint(equalToConstant: 46),
            targetIconView.heightAnchor.constraint(equalToConstant: 46),

            targetEquipLabel.topAnchor.constraint(equalTo: targetIconView.bottomAnchor, constant: 6),
            targetEquipLabel.leadingAnchor.constraint(equalTo: centerBox.leadingAnchor, constant: 8),
            targetEquipLabel.trailingAnchor.constraint(equalTo: centerBox.trailingAnchor, constant: -8),

            slotGridStack.topAnchor.constraint(equalTo: targetEquipLabel.bottomAnchor, constant: 8),
            slotGridStack.leadingAnchor.constraint(equalTo: centerBox.leadingAnchor, constant: 8),
            slotGridStack.trailingAnchor.constraint(equalTo: centerBox.trailingAnchor, constant: -8),
            slotGridStack.heightAnchor.constraint(equalToConstant: 56),

            detailStatusLabel.topAnchor.constraint(equalTo: slotGridStack.bottomAnchor, constant: 8),
            detailStatusLabel.leadingAnchor.constraint(equalTo: targetEquipLabel.leadingAnchor),
            detailStatusLabel.trailingAnchor.constraint(equalTo: targetEquipLabel.trailingAnchor),

            warningLabel.topAnchor.constraint(equalTo: detailStatusLabel.bottomAnchor, constant: 4),
            warningLabel.leadingAnchor.constraint(equalTo: targetEquipLabel.leadingAnchor),
            warningLabel.trailingAnchor.constraint(equalTo: targetEquipLabel.trailingAnchor),

            rateLabel.topAnchor.constraint(equalTo: warningLabel.bottomAnchor, constant: 6),
            rateLabel.leadingAnchor.constraint(equalTo: targetEquipLabel.leadingAnchor),
            rateLabel.trailingAnchor.constraint(equalTo: targetEquipLabel.trailingAnchor),

            fusionResultCard.topAnchor.constraint(equalTo: targetIconView.topAnchor),
            fusionResultCard.trailingAnchor.constraint(equalTo: centerBox.trailingAnchor, constant: -10),
            fusionResultCard.widthAnchor.constraint(equalToConstant: 64),
            fusionResultCard.heightAnchor.constraint(equalToConstant: 54),

            forgeButton.bottomAnchor.constraint(equalTo: clearButton.topAnchor, constant: -8),
            forgeButton.leadingAnchor.constraint(equalTo: centerBox.leadingAnchor, constant: 12),
            forgeButton.trailingAnchor.constraint(equalTo: centerBox.trailingAnchor, constant: -12),
            forgeButton.heightAnchor.constraint(equalToConstant: 42),

            clearButton.bottomAnchor.constraint(equalTo: centerBox.bottomAnchor, constant: -10),
            clearButton.centerXAnchor.constraint(equalTo: centerBox.centerXAnchor),

            vfxOverlay.centerXAnchor.constraint(equalTo: centerBox.centerXAnchor),
            vfxOverlay.centerYAnchor.constraint(equalTo: centerBox.centerYAnchor),
            vfxOverlay.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.42),

            vfxIconLabel.topAnchor.constraint(equalTo: vfxOverlay.topAnchor, constant: 14),
            vfxIconLabel.centerXAnchor.constraint(equalTo: vfxOverlay.centerXAnchor),

            vfxTitleLabel.topAnchor.constraint(equalTo: vfxIconLabel.bottomAnchor, constant: 4),
            vfxTitleLabel.leadingAnchor.constraint(equalTo: vfxOverlay.leadingAnchor, constant: 14),
            vfxTitleLabel.trailingAnchor.constraint(equalTo: vfxOverlay.trailingAnchor, constant: -14),

            vfxMsgLabel.topAnchor.constraint(equalTo: vfxTitleLabel.bottomAnchor, constant: 6),
            vfxMsgLabel.leadingAnchor.constraint(equalTo: vfxOverlay.leadingAnchor, constant: 14),
            vfxMsgLabel.trailingAnchor.constraint(equalTo: vfxOverlay.trailingAnchor, constant: -14),
            vfxMsgLabel.bottomAnchor.constraint(equalTo: vfxOverlay.bottomAnchor, constant: -14)
        ])
    }

    private func refreshGoldHUD() {
        goldLabel.text = "🪙 Vàng: \(GunnyTheme.formatNumber(GameSession.shared.selfPlayer.gold))"
    }

    @objc private func onTabChanged() {
        GunnySoundManager.shared.playButtonClick()
        currentTab = ForgeTab(rawValue: tabSeg.selectedSegmentIndex) ?? .strengthen
        lastPreviewSignature = ""
        GameSession.shared.clearStoreBag()
        reloadForgeState()
    }

    private func reloadForgeState() {
        let gs = GameSession.shared
        let items = AssetManager.shared.items
        warningLabel.isHidden = true
        fusionResultCard.isHidden = true
        targetIconView.isHidden = false

        switch currentTab {
        case .strengthen:
            leftHeaderLabel.text = "🛡️ Trang bị cường hoá"
            rightHeaderLabel.text = "💎 Đá & Bùa hỗ trợ"
            forgeButton.setTitle("🔥 CƯỜNG HOÁ NGAY", for: .normal)
            forgeButton.backgroundColor = GunnyTheme.amber

            strengthenEquips = gs.equipBag.values
                .filter { item in
                    guard let tpl = items[item.templateId] else { return false }
                    return tpl.canStrengthen && item.strengthenLevel < 15
                }
                .sorted { $0.place < $1.place }

            strengthenMaterials = gs.propBag.values
                .filter { item in
                    guard let tpl = items[item.templateId] else { return false }
                    return tpl.categoryId == 11 && (tpl.p1 == 2 || tpl.p1 == 35 || tpl.p1 == 3 || tpl.p1 == 7)
                }
                .sorted { $0.place < $1.place }

            configureStrengthenCenter()

        case .compose:
            leftHeaderLabel.text = "⚔️ Trang bị hợp thành"
            rightHeaderLabel.text = "🔮 Đá Tứ Linh & Bùa"
            forgeButton.setTitle("💎 HỢP THÀNH NGAY", for: .normal)
            forgeButton.backgroundColor = GunnyTheme.sky

            composeEquips = gs.equipBag.values
                .filter { item in
                    guard let tpl = items[item.templateId] else { return false }
                    return tpl.canCompose
                }
                .sorted { $0.place < $1.place }

            composeMaterials = gs.propBag.values
                .filter { item in
                    guard let tpl = items[item.templateId] else { return false }
                    return tpl.categoryId == 11 && (tpl.p1 == 1 || tpl.p1 == 3)
                }
                .sorted { $0.place < $1.place }

            configureComposeCenter()

        case .fusion:
            leftHeaderLabel.text = "⚗️ Đồ có thể dung luyện"
            rightHeaderLabel.text = "🔮 Dự báo kết quả"
            forgeButton.setTitle("⚗️ DUNG LUYỆN (400 Vàng)", for: .normal)
            forgeButton.backgroundColor = UIColor(red: 0.56, green: 0.30, blue: 0.85, alpha: 1.0)

            var grouped: [Int: [InventoryItem]] = [:]
            for item in gs.propBag.values {
                if let tpl = items[item.templateId], tpl.fusionType > 0 {
                    grouped[item.templateId, default: []].append(item)
                }
            }
            for item in gs.equipBag.values where item.place >= 31 {
                if let tpl = items[item.templateId], tpl.fusionType > 0 {
                    grouped[item.templateId, default: []].append(item)
                }
            }

            fusionGroups = grouped.compactMap { tid, sources in
                guard let tpl = items[tid] else { return nil }
                let sorted = sources.sorted { ($0.bagType, $0.place) < ($1.bagType, $1.place) }
                let total = sorted.reduce(0) { $0 + max(1, $1.count) }
                return FusionGroup(templateId: tid, template: tpl, sources: sorted, totalCount: total)
            }.sorted {
                if ($0.totalCount >= 4) != ($1.totalCount >= 4) {
                    return $0.totalCount >= 4
                }
                return $0.templateId < $1.templateId
            }

            configureFusionCenter()
        }

        equipTable.reloadData()
        materialTable.reloadData()
    }

    private func configureStrengthenCenter() {
        let gs = GameSession.shared
        let items = AssetManager.shared.items

        for (i, card) in slotCards.enumerated() {
            card.isHidden = false
            switch i {
            case 0...2:
                card.configure(title: "Đá \(i + 1)", item: gs.storeBag[i])
            case 3:
                card.configure(title: "Bùa May", item: gs.storeBag[4])
            default:
                card.configure(title: "Bùa Thần", item: gs.storeBag[3])
            }
        }

        let eqInForge = gs.storeBag[5]
        if let eq = eqInForge, let tpl = items[eq.templateId] {
            loadItemIcon(tpl: tpl, into: targetIconView)
            targetEquipLabel.text = "🎯 \(tpl.name) +\(eq.strengthenLevel) ➔ +\(eq.strengthenLevel + 1)"

            var stonePower = 0
            var stoneNames: [String] = []
            for sSlot in [0, 1, 2] {
                if let st = gs.storeBag[sSlot], let stTpl = items[st.templateId] {
                    stonePower += stTpl.p2 * max(1, st.count)
                    stoneNames.append("\(stTpl.name) x\(st.count)")
                }
            }

            var statusLines: [String] = []
            statusLines.append(stoneNames.isEmpty ? "Chạm Đá Cường Hoá bên phải (tối đa 3 ô)" : "Đá: " + stoneNames.joined(separator: ", "))

            var luckBonus = 0.0
            if let charm = gs.storeBag[4], let ctpl = items[charm.templateId] {
                luckBonus = ctpl.p2 > 0 ? Double(ctpl.p2) : (ctpl.name.contains("25") ? 25.0 : 15.0)
                statusLines.append("🍀 \(ctpl.name) (+\(Int(luckBonus))%)")
            }

            if gs.storeBag[3] != nil {
                statusLines.append("🛡️ Bảo vệ không rớt cấp")
            }

            detailStatusLabel.text = statusLines.joined(separator: "\n")

            let needed = max(1, AssetManager.shared.strengthenRocks[eq.strengthenLevel + 1] ?? 10)
            let basePct = min(100.0, (Double(stonePower) / Double(needed)) * 100.0)
            let totalPct = min(100.0, basePct + (stonePower > 0 ? luckBonus : 0.0))
            if luckBonus > 0 && stonePower > 0 {
                rateLabel.text = String(format: "Tỷ lệ: %.1f%% (%.1f%% + %.0f%%)", totalPct, basePct, luckBonus)
            } else {
                rateLabel.text = String(format: "Tỷ lệ: %.1f%%", totalPct)
            }
            rateLabel.textColor = totalPct >= 50 ? GunnyTheme.emerald : GunnyTheme.gold
        } else {
            targetIconView.image = nil
            targetEquipLabel.text = "Chạm Trang bị bên trái để đặt vào ô rèn"
            detailStatusLabel.text = "Hỗ trợ Đá Cường Hoá (ô 0..2), Bùa May (ô 4) & Bùa Thần (ô 3)"
            rateLabel.text = "Tỷ lệ: 0%"
            rateLabel.textColor = GunnyTheme.textMuted
        }
    }

    private func configureComposeCenter() {
        let gs = GameSession.shared
        let items = AssetManager.shared.items

        for (i, card) in slotCards.enumerated() {
            switch i {
            case 0:
                card.isHidden = false
                card.configure(title: "Trang bị", item: gs.storeBag[1])
            case 1:
                card.isHidden = false
                card.configure(title: "Đá Ép", item: gs.storeBag[2])
            case 2:
                card.isHidden = false
                card.configure(title: "Bùa May", item: gs.storeBag[0])
            default:
                card.isHidden = true
            }
        }

        guard let eq = gs.storeBag[1], let eqTpl = items[eq.templateId] else {
            targetIconView.image = nil
            targetEquipLabel.text = "Chạm Trang bị hợp thành bên trái (StoreBag[1])"
            detailStatusLabel.text = "Chọn Đá Tứ Linh (Chu Tước / Huyền Vũ / Thanh Long / Bạch Hổ)"
            rateLabel.text = "Tỷ lệ: 0%"
            rateLabel.textColor = GunnyTheme.textMuted
            return
        }

        loadItemIcon(tpl: eqTpl, into: targetIconView)
        targetEquipLabel.text = "💎 \(eqTpl.name)"

        let statLine = "Công +\(eq.attackCompose) • Thủ +\(eq.defendCompose) • Nhanh +\(eq.agilityCompose) • May +\(eq.luckCompose)"
        if let stone = gs.storeBag[2], let stTpl = items[stone.templateId] {
            let elementInfo = composeStoneInfo(stTpl)
            let currentStat: Int
            switch stTpl.p3 {
            case 1: currentStat = eq.attackCompose
            case 2: currentStat = eq.defendCompose
            case 3: currentStat = eq.agilityCompose
            case 4: currentStat = eq.luckCompose
            default: currentStat = 0
            }

            var lines = [statLine, "\(elementInfo.label) (+\(stTpl.p4))"]
            var luckBonus = 0.0
            if let charm = gs.storeBag[0], let ctpl = items[charm.templateId] {
                luckBonus = ctpl.p2 > 0 ? Double(ctpl.p2) : (ctpl.name.contains("25") ? 25.0 : 15.0)
                lines.append("🍀 \(ctpl.name) (+\(Int(luckBonus))%)")
            }
            detailStatusLabel.text = lines.joined(separator: "\n")

            if stTpl.p4 <= currentStat {
                warningLabel.isHidden = false
                warningLabel.text = "⚠️ Đá +\(stTpl.p4) ≤ chỉ số đã ép (+\(currentStat))!"
            }

            let composeRates = [80, 50, 30, 10, 5]
            let tierIdx: Int
            if stTpl.p4 >= 10 {
                tierIdx = min(4, max(0, (stTpl.p4 / 10) - 1))
            } else {
                tierIdx = min(4, max(0, stTpl.level - 1))
            }
            let baseRate = Double(composeRates[tierIdx])
            let totalRate = min(100.0, baseRate + luckBonus)
            if luckBonus > 0 {
                rateLabel.text = String(format: "Tỷ lệ: %.0f%% (%.0f%% + %.0f%%)", totalRate, baseRate, luckBonus)
            } else {
                rateLabel.text = String(format: "Tỷ lệ: %.0f%%", totalRate)
            }
            rateLabel.textColor = (stTpl.p4 > currentStat) ? GunnyTheme.emerald : GunnyTheme.crimson
        } else {
            detailStatusLabel.text = "\(statLine)\nChạm Đá Hợp Thành Tứ Linh bên phải"
            rateLabel.text = "Tỷ lệ: 0%"
            rateLabel.textColor = GunnyTheme.textMuted
        }
    }

    private func configureFusionCenter() {
        let gs = GameSession.shared
        let items = AssetManager.shared.items

        for (i, card) in slotCards.enumerated() {
            if i < 4 {
                card.isHidden = false
                card.configure(title: "Ô \(i + 1)", item: gs.storeBag[i + 1])
            } else {
                card.isHidden = true
            }
        }

        if let resItem = gs.storeBag[0] {
            fusionResultCard.isHidden = false
            fusionResultCard.configure(title: "Kết quả", item: resItem)
        }

        let filled = [1, 2, 3, 4].compactMap { gs.storeBag[$0] }
        let allFourMatch: Bool
        if filled.count == 4 {
            let tid = filled[0].templateId
            allFourMatch = filled.allSatisfy { $0.templateId == tid }
        } else {
            allFourMatch = false
        }

        if allFourMatch, let first = filled.first, let tpl = items[first.templateId] {
            loadItemIcon(tpl: tpl, into: targetIconView)
            let sig = [1, 2, 3, 4].map { slot -> String in
                let it = gs.storeBag[slot]
                return "\(it?.templateId ?? 0):\(it?.itemId ?? 0):\(it?.count ?? 0)"
            }.joined(separator: "|")

            if sig != lastPreviewSignature {
                lastPreviewSignature = sig
                GameSession.shared.requestFusionPreview()
            }

            if let topPreview = gs.latestFusionPreview.first {
                let pTpl = items[topPreview.templateId]
                targetEquipLabel.text = "⚗️ Dự báo: \(pTpl?.name ?? "#\(topPreview.templateId)")"
                if let pTpl = pTpl {
                    loadItemIcon(tpl: pTpl, into: targetIconView)
                }
                detailStatusLabel.text = "4x \(tpl.name) sẵn sàng dung luyện"
                rateLabel.text = "Tỷ lệ: \(topPreview.ratePercent)%"
                rateLabel.textColor = GunnyTheme.emerald
            } else {
                targetEquipLabel.text = "⚗️ Đang nạp dự báo dung luyện..."
                detailStatusLabel.text = "4x \(tpl.name)"
                rateLabel.text = "Chi phí: 400 Vàng"
                rateLabel.textColor = GunnyTheme.gold
            }
        } else {
            lastPreviewSignature = ""
            targetIconView.image = nil
            targetEquipLabel.text = "Chạm nhóm ≥ 4 món bên trái để đặt vào 4 ô"
            detailStatusLabel.text = "Cần đủ 4 món giống nhau (cùng templateId) để dung luyện"
            rateLabel.text = "Phí: 400 🪙 Vàng"
            rateLabel.textColor = GunnyTheme.textMuted
        }
    }

    private func composeStoneInfo(_ tpl: ItemTemplate) -> (emoji: String, label: String) {
        switch tpl.p3 {
        case 1: return ("🔥", "Chu Tước • +Công")
        case 2: return ("🛡️", "Huyền Vũ • +Thủ")
        case 3: return ("⚡", "Thanh Long • +Nhanh")
        case 4: return ("🍀", "Bạch Hổ • +May")
        default: return ("💎", "Đá Hợp Thành")
        }
    }

    private func loadItemIcon(tpl: ItemTemplate, into imageView: UIImageView) {
        let expectedId = tpl.id
        imageView.tag = expectedId
        AssetManager.shared.loadImage(relativePath: AssetManager.shared.iconPath(for: tpl)) { [weak imageView] img in
            guard let iv = imageView, iv.tag == expectedId else { return }
            iv.image = img
        }
    }

    private func showForgeResultVFX(_ event: ForgeResultEvent) {
        vfxGeneration += 1
        let gen = vfxGeneration

        let kindName: String
        switch event.kind {
        case .strengthen: kindName = "CƯỜNG HOÁ"
        case .compose: kindName = "HỢP THÀNH"
        case .fusion: kindName = "DUNG LUYỆN"
        }

        vfxIconLabel.text = event.isSuccess ? "✨🎉" : "💥"
        vfxTitleLabel.text = event.isSuccess ? "\(kindName) THÀNH CÔNG!" : "\(kindName) THẤT BẠI"
        vfxTitleLabel.textColor = event.isSuccess ? GunnyTheme.emerald : GunnyTheme.crimson
        vfxMsgLabel.text = event.message.isEmpty
            ? (event.isSuccess ? "Chúc mừng trang bị đã nâng cấp!" : "Thử lại lần sau nhé!")
            : event.message
        vfxOverlay.layer.borderColor = (event.isSuccess ? GunnyTheme.emerald : GunnyTheme.crimson).cgColor

        vfxOverlay.transform = CGAffineTransform(scaleX: 0.65, y: 0.65)
        vfxOverlay.alpha = 0
        vfxOverlay.superview?.bringSubviewToFront(vfxOverlay)

        UINotificationFeedbackGenerator().notificationOccurred(event.isSuccess ? .success : .error)

        UIView.animate(
            withDuration: 0.32,
            delay: 0,
            usingSpringWithDamping: 0.65,
            initialSpringVelocity: 0.7,
            options: [.curveEaseOut]
        ) {
            self.vfxOverlay.alpha = 1.0
            self.vfxOverlay.transform = .identity
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            guard let self = self, self.vfxGeneration == gen else { return }
            UIView.animate(withDuration: 0.30) {
                self.vfxOverlay.alpha = 0
            }
        }
    }

    // MARK: - UITableViewDataSource & Delegate

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch currentTab {
        case .strengthen:
            return tableView === equipTable ? strengthenEquips.count : strengthenMaterials.count
        case .compose:
            return tableView === equipTable ? composeEquips.count : composeMaterials.count
        case .fusion:
            return tableView === equipTable ? fusionGroups.count : GameSession.shared.latestFusionPreview.count
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ForgeCell")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "ForgeCell")
        cell.backgroundColor = .clear
        cell.textLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        cell.detailTextLabel?.font = .systemFont(ofSize: 10, weight: .medium)
        cell.selectionStyle = .default

        let items = AssetManager.shared.items

        switch currentTab {
        case .strengthen:
            if tableView === equipTable {
                let item = strengthenEquips[indexPath.row]
                let nm = items[item.templateId]?.name ?? "#\(item.templateId)"
                let loc = item.place <= 30 ? "[Đang mặc]" : "[Trong túi]"
                cell.textLabel?.textColor = .white
                cell.textLabel?.text = "\(nm) +\(item.strengthenLevel)"
                cell.detailTextLabel?.textColor = GunnyTheme.gold
                cell.detailTextLabel?.text = "\(loc) • Chạm đưa vào ô rèn"
            } else {
                let st = strengthenMaterials[indexPath.row]
                let tpl = items[st.templateId]
                let nm = tpl?.name ?? "Đá #\(st.templateId)"
                let role: String
                if tpl?.p1 == 3 {
                    role = "Bùa May Mắn (StoreBag[4])"
                } else if tpl?.p1 == 7 {
                    role = "Bùa Thần Ân (StoreBag[3])"
                } else {
                    role = "Đá Cường Hoá (StoreBag[0..2])"
                }
                cell.textLabel?.textColor = .white
                cell.textLabel?.text = "\(nm) (x\(st.count))"
                cell.detailTextLabel?.textColor = GunnyTheme.sky
                cell.detailTextLabel?.text = role
            }

        case .compose:
            if tableView === equipTable {
                let item = composeEquips[indexPath.row]
                let nm = items[item.templateId]?.name ?? "#\(item.templateId)"
                let loc = item.place <= 30 ? "[Đang mặc]" : "[Trong túi]"
                cell.textLabel?.textColor = .white
                cell.textLabel?.text = "\(nm)"
                cell.detailTextLabel?.textColor = GunnyTheme.gold
                cell.detailTextLabel?.text = "\(loc) Công+\(item.attackCompose) Thủ+\(item.defendCompose) Nhanh+\(item.agilityCompose) May+\(item.luckCompose)"
            } else {
                let st = composeMaterials[indexPath.row]
                let tpl = items[st.templateId]
                let nm = tpl?.name ?? "#\(st.templateId)"
                cell.textLabel?.textColor = .white
                cell.textLabel?.text = "\(nm) (x\(st.count))"
                if let tpl = tpl, tpl.p1 == 1 {
                    let info = composeStoneInfo(tpl)
                    cell.detailTextLabel?.textColor = GunnyTheme.sky
                    cell.detailTextLabel?.text = "\(info.emoji) \(info.label) +\(tpl.p4)"
                } else {
                    cell.detailTextLabel?.textColor = GunnyTheme.emerald
                    cell.detailTextLabel?.text = "🍀 Bùa May Mắn (StoreBag[0])"
                }
            }

        case .fusion:
            if tableView === equipTable {
                let grp = fusionGroups[indexPath.row]
                let ready = grp.totalCount >= 4
                cell.textLabel?.textColor = ready ? .white : GunnyTheme.textMuted
                cell.textLabel?.text = "\(grp.template.name) (x\(grp.totalCount))"
                cell.detailTextLabel?.textColor = ready ? GunnyTheme.emerald : GunnyTheme.crimson
                cell.detailTextLabel?.text = ready ? "✓ Đủ 4 món — chạm để đặt vào lò" : "Cần ít nhất 4 món"
            } else {
                let pv = GameSession.shared.latestFusionPreview[indexPath.row]
                let nm = items[pv.templateId]?.name ?? "Vật phẩm #\(pv.templateId)"
                let bindTxt = pv.isBind ? "Khóa" : "Không khóa"
                cell.textLabel?.textColor = GunnyTheme.gold
                cell.textLabel?.text = nm
                cell.detailTextLabel?.textColor = GunnyTheme.emerald
                cell.detailTextLabel?.text = "Tỷ lệ: \(pv.ratePercent)% • \(bindTxt)"
                cell.selectionStyle = .none
            }
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let gs = GameSession.shared
        let items = AssetManager.shared.items

        switch currentTab {
        case .strengthen:
            if tableView === equipTable {
                let item = strengthenEquips[indexPath.row]
                gs.moveGoods(fromBag: 0, fromPlace: item.place, toBag: 12, toPlace: 5, count: 1)
            } else {
                let st = strengthenMaterials[indexPath.row]
                guard let tpl = items[st.templateId] else { return }
                if tpl.p1 == 3 {
                    gs.moveGoods(fromBag: 1, fromPlace: st.place, toBag: 12, toPlace: 4, count: 1)
                } else if tpl.p1 == 7 {
                    gs.moveGoods(fromBag: 1, fromPlace: st.place, toBag: 12, toPlace: 3, count: 1)
                } else {
                    let targetSlot = [0, 1, 2].first(where: { gs.storeBag[$0] == nil || gs.storeBag[$0]?.templateId == st.templateId }) ?? 0
                    gs.moveGoods(fromBag: 1, fromPlace: st.place, toBag: 12, toPlace: targetSlot, count: 1)
                }
            }

        case .compose:
            if tableView === equipTable {
                let item = composeEquips[indexPath.row]
                gs.moveGoods(fromBag: 0, fromPlace: item.place, toBag: 12, toPlace: 1, count: 1)
            } else {
                let st = composeMaterials[indexPath.row]
                guard let tpl = items[st.templateId] else { return }
                if tpl.p1 == 3 {
                    gs.moveGoods(fromBag: 1, fromPlace: st.place, toBag: 12, toPlace: 0, count: 1)
                } else {
                    gs.moveGoods(fromBag: 1, fromPlace: st.place, toBag: 12, toPlace: 2, count: 1)
                }
            }

        case .fusion:
            guard tableView === equipTable else { return }
            let grp = fusionGroups[indexPath.row]
            guard grp.totalCount >= 4 else {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                return
            }

            let hasMismatch = [1, 2, 3, 4].contains { slot in
                if let existing = gs.storeBag[slot], existing.templateId != grp.templateId {
                    return true
                }
                return false
            }

            if hasMismatch {
                gs.clearStoreBag()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in
                    self?.fillFusionSlots(from: grp)
                }
            } else {
                fillFusionSlots(from: grp)
            }
        }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func fillFusionSlots(from group: FusionGroup) {
        let gs = GameSession.shared
        let emptySlots = [1, 2, 3, 4].filter { gs.storeBag[$0] == nil }
        guard !emptySlots.isEmpty else { return }

        var remaining = group.sources.map { (bag: $0.bagType, place: $0.place, avail: max(1, $0.count)) }
        var srcIdx = 0
        var movesSent = 0

        for targetSlot in emptySlots {
            if movesSent >= 4 { break }
            while srcIdx < remaining.count && remaining[srcIdx].avail <= 0 {
                srcIdx += 1
            }
            guard srcIdx < remaining.count else { break }
            let src = remaining[srcIdx]
            gs.moveGoods(fromBag: src.bag, fromPlace: src.place, toBag: 12, toPlace: targetSlot, count: 1)
            remaining[srcIdx].avail -= 1
            movesSent += 1
        }
    }

    // MARK: - Actions

    @objc private func tapPrimaryForgeAction() {
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        switch currentTab {
        case .strengthen:
            GameSession.shared.strengthenEquipment(useConsortiaBonus: false)
        case .compose:
            GameSession.shared.composeEquipment(useConsortiaBonus: false)
        case .fusion:
            if GameSession.shared.selfPlayer.gold < 400 {
                let alert = UIAlertController(
                    title: "Không đủ Vàng",
                    message: "Dung luyện cần 400 Vàng nhưng bạn hiện chỉ có \(GunnyTheme.formatNumber(GameSession.shared.selfPlayer.gold)) Vàng.",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "Đã hiểu", style: .default))
                present(alert, animated: true)
                return
            }
            GameSession.shared.executeFusion()
        }
    }

    @objc private func tapClearForge() {
        GunnySoundManager.shared.playButtonClick()
        lastPreviewSignature = ""
        GameSession.shared.clearStoreBag()
        reloadForgeState()
    }

    @objc private func closeTapped() {
        GunnySoundManager.shared.playBackClick()
        dismiss(animated: true)
    }
}

private final class ForgeSlotBadgeView: UIView {
    private let titleLbl = UILabel()
    private let iconView = UIImageView()
    private let countLbl = UILabel()
    private var currentTid = 0

    init(title: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = GunnyTheme.cardBg
        layer.cornerRadius = 8
        layer.borderWidth = 1.0
        layer.borderColor = UIColor(white: 1.0, alpha: 0.16).cgColor

        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 8.5, weight: .bold)
        titleLbl.textColor = GunnyTheme.textMuted
        titleLbl.textAlignment = .center

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit

        countLbl.translatesAutoresizingMaskIntoConstraints = false
        countLbl.font = .monospacedDigitSystemFont(ofSize: 9, weight: .black)
        countLbl.textColor = GunnyTheme.gold
        countLbl.backgroundColor = UIColor(white: 0.0, alpha: 0.72)
        countLbl.layer.cornerRadius = 3
        countLbl.clipsToBounds = true

        addSubview(iconView)
        addSubview(titleLbl)
        addSubview(countLbl)

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 30),
            iconView.heightAnchor.constraint(equalToConstant: 30),

            countLbl.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            countLbl.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),

            titleLbl.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            titleLbl.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            titleLbl.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, item: InventoryItem?) {
        titleLbl.text = title
        guard let item = item, let tpl = AssetManager.shared.items[item.templateId] else {
            currentTid = 0
            iconView.image = nil
            countLbl.isHidden = true
            layer.borderColor = UIColor(white: 1.0, alpha: 0.16).cgColor
            return
        }

        currentTid = tpl.id
        layer.borderColor = GunnyTheme.qualityColor(tpl.quality).withAlphaComponent(0.75).cgColor
        if item.count > 1 {
            countLbl.text = " x\(item.count) "
            countLbl.isHidden = false
        } else {
            countLbl.isHidden = true
        }
        iconView.image = nil
        AssetManager.shared.loadImage(relativePath: AssetManager.shared.iconPath(for: tpl)) { [weak self] img in
            guard let self = self, self.currentTid == tpl.id else { return }
            self.iconView.image = img
        }
    }
}
