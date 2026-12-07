import UIKit

final class ForgeViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let targetEquipLabel = UILabel()
    private let stonesStatusLabel = UILabel()
    private let rateLabel = UILabel()
    private let equipTable = UITableView(frame: .zero, style: .plain)
    private let stoneTable = UITableView(frame: .zero, style: .plain)
    private let forgeButton = GunnyTheme.makeActionButton(title: "🔥 CƯỜNG HOÁ NGAY", bg: GunnyTheme.amber, fontSize: 16)

    private var strengthenableEquips: [InventoryItem] = []
    private var strengthenStones: [InventoryItem] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.02, alpha: 0.90)
        buildUI()
        GameSession.shared.onInventoryUpdated = { [weak self] in
            self?.reloadForgeState()
        }
        reloadForgeState()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        GameSession.shared.clearStoreBag()
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "⚒ TIỆM RÈN CƯỜNG HOÁ NATIVE"
        titleLbl.font = .systemFont(ofSize: 17, weight: .black)
        titleLbl.textColor = GunnyTheme.gold

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 13)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        for t in [equipTable, stoneTable] {
            t.translatesAutoresizingMaskIntoConstraints = false
            t.backgroundColor = UIColor(white: 0.04, alpha: 0.8)
            t.layer.cornerRadius = 12
            t.separatorColor = UIColor(white: 1.0, alpha: 0.08)
            t.dataSource = self
            t.delegate = self
            t.rowHeight = 46
        }

        let centerBox = GunnyTheme.makePanel(corner: 14, borderGold: false)
        targetEquipLabel.translatesAutoresizingMaskIntoConstraints = false
        targetEquipLabel.font = .systemFont(ofSize: 14, weight: .heavy)
        targetEquipLabel.textColor = .white
        targetEquipLabel.numberOfLines = 2
        targetEquipLabel.textAlignment = .center

        stonesStatusLabel.translatesAutoresizingMaskIntoConstraints = false
        stonesStatusLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        stonesStatusLabel.textColor = GunnyTheme.sky
        stonesStatusLabel.numberOfLines = 3
        stonesStatusLabel.textAlignment = .center

        rateLabel.translatesAutoresizingMaskIntoConstraints = false
        rateLabel.font = .monospacedDigitSystemFont(ofSize: 20, weight: .black)
        rateLabel.textColor = GunnyTheme.emerald
        rateLabel.textAlignment = .center

        let clearBtn = GunnyTheme.makeActionButton(title: "🧹 Trả đồ về túi", bg: UIColor(white: 0.25, alpha: 0.9), fontSize: 12)
        clearBtn.addTarget(self, action: #selector(tapClearForge), for: .touchUpInside)

        forgeButton.addTarget(self, action: #selector(tapStrengthen), for: .touchUpInside)

        for v in [targetEquipLabel, stonesStatusLabel, rateLabel, forgeButton, clearBtn] {
            centerBox.addSubview(v)
        }

        for v in [titleLbl, closeBtn, equipTable, stoneTable, centerBox] {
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

            equipTable.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 12),
            equipTable.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 12),
            equipTable.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -12),
            equipTable.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.32),

            stoneTable.topAnchor.constraint(equalTo: equipTable.topAnchor),
            stoneTable.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),
            stoneTable.bottomAnchor.constraint(equalTo: equipTable.bottomAnchor),
            stoneTable.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.32),

            centerBox.topAnchor.constraint(equalTo: equipTable.topAnchor),
            centerBox.leadingAnchor.constraint(equalTo: equipTable.trailingAnchor, constant: 10),
            centerBox.trailingAnchor.constraint(equalTo: stoneTable.leadingAnchor, constant: -10),
            centerBox.bottomAnchor.constraint(equalTo: equipTable.bottomAnchor),

            targetEquipLabel.topAnchor.constraint(equalTo: centerBox.topAnchor, constant: 18),
            targetEquipLabel.leadingAnchor.constraint(equalTo: centerBox.leadingAnchor, constant: 8),
            targetEquipLabel.trailingAnchor.constraint(equalTo: centerBox.trailingAnchor, constant: -8),

            stonesStatusLabel.topAnchor.constraint(equalTo: targetEquipLabel.bottomAnchor, constant: 12),
            stonesStatusLabel.leadingAnchor.constraint(equalTo: targetEquipLabel.leadingAnchor),
            stonesStatusLabel.trailingAnchor.constraint(equalTo: targetEquipLabel.trailingAnchor),

            rateLabel.topAnchor.constraint(equalTo: stonesStatusLabel.bottomAnchor, constant: 14),
            rateLabel.centerXAnchor.constraint(equalTo: centerBox.centerXAnchor),

            forgeButton.bottomAnchor.constraint(equalTo: clearBtn.topAnchor, constant: -10),
            forgeButton.leadingAnchor.constraint(equalTo: centerBox.leadingAnchor, constant: 12),
            forgeButton.trailingAnchor.constraint(equalTo: centerBox.trailingAnchor, constant: -12),
            forgeButton.heightAnchor.constraint(equalToConstant: 46),

            clearBtn.bottomAnchor.constraint(equalTo: centerBox.bottomAnchor, constant: -12),
            clearBtn.centerXAnchor.constraint(equalTo: centerBox.centerXAnchor)
        ])
    }

    private func reloadForgeState() {
        let gs = GameSession.shared
        strengthenableEquips = gs.equipBag.values
            .filter { item in
                guard let tpl = AssetManager.shared.items[item.templateId] else { return false }
                return tpl.canStrengthen && item.strengthenLevel < 15
            }
            .sorted { $0.place < $1.place }

        strengthenStones = gs.propBag.values
            .filter { item in
                guard let tpl = AssetManager.shared.items[item.templateId] else { return false }
                return tpl.categoryId == 11 && tpl.p1 == 2 && tpl.p2 > 0
            }
            .sorted { $0.place < $1.place }

        equipTable.reloadData()
        stoneTable.reloadData()

        // StoreBag slot 5 = Target Item (in Gunny 3.0 StoreController: stones = 0,1,2; item = 5!)
        // Wait: let's check both StoreBag[5] and StoreBag[1] safely:
        let eqInForge = gs.storeBag[5]
        if let eq = eqInForge, let tpl = AssetManager.shared.items[eq.templateId] {
            targetEquipLabel.text = "🎯 \(tpl.name) +\(eq.strengthenLevel) ➔ +\(eq.strengthenLevel + 1)"
            var stonePower = 0
            var stoneNames: [String] = []
            for sSlot in [0, 1, 2] {
                if let st = gs.storeBag[sSlot], let stTpl = AssetManager.shared.items[st.templateId] {
                    stonePower += stTpl.p2 * max(1, st.count)
                    stoneNames.append("\(stTpl.name) x\(st.count)")
                }
            }
            stonesStatusLabel.text = stoneNames.isEmpty ? "Chạm Đá Cường Hoá bên phải để bỏ vào ô rèn (tối đa 3 ô)" : stoneNames.joined(separator: "\n")
            let needed = max(1, AssetManager.shared.strengthenRocks[eq.strengthenLevel + 1] ?? 10)
            let pct = min(100.0, (Double(stonePower) / Double(needed)) * 100.0)
            rateLabel.text = String(format: "Tỷ lệ: %.1f%%", pct)
        } else {
            targetEquipLabel.text = "Chạm Trang bị bên trái để đặt vào lò rèn"
            stonesStatusLabel.text = "Chạm Đá Cường Hoá bên phải để thêm đá"
            rateLabel.text = "Tỷ lệ: 0%"
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        tableView === equipTable ? strengthenableEquips.count : strengthenStones.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = tableView === equipTable ? "EqCell" : "StCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: id) ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        cell.backgroundColor = .clear
        cell.textLabel?.textColor = .white
        cell.textLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        cell.detailTextLabel?.textColor = GunnyTheme.gold
        cell.detailTextLabel?.font = .systemFont(ofSize: 10, weight: .medium)

        if tableView === equipTable {
            let item = strengthenableEquips[indexPath.row]
            let nm = AssetManager.shared.items[item.templateId]?.name ?? "#\(item.templateId)"
            let loc = item.place <= 30 ? "[Đang mặc]" : "[Trong túi]"
            cell.textLabel?.text = "\(nm) +\(item.strengthenLevel)"
            cell.detailTextLabel?.text = "\(loc) • Chạm để đưa vào lò"
        } else {
            let st = strengthenStones[indexPath.row]
            let nm = AssetManager.shared.items[st.templateId]?.name ?? "Đá #\(st.templateId)"
            cell.textLabel?.text = "\(nm) (x\(st.count))"
            cell.detailTextLabel?.text = "Chạm để thêm 1 viên vào lò"
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let gs = GameSession.shared
        if tableView === equipTable {
            let item = strengthenableEquips[indexPath.row]
            // StoreBag (12) slot 5 = main strengthen equipment slot in Gunny 3.0!
            gs.moveGoods(fromBag: 0, fromPlace: item.place, toBag: 12, toPlace: 5, count: 1)
        } else {
            let st = strengthenStones[indexPath.row]
            let targetSlot = [0, 1, 2].first(where: { gs.storeBag[$0] == nil || gs.storeBag[$0]?.templateId == st.templateId }) ?? 0
            gs.moveGoods(fromBag: 1, fromPlace: st.place, toBag: 12, toPlace: targetSlot, count: 1)
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @objc private func tapStrengthen() {
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        GameSession.shared.strengthenEquipment(useConsortiaBonus: false)
    }

    @objc private func tapClearForge() {
        GameSession.shared.clearStoreBag()
        reloadForgeState()
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}
