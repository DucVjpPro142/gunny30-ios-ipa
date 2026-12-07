import UIKit

final class BagEquipViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private let avatarView = ChibiAvatarView()
    private let tabSeg = UISegmentedControl(items: ["Đang Mặc", "Kho Trang Bị", "Kho Đạo Cụ"])
    private var collectionView: UICollectionView!
    private let detailLabel = UILabel()
    private let equipActionBtn = GunnyTheme.makeActionButton(title: "✨ Mặc / Tháo", bg: GunnyTheme.emerald, fontSize: 13)

    private var displayedItems: [InventoryItem] = []
    private var selectedItem: InventoryItem?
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
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: .gunnyInventoryUpdated, object: nil, queue: .main) { [weak self] _ in
            self?.reloadBagData()
            self?.avatarView.configure(with: GameSession.shared.selfPlayer)
        })
        observers.append(nc.addObserver(forName: .gunnyPlayerUpdated, object: nil, queue: .main) { [weak self] _ in
            self?.avatarView.configure(with: GameSession.shared.selfPlayer)
        })
        reloadBagData()
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "🎒 TÚI ĐỒ & TRANG BỊ NATIVE"
        titleLbl.font = .systemFont(ofSize: 17, weight: .black)
        titleLbl.textColor = GunnyTheme.gold

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 13)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        tabSeg.translatesAutoresizingMaskIntoConstraints = false
        tabSeg.selectedSegmentIndex = 1
        tabSeg.selectedSegmentTintColor = GunnyTheme.amber
        tabSeg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .normal)
        tabSeg.addTarget(self, action: #selector(onTabChanged), for: .valueChanged)

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 8
        layout.minimumLineSpacing = 8
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = UIColor(white: 0.04, alpha: 0.75)
        collectionView.layer.cornerRadius = 12
        collectionView.register(BagItemCell.self, forCellWithReuseIdentifier: "BagCell")
        collectionView.dataSource = self
        collectionView.delegate = self

        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        detailLabel.textColor = .white
        detailLabel.numberOfLines = 4
        detailLabel.text = "Chạm vào một vật phẩm để xem chỉ số và Mặc / Tháo."

        equipActionBtn.isHidden = true
        equipActionBtn.addTarget(self, action: #selector(tapEquipOrUnequip), for: .touchUpInside)

        let shopShortcutBtn = GunnyTheme.makeActionButton(title: "🛒 Cửa Hàng", bg: UIColor(red: 0.16, green: 0.45, blue: 0.65, alpha: 1.0), fontSize: 11)
        shopShortcutBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        shopShortcutBtn.addTarget(self, action: #selector(tapOpenShop), for: .touchUpInside)

        let forgeShortcutBtn = GunnyTheme.makeActionButton(title: "⚒ Tiệm Rèn", bg: UIColor(red: 0.56, green: 0.30, blue: 0.14, alpha: 1.0), fontSize: 11)
        forgeShortcutBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        forgeShortcutBtn.addTarget(self, action: #selector(tapOpenForge), for: .touchUpInside)

        let shortcutRow = UIStackView(arrangedSubviews: [shopShortcutBtn, forgeShortcutBtn])
        shortcutRow.translatesAutoresizingMaskIntoConstraints = false
        shortcutRow.axis = .horizontal
        shortcutRow.spacing = 6
        shortcutRow.distribution = .fillEqually

        avatarView.configure(with: GameSession.shared.selfPlayer)

        let views: [UIView] = [titleLbl, closeBtn, tabSeg, avatarView, detailLabel, equipActionBtn, shortcutRow, collectionView!]
        for v in views {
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

            tabSeg.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            tabSeg.trailingAnchor.constraint(equalTo: closeBtn.leadingAnchor, constant: -12),
            tabSeg.widthAnchor.constraint(equalToConstant: 320),

            avatarView.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 12),
            avatarView.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            avatarView.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.25),
            avatarView.heightAnchor.constraint(equalTo: panel.heightAnchor, multiplier: 0.44),

            detailLabel.topAnchor.constraint(equalTo: avatarView.bottomAnchor, constant: 6),
            detailLabel.leadingAnchor.constraint(equalTo: avatarView.leadingAnchor),
            detailLabel.trailingAnchor.constraint(equalTo: avatarView.trailingAnchor),

            equipActionBtn.topAnchor.constraint(equalTo: detailLabel.bottomAnchor, constant: 6),
            equipActionBtn.centerXAnchor.constraint(equalTo: avatarView.centerXAnchor),

            shortcutRow.leadingAnchor.constraint(equalTo: avatarView.leadingAnchor),
            shortcutRow.trailingAnchor.constraint(equalTo: avatarView.trailingAnchor),
            shortcutRow.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -12),
            shortcutRow.heightAnchor.constraint(equalToConstant: 32),

            collectionView.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 14),
            collectionView.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 14),
            collectionView.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            collectionView.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -14)
        ])
    }

    @objc private func onTabChanged() {
        selectedItem = nil
        equipActionBtn.isHidden = true
        reloadBagData()
    }

    private func reloadBagData() {
        let gs = GameSession.shared
        switch tabSeg.selectedSegmentIndex {
        case 0:
            displayedItems = gs.equipBag.values.filter { $0.place <= 30 }.sorted { $0.place < $1.place }
        case 1:
            displayedItems = gs.equipBag.values.filter { $0.place >= 31 }.sorted { $0.place < $1.place }
        default:
            displayedItems = gs.propBag.values.sorted { $0.place < $1.place }
        }
        collectionView.reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        displayedItems.count
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        CGSize(width: 68, height: 74)
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "BagCell", for: indexPath) as! BagItemCell
        cell.configure(item: displayedItems[indexPath.item])
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let item = displayedItems[indexPath.item]
        selectedItem = item
        let tpl = AssetManager.shared.items[item.templateId]
        let nm = tpl?.name ?? "Vật phẩm #\(item.templateId)"
        let strTxt = item.strengthenLevel > 0 ? " +\(item.strengthenLevel)" : ""
        let atk = (tpl?.attack ?? 0) + item.attackCompose
        let def = (tpl?.defence ?? 0) + item.defendCompose
        let agi = (tpl?.agility ?? 0) + item.agilityCompose
        let luk = (tpl?.luck ?? 0) + item.luckCompose
        detailLabel.text = "\(nm)\(strTxt) (x\(item.count))\nCông \(atk) • Thủ \(def)\nNhanh \(agi) • May \(luk)"

        if item.bagType == 0 {
            equipActionBtn.isHidden = false
            equipActionBtn.setTitle(item.place <= 30 ? "⬇️ Tháo Ra Túi" : "✨ Mặc Trang Bị", for: .normal)
        } else {
            equipActionBtn.isHidden = true
        }
    }

    @objc private func tapEquipOrUnequip() {
        guard let item = selectedItem, item.bagType == 0 else { return }
        let gs = GameSession.shared
        if item.place <= 30 {
            let freeSlot = (31...120).first(where: { gs.equipBag[$0] == nil }) ?? 31
            gs.moveGoods(fromBag: 0, fromPlace: item.place, toBag: 0, toPlace: freeSlot, count: item.count)
        } else if let tpl = AssetManager.shared.items[item.templateId],
                  let targetSlot = Self.targetEquipSlot(forCategory: tpl.categoryId, bag: gs.equipBag) {
            gs.moveGoods(fromBag: 0, fromPlace: item.place, toBag: 0, toPlace: targetSlot, count: 1)
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func targetEquipSlot(forCategory cat: Int, bag: [Int: InventoryItem]) -> Int? {
        switch cat {
        case 1: return 0 // Hat
        case 2: return 1 // Glass
        case 3: return 2 // Hair
        case 4: return 3 // Eff
        case 5: return 4 // Cloth
        case 6: return 5 // Face
        case 7, 27: return 6 // Weapon
        case 8: return bag[7] == nil ? 7 : 8 // Armlet
        case 9: return bag[9] == nil ? 9 : 10 // Ring
        case 13: return 11 // Suit
        case 14: return 12 // Necklace
        case 15: return 13 // Wing
        case 17, 31: return 15 // Offhand
        default: return nil
        }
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

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

final class BagItemCell: UICollectionViewCell {
    private let iconView = UIImageView()
    private let badgeLbl = UILabel()
    private let nameLbl = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = GunnyTheme.cardBg
        contentView.layer.cornerRadius = 10
        contentView.layer.borderWidth = 1.2

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        contentView.addSubview(iconView)

        badgeLbl.translatesAutoresizingMaskIntoConstraints = false
        badgeLbl.font = .monospacedDigitSystemFont(ofSize: 10, weight: .black)
        badgeLbl.textColor = GunnyTheme.gold
        badgeLbl.backgroundColor = UIColor(white: 0, alpha: 0.72)
        badgeLbl.layer.cornerRadius = 4
        badgeLbl.clipsToBounds = true
        contentView.addSubview(badgeLbl)

        nameLbl.translatesAutoresizingMaskIntoConstraints = false
        nameLbl.font = .systemFont(ofSize: 9, weight: .semibold)
        nameLbl.textColor = .white
        nameLbl.textAlignment = .center
        contentView.addSubview(nameLbl)

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            iconView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 44),
            iconView.heightAnchor.constraint(equalToConstant: 44),

            badgeLbl.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 3),
            badgeLbl.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -3),

            nameLbl.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 2),
            nameLbl.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -2),
            nameLbl.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -3)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(item: InventoryItem) {
        let tpl = AssetManager.shared.items[item.templateId]
        contentView.layer.borderColor = GunnyTheme.qualityColor(tpl?.quality ?? 1).withAlphaComponent(0.6).cgColor
        nameLbl.text = tpl?.name ?? "#\(item.templateId)"
        if item.strengthenLevel > 0 {
            badgeLbl.text = " +\(item.strengthenLevel) "
            badgeLbl.isHidden = false
        } else if item.count > 1 {
            badgeLbl.text = " x\(item.count) "
            badgeLbl.isHidden = false
        } else {
            badgeLbl.isHidden = true
        }
        iconView.image = nil
        if let tpl = tpl {
            AssetManager.shared.loadImage(relativePath: AssetManager.shared.iconPath(for: tpl)) { [weak self] img in
                self?.iconView.image = img
            }
        }
    }
}
