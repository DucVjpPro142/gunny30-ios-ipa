import UIKit

final class ShopViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UITextFieldDelegate {
    private struct ShopCategoryTab {
        let title: String
        let maleTabIds: [Int]
        let femaleTabIds: [Int]
        let isGiftTokenTab: Bool
    }

    private let categories: [ShopCategoryTab] = [
        ShopCategoryTab(title: "🔥 Hot & Đề cử", maleTabIds: [1, 63], femaleTabIds: [2, 64], isGiftTokenTab: false),
        ShopCategoryTab(title: "⚔️ Vũ khí", maleTabIds: [5], femaleTabIds: [6], isGiftTokenTab: false),
        ShopCategoryTab(title: "👕 Áo", maleTabIds: [7], femaleTabIds: [8], isGiftTokenTab: false),
        ShopCategoryTab(title: "🎩 Mũ", maleTabIds: [9], femaleTabIds: [10], isGiftTokenTab: false),
        ShopCategoryTab(title: "💇 Tóc", maleTabIds: [17], femaleTabIds: [18], isGiftTokenTab: false),
        ShopCategoryTab(title: "😎 Kính & Mặt", maleTabIds: [11, 21, 23], femaleTabIds: [12, 22, 24], isGiftTokenTab: false),
        ShopCategoryTab(title: "🪽 Cánh & Bộ", maleTabIds: [19, 15, 13], femaleTabIds: [20, 16, 14], isGiftTokenTab: false),
        ShopCategoryTab(title: "🧪 Đạo cụ & Rèn", maleTabIds: [25], femaleTabIds: [26], isGiftTokenTab: false),
        ShopCategoryTab(title: "🎁 Lễ Kim", maleTabIds: [29, 31, 33, 35, 37], femaleTabIds: [30, 32, 34, 36, 38], isGiftTokenTab: true)
    ]

    // Header
    private let balanceLabel = UILabel()
    private let searchField = UITextField()

    // Left Try-On Column
    private let avatarView = ChibiAvatarView()
    private let tryingLabel = UILabel()
    private let resetAvatarBtn = GunnyTheme.makeActionButton(title: "🔄 Mặc lại đồ gốc", bg: UIColor(white: 0.24, alpha: 0.92), fontSize: 11)
    private let autoDressSwitch = UISwitch()

    // Right Column
    private let tabScrollView = UIScrollView()
    private let tabStack = UIStackView()
    private var tabButtons: [UIButton] = []
    private var collectionView: UICollectionView!
    private let emptyLabel = UILabel()

    // Purchase Bar
    private let selectedNameLabel = UILabel()
    private let selectedStatsLabel = UILabel()
    private let tierStack = UIStackView()
    private var tierButtons: [UIButton] = []
    private let qtyContainer = UIView()
    private let minusBtn = GunnyTheme.makeActionButton(title: "−", bg: UIColor(white: 0.22, alpha: 0.95), fontSize: 13)
    private let qtyLabel = UILabel()
    private let plusBtn = GunnyTheme.makeActionButton(title: "+", bg: UIColor(white: 0.22, alpha: 0.95), fontSize: 13)
    private let buyButton = GunnyTheme.makeActionButton(title: "🛒 MUA NGAY", bg: GunnyTheme.emerald, fontSize: 14)

    // Local Toast
    private let toastLabel = UILabel()
    private var toastGen = 0

    // State
    private var previewPlayer = PlayerProfile()
    private var triedItemsByCategory: [Int: String] = [:]
    private var selectedCategoryIndex = 0
    private var filteredListings: [ShopItemListing] = []
    private var selectedListing: ShopItemListing?
    private var selectedTierIndex = 0
    private var purchaseQuantity = 1

    private var observers: [NSObjectProtocol] = []

    deinit {
        for obs in observers {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.02, alpha: 0.90)
        previewPlayer = GameSession.shared.selfPlayer
        buildUI()
        registerObservers()
        refreshBalanceHUD()
        avatarView.configure(with: previewPlayer)
        selectCategory(index: 0)
    }

    private func registerObservers() {
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: .gunnyPlayerUpdated, object: nil, queue: .main) { [weak self] _ in
            self?.refreshBalanceHUD()
        })
        observers.append(nc.addObserver(forName: .gunnyInventoryUpdated, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            if self.triedItemsByCategory.isEmpty {
                self.previewPlayer = GameSession.shared.selfPlayer
                self.avatarView.configure(with: self.previewPlayer)
            }
        })
        observers.append(nc.addObserver(forName: .gunnyShopPurchased, object: nil, queue: .main) { [weak self] notif in
            guard let self = self else { return }
            let msg = (notif.object as? String) ?? "✅ Giao dịch cửa hàng hoàn tất!"
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            self.showLocalToast(msg)
            self.refreshBalanceHUD()
        })
    }

    private func buildUI() {
        let safe = view.safeAreaLayoutGuide
        let panel = GunnyTheme.makePanel(corner: 18, borderGold: true)
        view.addSubview(panel)

        // Header
        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "🛒 CỬA HÀNG GUNNY 3.0"
        titleLbl.font = .systemFont(ofSize: 16, weight: .black)
        titleLbl.textColor = GunnyTheme.gold
        titleLbl.setContentHuggingPriority(.required, for: .horizontal)

        balanceLabel.translatesAutoresizingMaskIntoConstraints = false
        balanceLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        balanceLabel.textColor = .white
        balanceLabel.textAlignment = .center
        balanceLabel.adjustsFontSizeToFitWidth = true
        balanceLabel.minimumScaleFactor = 0.72

        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.backgroundColor = UIColor(white: 0.05, alpha: 0.92)
        searchField.textColor = .white
        searchField.font = .systemFont(ofSize: 12, weight: .medium)
        searchField.layer.cornerRadius = 9
        searchField.layer.borderWidth = 1.0
        searchField.layer.borderColor = UIColor(white: 1.0, alpha: 0.16).cgColor
        searchField.attributedPlaceholder = NSAttributedString(
            string: "🔍 Tìm vật phẩm...",
            attributes: [.foregroundColor: UIColor(white: 0.58, alpha: 1.0)]
        )
        searchField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        searchField.leftViewMode = .always
        searchField.clearButtonMode = .whileEditing
        searchField.returnKeyType = .search
        searchField.delegate = self
        searchField.addTarget(self, action: #selector(onSearchChanged), for: .editingChanged)

        let closeBtn = GunnyTheme.makeActionButton(title: "✕ Đóng", bg: GunnyTheme.crimson, fontSize: 12)
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 12, bottom: 7, right: 12)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeBtn.setContentHuggingPriority(.required, for: .horizontal)

        // Left Column: Live Try-On Room
        let tryOnBox = GunnyTheme.makePanel(corner: 14, borderGold: false)
        tryOnBox.backgroundColor = UIColor(white: 0.05, alpha: 0.78)

        let tryOnTitle = UILabel()
        tryOnTitle.translatesAutoresizingMaskIntoConstraints = false
        tryOnTitle.text = "🪞 PHÒNG THỬ ĐỒ"
        tryOnTitle.font = .systemFont(ofSize: 12, weight: .black)
        tryOnTitle.textColor = GunnyTheme.sky
        tryOnTitle.textAlignment = .center

        tryingLabel.translatesAutoresizingMaskIntoConstraints = false
        tryingLabel.font = .systemFont(ofSize: 10.5, weight: .medium)
        tryingLabel.textColor = GunnyTheme.textMuted
        tryingLabel.textAlignment = .center
        tryingLabel.numberOfLines = 2
        tryingLabel.text = "Chạm trang bị bên phải để ướm thử"

        resetAvatarBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        resetAvatarBtn.addTarget(self, action: #selector(tapResetAvatar), for: .touchUpInside)

        autoDressSwitch.translatesAutoresizingMaskIntoConstraints = false
        autoDressSwitch.isOn = true
        autoDressSwitch.onTintColor = GunnyTheme.emerald
        autoDressSwitch.transform = CGAffineTransform(scaleX: 0.82, y: 0.82)

        let autoDressLbl = UILabel()
        autoDressLbl.translatesAutoresizingMaskIntoConstraints = false
        autoDressLbl.text = "✨ Mặc luôn sau khi mua"
        autoDressLbl.font = .systemFont(ofSize: 11, weight: .bold)
        autoDressLbl.textColor = .white
        autoDressLbl.adjustsFontSizeToFitWidth = true
        autoDressLbl.minimumScaleFactor = 0.75

        let autoDressRow = UIStackView(arrangedSubviews: [autoDressLbl, autoDressSwitch])
        autoDressRow.translatesAutoresizingMaskIntoConstraints = false
        autoDressRow.axis = .horizontal
        autoDressRow.spacing = 4
        autoDressRow.alignment = .center

        for v in [tryOnTitle, avatarView, tryingLabel, resetAvatarBtn, autoDressRow] {
            tryOnBox.addSubview(v)
        }

        // Right Column: Tabs + Collection + Purchase Bar
        tabScrollView.translatesAutoresizingMaskIntoConstraints = false
        tabScrollView.showsHorizontalScrollIndicator = false

        tabStack.translatesAutoresizingMaskIntoConstraints = false
        tabStack.axis = .horizontal
        tabStack.spacing = 6
        tabStack.alignment = .center
        tabScrollView.addSubview(tabStack)

        for (idx, cat) in categories.enumerated() {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.tag = idx
            btn.setTitle(cat.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            btn.layer.cornerRadius = 9
            btn.layer.borderWidth = 1.0
            btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 11, bottom: 6, right: 11)
            btn.addTarget(self, action: #selector(tapCategoryTab(_:)), for: .touchUpInside)
            tabStack.addArrangedSubview(btn)
            tabButtons.append(btn)
        }

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 8
        layout.minimumLineSpacing = 8
        layout.sectionInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = UIColor(white: 0.04, alpha: 0.80)
        collectionView.layer.cornerRadius = 12
        collectionView.register(ShopItemCell.self, forCellWithReuseIdentifier: "ShopCell")
        collectionView.dataSource = self
        collectionView.delegate = self

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.text = "Không có vật phẩm phù hợp trong mục này."
        emptyLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        emptyLabel.textColor = GunnyTheme.textMuted
        emptyLabel.textAlignment = .center
        emptyLabel.isHidden = true

        // Purchase Bar
        let purchaseBar = GunnyTheme.makePanel(corner: 12, borderGold: false)
        purchaseBar.backgroundColor = UIColor(white: 0.06, alpha: 0.90)

        selectedNameLabel.translatesAutoresizingMaskIntoConstraints = false
        selectedNameLabel.font = .systemFont(ofSize: 13, weight: .heavy)
        selectedNameLabel.textColor = GunnyTheme.gold
        selectedNameLabel.text = "Chọn một món đồ ở trên để xem giá và mua"

        selectedStatsLabel.translatesAutoresizingMaskIntoConstraints = false
        selectedStatsLabel.font = .systemFont(ofSize: 11, weight: .medium)
        selectedStatsLabel.textColor = GunnyTheme.sky
        selectedStatsLabel.text = "Chạm trang bị để ướm thử trực tiếp lên nhân vật"

        tierStack.translatesAutoresizingMaskIntoConstraints = false
        tierStack.axis = .horizontal
        tierStack.spacing = 6
        tierStack.distribution = .fillProportionally

        qtyContainer.translatesAutoresizingMaskIntoConstraints = false
        minusBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
        plusBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
        minusBtn.addTarget(self, action: #selector(tapMinusQty), for: .touchUpInside)
        plusBtn.addTarget(self, action: #selector(tapPlusQty), for: .touchUpInside)

        qtyLabel.translatesAutoresizingMaskIntoConstraints = false
        qtyLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .black)
        qtyLabel.textColor = .white
        qtyLabel.textAlignment = .center
        qtyLabel.text = "1"

        qtyContainer.addSubview(minusBtn)
        qtyContainer.addSubview(qtyLabel)
        qtyContainer.addSubview(plusBtn)
        qtyContainer.isHidden = true

        buyButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
        buyButton.addTarget(self, action: #selector(tapBuyNow), for: .touchUpInside)
        buyButton.isEnabled = false
        buyButton.alpha = 0.55

        for v in [selectedNameLabel, selectedStatsLabel, tierStack, qtyContainer, buyButton] {
            purchaseBar.addSubview(v)
        }

        // Local Toast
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

        for v in [titleLbl, balanceLabel, searchField, closeBtn, tryOnBox, tabScrollView, collectionView!, emptyLabel, purchaseBar, toastLabel] {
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

            searchField.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            searchField.trailingAnchor.constraint(equalTo: closeBtn.leadingAnchor, constant: -8),
            searchField.widthAnchor.constraint(equalToConstant: 155),
            searchField.heightAnchor.constraint(equalToConstant: 30),

            balanceLabel.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            balanceLabel.leadingAnchor.constraint(equalTo: titleLbl.trailingAnchor, constant: 10),
            balanceLabel.trailingAnchor.constraint(equalTo: searchField.leadingAnchor, constant: -10),

            // Left Try-On Box (~28%)
            tryOnBox.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 10),
            tryOnBox.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 12),
            tryOnBox.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -10),
            tryOnBox.widthAnchor.constraint(equalTo: panel.widthAnchor, multiplier: 0.28),

            tryOnTitle.topAnchor.constraint(equalTo: tryOnBox.topAnchor, constant: 8),
            tryOnTitle.leadingAnchor.constraint(equalTo: tryOnBox.leadingAnchor, constant: 6),
            tryOnTitle.trailingAnchor.constraint(equalTo: tryOnBox.trailingAnchor, constant: -6),

            avatarView.topAnchor.constraint(equalTo: tryOnTitle.bottomAnchor, constant: 4),
            avatarView.centerXAnchor.constraint(equalTo: tryOnBox.centerXAnchor),
            avatarView.widthAnchor.constraint(equalTo: tryOnBox.widthAnchor, multiplier: 0.90),
            avatarView.bottomAnchor.constraint(equalTo: tryingLabel.topAnchor, constant: -4),

            tryingLabel.leadingAnchor.constraint(equalTo: tryOnBox.leadingAnchor, constant: 8),
            tryingLabel.trailingAnchor.constraint(equalTo: tryOnBox.trailingAnchor, constant: -8),
            tryingLabel.bottomAnchor.constraint(equalTo: resetAvatarBtn.topAnchor, constant: -6),

            resetAvatarBtn.centerXAnchor.constraint(equalTo: tryOnBox.centerXAnchor),
            resetAvatarBtn.bottomAnchor.constraint(equalTo: autoDressRow.topAnchor, constant: -6),

            autoDressRow.leadingAnchor.constraint(equalTo: tryOnBox.leadingAnchor, constant: 10),
            autoDressRow.trailingAnchor.constraint(equalTo: tryOnBox.trailingAnchor, constant: -6),
            autoDressRow.bottomAnchor.constraint(equalTo: tryOnBox.bottomAnchor, constant: -8),

            // Right Column
            tabScrollView.topAnchor.constraint(equalTo: tryOnBox.topAnchor),
            tabScrollView.leadingAnchor.constraint(equalTo: tryOnBox.trailingAnchor, constant: 10),
            tabScrollView.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),
            tabScrollView.heightAnchor.constraint(equalToConstant: 34),

            tabStack.topAnchor.constraint(equalTo: tabScrollView.topAnchor),
            tabStack.bottomAnchor.constraint(equalTo: tabScrollView.bottomAnchor),
            tabStack.leadingAnchor.constraint(equalTo: tabScrollView.leadingAnchor),
            tabStack.trailingAnchor.constraint(equalTo: tabScrollView.trailingAnchor),
            tabStack.heightAnchor.constraint(equalTo: tabScrollView.heightAnchor),

            collectionView.topAnchor.constraint(equalTo: tabScrollView.bottomAnchor, constant: 8),
            collectionView.leadingAnchor.constraint(equalTo: tabScrollView.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: tabScrollView.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: purchaseBar.topAnchor, constant: -8),

            emptyLabel.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: collectionView.leadingAnchor, constant: 16),
            emptyLabel.trailingAnchor.constraint(equalTo: collectionView.trailingAnchor, constant: -16),

            purchaseBar.leadingAnchor.constraint(equalTo: tabScrollView.leadingAnchor),
            purchaseBar.trailingAnchor.constraint(equalTo: tabScrollView.trailingAnchor),
            purchaseBar.bottomAnchor.constraint(equalTo: tryOnBox.bottomAnchor),
            purchaseBar.heightAnchor.constraint(equalToConstant: 82),

            selectedNameLabel.topAnchor.constraint(equalTo: purchaseBar.topAnchor, constant: 8),
            selectedNameLabel.leadingAnchor.constraint(equalTo: purchaseBar.leadingAnchor, constant: 10),
            selectedNameLabel.trailingAnchor.constraint(equalTo: buyButton.leadingAnchor, constant: -10),

            selectedStatsLabel.topAnchor.constraint(equalTo: selectedNameLabel.bottomAnchor, constant: 2),
            selectedStatsLabel.leadingAnchor.constraint(equalTo: selectedNameLabel.leadingAnchor),
            selectedStatsLabel.trailingAnchor.constraint(equalTo: selectedNameLabel.trailingAnchor),

            tierStack.topAnchor.constraint(equalTo: selectedStatsLabel.bottomAnchor, constant: 6),
            tierStack.leadingAnchor.constraint(equalTo: selectedNameLabel.leadingAnchor),
            tierStack.trailingAnchor.constraint(lessThanOrEqualTo: qtyContainer.leadingAnchor, constant: -8),
            tierStack.bottomAnchor.constraint(equalTo: purchaseBar.bottomAnchor, constant: -8),

            buyButton.trailingAnchor.constraint(equalTo: purchaseBar.trailingAnchor, constant: -10),
            buyButton.centerYAnchor.constraint(equalTo: purchaseBar.centerYAnchor),
            buyButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 118),
            buyButton.heightAnchor.constraint(equalToConstant: 44),

            qtyContainer.trailingAnchor.constraint(equalTo: buyButton.leadingAnchor, constant: -10),
            qtyContainer.centerYAnchor.constraint(equalTo: tierStack.centerYAnchor),
            qtyContainer.heightAnchor.constraint(equalToConstant: 28),

            minusBtn.leadingAnchor.constraint(equalTo: qtyContainer.leadingAnchor),
            minusBtn.centerYAnchor.constraint(equalTo: qtyContainer.centerYAnchor),
            qtyLabel.leadingAnchor.constraint(equalTo: minusBtn.trailingAnchor, constant: 6),
            qtyLabel.centerYAnchor.constraint(equalTo: qtyContainer.centerYAnchor),
            qtyLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 24),
            plusBtn.leadingAnchor.constraint(equalTo: qtyLabel.trailingAnchor, constant: 6),
            plusBtn.trailingAnchor.constraint(equalTo: qtyContainer.trailingAnchor),
            plusBtn.centerYAnchor.constraint(equalTo: qtyContainer.centerYAnchor),

            toastLabel.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
            toastLabel.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 4),
            toastLabel.widthAnchor.constraint(lessThanOrEqualTo: panel.widthAnchor, multiplier: 0.72),
            toastLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 30)
        ])
    }

    private func refreshBalanceHUD() {
        let p = GameSession.shared.selfPlayer
        balanceLabel.text = "💎 \(GunnyTheme.formatNumber(p.money))  🎁 \(GunnyTheme.formatNumber(p.giftToken))  🪙 \(GunnyTheme.formatNumber(p.gold))  🏅 \(GunnyTheme.formatNumber(p.medal))"
    }

    private func selectCategory(index: Int) {
        guard index >= 0 && index < categories.count else { return }
        selectedCategoryIndex = index
        for (idx, btn) in tabButtons.enumerated() {
            let active = idx == index
            btn.backgroundColor = active ? GunnyTheme.amber : GunnyTheme.cardBg
            btn.setTitleColor(.white, for: .normal)
            btn.layer.borderColor = (active ? GunnyTheme.gold : UIColor(white: 1.0, alpha: 0.18)).cgColor
        }
        rebuildFilteredListings()
    }

    private func rebuildFilteredListings() {
        let assets = AssetManager.shared
        let isMale = GameSession.shared.selfPlayer.sex
        let targetSex = isMale ? 1 : 2
        let cat = categories[selectedCategoryIndex]
        let tabIds = isMale ? cat.maleTabIds : cat.femaleTabIds
        let query = (searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        var seenIds = Set<Int>()
        var result: [ShopItemListing] = []

        func appendIfValid(_ listing: ShopItemListing) {
            guard !seenIds.contains(listing.id) else { return }
            guard let tpl = assets.items[listing.templateId] else { return }
            guard tpl.needSex == 0 || tpl.needSex == targetSex else { return }
            if !query.isEmpty {
                let match = tpl.name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                if !match { return }
            }
            seenIds.insert(listing.id)
            result.append(listing)
        }

        for tabId in tabIds {
            guard let shopIds = assets.shopTabs[tabId] else { continue }
            for sid in shopIds {
                if let listing = assets.shopItems[sid] {
                    appendIfValid(listing)
                }
            }
        }

        if cat.isGiftTokenTab {
            let extraGiftListings = assets.shopItems.values
                .filter { $0.tiers.contains(where: { $0.currency == .giftToken }) }
                .sorted { $0.id < $1.id }
            for listing in extraGiftListings {
                appendIfValid(listing)
            }
        }

        filteredListings = result
        emptyLabel.isHidden = !filteredListings.isEmpty
        collectionView.reloadData()

        if let cur = selectedListing, !filteredListings.contains(where: { $0.id == cur.id }) {
            selectedListing = nil
            updatePurchaseBar()
        }
    }

    private func updatePurchaseBar() {
        for b in tierButtons {
            tierStack.removeArrangedSubview(b)
            b.removeFromSuperview()
        }
        tierButtons.removeAll()

        guard let listing = selectedListing,
              let tpl = AssetManager.shared.items[listing.templateId],
              !listing.tiers.isEmpty else {
            selectedNameLabel.text = "Chọn một món đồ ở trên để xem giá và mua"
            selectedStatsLabel.text = "Chạm trang bị để ướm thử trực tiếp lên nhân vật"
            qtyContainer.isHidden = true
            buyButton.isEnabled = false
            buyButton.alpha = 0.55
            return
        }

        if selectedTierIndex >= listing.tiers.count {
            selectedTierIndex = 0
        }

        selectedNameLabel.text = tpl.name
        selectedNameLabel.textColor = GunnyTheme.qualityColor(tpl.quality)

        if tpl.attack > 0 || tpl.defence > 0 || tpl.agility > 0 || tpl.luck > 0 {
            selectedStatsLabel.text = "Công \(tpl.attack) • Thủ \(tpl.defence) • Nhanh \(tpl.agility) • May \(tpl.luck)"
        } else {
            selectedStatsLabel.text = tpl.canEquip ? "Trang bị thời trang / hỗ trợ" : "Đạo cụ tiêu hao / cường hoá"
        }

        for (idx, tier) in listing.tiers.enumerated() {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.tag = idx
            btn.setTitle("\(tier.unitDescription) • \(tier.currency.iconEmoji) \(GunnyTheme.formatNumber(tier.priceValue))", for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 10.5, weight: .bold)
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.titleLabel?.minimumScaleFactor = 0.75
            btn.layer.cornerRadius = 7
            btn.layer.borderWidth = 1.0
            btn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
            btn.addTarget(self, action: #selector(tapTierButton(_:)), for: .touchUpInside)
            tierStack.addArrangedSubview(btn)
            tierButtons.append(btn)
        }
        refreshTierSelectionAppearance()

        let canAdjustQty = (listing.buyType == 1 || !tpl.canEquip)
        qtyContainer.isHidden = !canAdjustQty
        if !canAdjustQty {
            purchaseQuantity = 1
        }
        qtyLabel.text = "\(purchaseQuantity)"

        buyButton.isEnabled = true
        buyButton.alpha = 1.0
    }

    private func refreshTierSelectionAppearance() {
        for (idx, btn) in tierButtons.enumerated() {
            let active = idx == selectedTierIndex
            btn.backgroundColor = active ? GunnyTheme.amber.withAlphaComponent(0.92) : GunnyTheme.cardBg
            btn.setTitleColor(.white, for: .normal)
            btn.layer.borderColor = (active ? GunnyTheme.gold : UIColor(white: 1.0, alpha: 0.2)).cgColor
        }
    }

    private func showLocalToast(_ text: String) {
        toastGen += 1
        let gen = toastGen
        toastLabel.text = "  \(text)  "
        panelBringToastToFront()
        UIView.animate(withDuration: 0.16) {
            self.toastLabel.alpha = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            guard let self = self, self.toastGen == gen else { return }
            UIView.animate(withDuration: 0.28) {
                self.toastLabel.alpha = 0
            }
        }
    }

    private func panelBringToastToFront() {
        toastLabel.superview?.bringSubviewToFront(toastLabel)
    }

    // MARK: - UICollectionView

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        filteredListings.count
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        CGSize(width: 104, height: 102)
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ShopCell", for: indexPath) as! ShopItemCell
        let listing = filteredListings[indexPath.item]
        let isSelected = (selectedListing?.id == listing.id)
        cell.configure(listing: listing, isSelected: isSelected)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let listing = filteredListings[indexPath.item]
        selectedListing = listing
        selectedTierIndex = 0
        purchaseQuantity = 1
        collectionView.reloadData()

        if let tpl = AssetManager.shared.items[listing.templateId] {
            let wearableCategories = [1, 2, 3, 4, 5, 6, 7, 13, 15, 17, 27, 31]
            if wearableCategories.contains(tpl.categoryId) {
                previewPlayer = AssetManager.previewProfile(base: previewPlayer, applying: tpl)
                avatarView.configure(with: previewPlayer)
                triedItemsByCategory[tpl.categoryId] = tpl.name
                let summary = triedItemsByCategory.values.prefix(3).joined(separator: ", ")
                tryingLabel.text = "Đang ướm: \(summary)"
                tryingLabel.textColor = GunnyTheme.gold
            }
        }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        updatePurchaseBar()
    }

    // MARK: - Actions

    @objc private func tapCategoryTab(_ sender: UIButton) {
        GunnySoundManager.shared.playButtonClick()
        selectCategory(index: sender.tag)
    }

    @objc private func onSearchChanged() {
        rebuildFilteredListings()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    @objc private func tapResetAvatar() {
        GunnySoundManager.shared.playButtonClick()
        previewPlayer = GameSession.shared.selfPlayer
        triedItemsByCategory.removeAll()
        tryingLabel.text = "Đang mặc: Đồ gốc"
        tryingLabel.textColor = GunnyTheme.textMuted
        avatarView.configure(with: previewPlayer)
    }

    @objc private func tapTierButton(_ sender: UIButton) {
        selectedTierIndex = sender.tag
        refreshTierSelectionAppearance()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @objc private func tapMinusQty() {
        purchaseQuantity = max(1, purchaseQuantity - 1)
        qtyLabel.text = "\(purchaseQuantity)"
    }

    @objc private func tapPlusQty() {
        purchaseQuantity = min(99, purchaseQuantity + 1)
        qtyLabel.text = "\(purchaseQuantity)"
    }

    @objc private func tapBuyNow() {
        guard let listing = selectedListing,
              selectedTierIndex < listing.tiers.count,
              let tpl = AssetManager.shared.items[listing.templateId] else {
            return
        }

        let tier = listing.tiers[selectedTierIndex]
        let qty = (listing.buyType == 1 || !tpl.canEquip) ? max(1, purchaseQuantity) : 1
        let totalCost = tier.priceValue * qty
        let p = GameSession.shared.selfPlayer

        let currentBalance: Int?
        switch tier.currency {
        case .money: currentBalance = p.money
        case .giftToken: currentBalance = p.giftToken
        case .gold: currentBalance = p.gold
        case .medal: currentBalance = p.medal
        case .offer, .other: currentBalance = nil
        }

        if let balance = currentBalance, balance < totalCost {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            let alert = UIAlertController(
                title: "Không đủ \(tier.currency.displayName)",
                message: "Món \"\(tpl.name)\" cần \(GunnyTheme.formatNumber(totalCost)) \(tier.currency.displayName) nhưng bạn hiện chỉ có \(GunnyTheme.formatNumber(balance)) \(tier.currency.displayName).",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Đã hiểu", style: .default))
            present(alert, animated: true)
            return
        }

        let slotOpt = BagEquipViewController.targetEquipSlot(forCategory: tpl.categoryId, bag: GameSession.shared.equipBag)
        let targetPlace = slotOpt ?? 0
        let dress = autoDressSwitch.isOn
            && tpl.canEquip
            && tpl.categoryId != 11
            && slotOpt != nil
            && targetPlace >= 0
            && (tpl.needSex == 0 || tpl.needSex == (p.sex ? 1 : 2))

        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        showLocalToast("⏳ Đang thanh toán...")
        GameSession.shared.buyShopGoods(
            goodsId: listing.id,
            tierType: tier.tierType,
            dress: dress,
            place: targetPlace,
            count: qty
        )
    }

    @objc private func closeTapped() {
        GunnySoundManager.shared.playBackClick()
        dismiss(animated: true)
    }
}

private final class ShopItemCell: UICollectionViewCell {
    private let iconView = UIImageView()
    private let priceBadge = UILabel()
    private let nameLabel = UILabel()
    private var currentTemplateId: Int = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = GunnyTheme.cardBg
        contentView.layer.cornerRadius = 11
        contentView.layer.borderWidth = 1.4

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        contentView.addSubview(iconView)

        priceBadge.translatesAutoresizingMaskIntoConstraints = false
        priceBadge.font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .black)
        priceBadge.textColor = GunnyTheme.gold
        priceBadge.backgroundColor = UIColor(white: 0.0, alpha: 0.78)
        priceBadge.layer.cornerRadius = 5
        priceBadge.clipsToBounds = true
        contentView.addSubview(priceBadge)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 10, weight: .bold)
        nameLabel.textColor = .white
        nameLabel.textAlignment = .center
        nameLabel.numberOfLines = 2
        contentView.addSubview(nameLabel)

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            iconView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 48),
            iconView.heightAnchor.constraint(equalToConstant: 48),

            priceBadge.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            priceBadge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),

            nameLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 4),
            nameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            nameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),
            nameLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -4)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(listing: ShopItemListing, isSelected: Bool) {
        let tpl = AssetManager.shared.items[listing.templateId]
        currentTemplateId = listing.templateId
        let qColor = GunnyTheme.qualityColor(tpl?.quality ?? 1)
        contentView.layer.borderColor = (isSelected ? GunnyTheme.gold : qColor.withAlphaComponent(0.65)).cgColor
        contentView.layer.borderWidth = isSelected ? 2.4 : 1.3
        contentView.backgroundColor = isSelected ? UIColor(red: 0.22, green: 0.26, blue: 0.40, alpha: 0.98) : GunnyTheme.cardBg

        nameLabel.text = tpl?.name ?? "#\(listing.templateId)"
        if let first = listing.tiers.first {
            priceBadge.text = " \(first.currency.iconEmoji) \(GunnyTheme.formatNumber(first.priceValue)) "
            priceBadge.isHidden = false
        } else {
            priceBadge.isHidden = true
        }

        iconView.image = nil
        if let tpl = tpl {
            let expectedTid = tpl.id
            AssetManager.shared.loadImage(relativePath: AssetManager.shared.iconPath(for: tpl)) { [weak self] img in
                guard let self = self, self.currentTemplateId == expectedTid else { return }
                self.iconView.image = img
            }
        }
    }
}
