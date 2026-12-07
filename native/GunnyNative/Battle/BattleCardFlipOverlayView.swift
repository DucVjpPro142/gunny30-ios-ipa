import UIKit

final class BattleCardFlipOverlayView: UIView {
    var onPickCard: ((Int) -> Void)?
    var onContinue: (() -> Void)?

    private let state: BattleSettlementState
    private var picksRemaining: Int
    private var secondsRemaining: Int = 9
    private var countdownTimer: Timer?

    private let cardPanel = UIView()
    private let resultTitleImageView = UIImageView()
    private let titleLabel = UILabel()
    private let expTitleImageView = UIImageView()
    private let expBitmapNumber = FlashBitmapNumberView(
        prefix: "gameover/asset.experience.totalexpnum_",
        suffix: ".png",
        alignment: .left,
        digitSpacing: 1
    )
    private let rewardLabel = UILabel()
    private let picksLabel = UILabel()
    private let timerBadge = UILabel()
    private let continueButton = UIButton(type: .system)

    private var cardSlots: [Int: CardSlotView] = [:]
    private var revealedIndices = Set<Int>()
    private var pendingIndices = Set<Int>()

    init(state: BattleSettlementState) {
        self.state = state
        self.picksRemaining = max(0, state.maxPicks)
        super.init(frame: .zero)
        setupUI()
        startPresentation()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        countdownTimer?.invalidate()
    }

    override func removeFromSuperview() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        super.removeFromSuperview()
    }

    private func setupUI() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = UIColor(red: 0.03, green: 0.05, blue: 0.10, alpha: 0.88)

        cardPanel.translatesAutoresizingMaskIntoConstraints = false
        cardPanel.backgroundColor = GunnyTheme.panelBg
        cardPanel.layer.cornerRadius = 18
        cardPanel.layer.borderWidth = 1.6
        cardPanel.layer.borderColor = (state.didWin ? GunnyTheme.gold : GunnyTheme.crimson).withAlphaComponent(0.75).cgColor
        addSubview(cardPanel)

        // Header: Ảnh gốc rightviewwin / rightviewlose + fallback label
        let resultImg = AssetManager.shared.swfImage(
            state.didWin ? "gameover/asset.experience.rightviewwin.png" : "gameover/asset.experience.rightviewlose.png"
        )
        resultTitleImageView.translatesAutoresizingMaskIntoConstraints = false
        resultTitleImageView.image = resultImg
        resultTitleImageView.contentMode = .scaleAspectFit
        resultTitleImageView.isHidden = (resultImg == nil)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = state.didWin ? "🏆 CHIẾN THẮNG!" : "💀 THẤT BẠI"
        titleLabel.font = .systemFont(ofSize: 20, weight: .black)
        titleLabel.textColor = state.didWin ? GunnyTheme.gold : UIColor(red: 1.0, green: 0.42, blue: 0.42, alpha: 1.0)
        titleLabel.isHidden = (resultImg != nil)

        let expTxtImg = AssetManager.shared.swfImage("gameover/asset.experience.totalexptxt.png")
        expTitleImageView.translatesAutoresizingMaskIntoConstraints = false
        expTitleImageView.image = expTxtImg
        expTitleImageView.contentMode = .scaleAspectFit
        expTitleImageView.isHidden = (expTxtImg == nil)

        expBitmapNumber.translatesAutoresizingMaskIntoConstraints = false
        expBitmapNumber.fallbackTintColor = GunnyTheme.gold
        expBitmapNumber.setValue(state.gainGP, showPlusSign: true)

        rewardLabel.translatesAutoresizingMaskIntoConstraints = false
        var offerText = ""
        if expTxtImg == nil {
            offerText = "EXP"
        }
        if state.gainOffer > 0 {
            offerText += (offerText.isEmpty ? "" : "   •   ") + "+\(GunnyTheme.formatNumber(state.gainOffer)) Công trạng"
        }
        rewardLabel.text = offerText
        rewardLabel.font = .systemFont(ofSize: 12, weight: .bold)
        rewardLabel.textColor = .white

        let expRow = UIStackView(arrangedSubviews: [expTitleImageView, expBitmapNumber, rewardLabel])
        expRow.translatesAutoresizingMaskIntoConstraints = false
        expRow.axis = .horizontal
        expRow.spacing = 6
        expRow.alignment = .center

        picksLabel.translatesAutoresizingMaskIntoConstraints = false
        picksLabel.font = .systemFont(ofSize: 12, weight: .heavy)
        picksLabel.textColor = GunnyTheme.sky
        updatePicksLabel()

        timerBadge.translatesAutoresizingMaskIntoConstraints = false
        timerBadge.backgroundColor = UIColor(red: 0.18, green: 0.12, blue: 0.04, alpha: 0.95)
        timerBadge.textColor = GunnyTheme.gold
        timerBadge.font = .monospacedDigitSystemFont(ofSize: 14, weight: .black)
        timerBadge.textAlignment = .center
        timerBadge.layer.cornerRadius = 10
        timerBadge.layer.borderWidth = 1.2
        timerBadge.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.65).cgColor
        timerBadge.clipsToBounds = true
        timerBadge.text = "\(secondsRemaining)s"

        let headerRightStack = UIStackView(arrangedSubviews: [picksLabel, timerBadge])
        headerRightStack.translatesAutoresizingMaskIntoConstraints = false
        headerRightStack.axis = .horizontal
        headerRightStack.spacing = 10
        headerRightStack.alignment = .center

        let headerCenterStack = UIStackView(arrangedSubviews: [resultTitleImageView, titleLabel, expRow])
        headerCenterStack.translatesAutoresizingMaskIntoConstraints = false
        headerCenterStack.axis = .vertical
        headerCenterStack.spacing = 4
        headerCenterStack.alignment = .leading

        cardPanel.addSubview(headerCenterStack)
        cardPanel.addSubview(headerRightStack)

        // Grid supporting 3x3 (9 cards) or 7x3 (21 cards) cleanly on landscape iPhone
        let total = state.totalCards >= 18 ? 21 : 9
        let cols = total > 9 ? 7 : 3
        let rows = 3

        let gridStack = UIStackView()
        gridStack.translatesAutoresizingMaskIntoConstraints = false
        gridStack.axis = .vertical
        gridStack.distribution = .fillEqually
        gridStack.spacing = total > 9 ? 6 : 8
        cardPanel.addSubview(gridStack)

        for r in 0..<rows {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = total > 9 ? 6 : 10
            for c in 0..<cols {
                let idx = r * cols + c
                let slot = CardSlotView(index: idx, compact: total > 9)
                slot.onTap = { [weak self] tappedIdx in
                    self?.handleTapCard(tappedIdx)
                }
                cardSlots[idx] = slot
                rowStack.addArrangedSubview(slot)
            }
            gridStack.addArrangedSubview(rowStack)
        }

        continueButton.translatesAutoresizingMaskIntoConstraints = false
        continueButton.setTitle("Tiếp Tục / Về Phòng Chờ", for: .normal)
        continueButton.setTitleColor(.white, for: .normal)
        continueButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .black)
        continueButton.backgroundColor = state.didWin ? GunnyTheme.emerald : UIColor(red: 0.24, green: 0.34, blue: 0.56, alpha: 0.96)
        continueButton.layer.cornerRadius = 12
        continueButton.layer.borderWidth = 1.4
        continueButton.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.75).cgColor
        continueButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 24, bottom: 8, right: 24)
        continueButton.addTarget(self, action: #selector(tapContinue), for: .touchUpInside)
        cardPanel.addSubview(continueButton)

        let safe = safeAreaLayoutGuide
        let maxGridWidth: CGFloat = total > 9 ? 690 : 380

        let gridWidthConstraint = gridStack.widthAnchor.constraint(lessThanOrEqualToConstant: maxGridWidth)
        let preferredGridWidth = gridStack.widthAnchor.constraint(equalTo: cardPanel.widthAnchor, constant: -28)
        preferredGridWidth.priority = .defaultHigh

        NSLayoutConstraint.activate([
            cardPanel.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            cardPanel.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            cardPanel.widthAnchor.constraint(lessThanOrEqualTo: safe.widthAnchor, constant: -20),
            cardPanel.widthAnchor.constraint(greaterThanOrEqualToConstant: total > 9 ? 540 : 350),
            cardPanel.heightAnchor.constraint(lessThanOrEqualTo: safe.heightAnchor, constant: -14),

            resultTitleImageView.heightAnchor.constraint(equalToConstant: 32),
            resultTitleImageView.widthAnchor.constraint(lessThanOrEqualToConstant: 190),

            expTitleImageView.heightAnchor.constraint(equalToConstant: 20),
            expTitleImageView.widthAnchor.constraint(lessThanOrEqualToConstant: 110),
            expBitmapNumber.heightAnchor.constraint(equalToConstant: 22),
            expBitmapNumber.widthAnchor.constraint(greaterThanOrEqualToConstant: 64),

            headerCenterStack.leadingAnchor.constraint(equalTo: cardPanel.leadingAnchor, constant: 16),
            headerCenterStack.topAnchor.constraint(equalTo: cardPanel.topAnchor, constant: 10),

            headerRightStack.trailingAnchor.constraint(equalTo: cardPanel.trailingAnchor, constant: -16),
            headerRightStack.centerYAnchor.constraint(equalTo: headerCenterStack.centerYAnchor),
            headerCenterStack.trailingAnchor.constraint(lessThanOrEqualTo: headerRightStack.leadingAnchor, constant: -10),

            timerBadge.widthAnchor.constraint(equalToConstant: 44),
            timerBadge.heightAnchor.constraint(equalToConstant: 28),

            gridStack.topAnchor.constraint(equalTo: headerCenterStack.bottomAnchor, constant: 8),
            gridStack.centerXAnchor.constraint(equalTo: cardPanel.centerXAnchor),
            gridWidthConstraint,
            preferredGridWidth,
            gridStack.leadingAnchor.constraint(greaterThanOrEqualTo: cardPanel.leadingAnchor, constant: 14),
            gridStack.trailingAnchor.constraint(lessThanOrEqualTo: cardPanel.trailingAnchor, constant: -14),
            gridStack.heightAnchor.constraint(greaterThanOrEqualToConstant: 150),

            continueButton.topAnchor.constraint(equalTo: gridStack.bottomAnchor, constant: 10),
            continueButton.centerXAnchor.constraint(equalTo: cardPanel.centerXAnchor),
            continueButton.bottomAnchor.constraint(equalTo: cardPanel.bottomAnchor, constant: -10),
            continueButton.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    private func startPresentation() {
        GunnySoundManager.shared.playGameOverSlam()
        if state.didWin {
            GunnySoundManager.shared.playVictoryFanfare()
        } else {
            GunnySoundManager.shared.playDefeatJingle()
        }

        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            self.secondsRemaining = max(0, self.secondsRemaining - 1)
            self.timerBadge.text = "\(self.secondsRemaining)s"
            if self.secondsRemaining <= 3 {
                self.timerBadge.textColor = UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1.0)
                GunnySoundManager.shared.play(id: "067")
            } else {
                GunnySoundManager.shared.play(id: "014")
            }
            if self.secondsRemaining == 0 {
                t.invalidate()
                self.autoPickIfNeeded()
            }
        }
    }

    private func updatePicksLabel() {
        picksLabel.text = "Lượt lật còn: \(max(0, picksRemaining))"
        picksLabel.textColor = picksRemaining > 0 ? GunnyTheme.gold : GunnyTheme.textMuted
    }

    private func handleTapCard(_ index: Int) {
        guard picksRemaining > 0,
              !revealedIndices.contains(index),
              !pendingIndices.contains(index) else { return }
        pendingIndices.insert(index)
        picksRemaining -= 1
        updatePicksLabel()
        cardSlots[index]?.setPendingState()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        onPickCard?(index)
    }

    private func autoPickIfNeeded() {
        while picksRemaining > 0 {
            guard let nextIdx = cardSlots.keys.sorted().first(where: { !revealedIndices.contains($0) && !pendingIndices.contains($0) }) else {
                break
            }
            handleTapCard(nextIdx)
        }
    }

    func revealFlippedCard(_ item: FlippedCardItem) {
        revealedIndices.insert(item.index)
        pendingIndices.remove(item.index)
        if item.isSelf && item.isAuto && picksRemaining > 0 {
            picksRemaining = max(0, picksRemaining - 1)
            updatePicksLabel()
        }
        GunnySoundManager.shared.playCardFlip()
        cardSlots[item.index]?.reveal(item: item, dimmed: false)
    }

    func revealRemainingCards(_ items: [FlippedCardItem]) {
        countdownTimer?.invalidate()
        countdownTimer = nil
        picksRemaining = 0
        updatePicksLabel()
        for item in items where !revealedIndices.contains(item.index) {
            revealedIndices.insert(item.index)
            pendingIndices.remove(item.index)
            cardSlots[item.index]?.reveal(item: item, dimmed: true)
        }
    }

    @objc private func tapContinue() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        GunnySoundManager.shared.playButtonClick()
        onContinue?()
    }
}

private final class CardSlotView: UIControl {
    var onTap: ((Int) -> Void)?
    private let cardIndex: Int
    private let compact: Bool

    private let backContainer = UIView()
    private let backImageView = UIImageView()
    private let backNumberLabel = UILabel()
    private let backSymbolLabel = UILabel()

    private let frontContainer = UIView()
    private let iconImageView = UIImageView()
    private let nameLabel = UILabel()
    private let countLabel = UILabel()
    private let actorLabel = UILabel()

    private var isRevealed = false

    init(index: Int, compact: Bool) {
        self.cardIndex = index
        self.compact = compact
        super.init(frame: .zero)
        setupCard()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupCard() {
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = compact ? 8 : 10
        clipsToBounds = true
        addTarget(self, action: #selector(didTap), for: .touchUpInside)

        // Mặt úp: dùng ảnh gốc gameover/asset.takeoutcard.luckycard.png
        let luckyImg = AssetManager.shared.swfImage("gameover/asset.takeoutcard.luckycard.png")
        backContainer.translatesAutoresizingMaskIntoConstraints = false
        backContainer.backgroundColor = UIColor(red: 0.11, green: 0.17, blue: 0.34, alpha: 0.96)
        backContainer.layer.cornerRadius = compact ? 8 : 10
        backContainer.layer.borderWidth = 1.4
        backContainer.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.65).cgColor
        backContainer.isUserInteractionEnabled = false
        addSubview(backContainer)

        backImageView.translatesAutoresizingMaskIntoConstraints = false
        backImageView.image = luckyImg
        backImageView.contentMode = .scaleAspectFit
        backImageView.isHidden = (luckyImg == nil)
        backContainer.addSubview(backImageView)

        backSymbolLabel.translatesAutoresizingMaskIntoConstraints = false
        backSymbolLabel.text = "✦"
        backSymbolLabel.font = .systemFont(ofSize: compact ? 18 : 24, weight: .black)
        backSymbolLabel.textColor = GunnyTheme.gold.withAlphaComponent(0.9)
        backSymbolLabel.textAlignment = .center
        backSymbolLabel.isHidden = (luckyImg != nil)
        backContainer.addSubview(backSymbolLabel)

        backNumberLabel.translatesAutoresizingMaskIntoConstraints = false
        backNumberLabel.text = "\(cardIndex + 1)"
        backNumberLabel.font = .monospacedDigitSystemFont(ofSize: compact ? 10 : 11, weight: .black)
        backNumberLabel.textColor = GunnyTheme.gold
        backNumberLabel.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        backNumberLabel.layer.cornerRadius = 6
        backNumberLabel.clipsToBounds = true
        backNumberLabel.textAlignment = .center
        backContainer.addSubview(backNumberLabel)

        // Front face
        frontContainer.translatesAutoresizingMaskIntoConstraints = false
        frontContainer.backgroundColor = GunnyTheme.cardBg
        frontContainer.layer.cornerRadius = compact ? 8 : 10
        frontContainer.layer.borderWidth = 1.4
        frontContainer.layer.borderColor = UIColor(white: 1.0, alpha: 0.35).cgColor
        frontContainer.isHidden = true
        frontContainer.isUserInteractionEnabled = false
        addSubview(frontContainer)

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFit
        frontContainer.addSubview(iconImageView)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: compact ? 8.5 : 10, weight: .bold)
        nameLabel.textColor = .white
        nameLabel.textAlignment = .center
        nameLabel.numberOfLines = 2
        nameLabel.lineBreakMode = .byTruncatingTail
        frontContainer.addSubview(nameLabel)

        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.font = .monospacedDigitSystemFont(ofSize: compact ? 9 : 10.5, weight: .heavy)
        countLabel.textColor = GunnyTheme.gold
        countLabel.textAlignment = .center
        frontContainer.addSubview(countLabel)

        actorLabel.translatesAutoresizingMaskIntoConstraints = false
        actorLabel.font = .systemFont(ofSize: compact ? 7.5 : 8.5, weight: .semibold)
        actorLabel.textColor = GunnyTheme.textMuted
        actorLabel.textAlignment = .center
        actorLabel.lineBreakMode = .byTruncatingTail
        frontContainer.addSubview(actorLabel)

        let iconSize: CGFloat = compact ? 24 : 32
        NSLayoutConstraint.activate([
            backContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            backContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            backContainer.topAnchor.constraint(equalTo: topAnchor),
            backContainer.bottomAnchor.constraint(equalTo: bottomAnchor),

            backImageView.leadingAnchor.constraint(equalTo: backContainer.leadingAnchor, constant: 2),
            backImageView.trailingAnchor.constraint(equalTo: backContainer.trailingAnchor, constant: -2),
            backImageView.topAnchor.constraint(equalTo: backContainer.topAnchor, constant: 2),
            backImageView.bottomAnchor.constraint(equalTo: backContainer.bottomAnchor, constant: -2),

            backSymbolLabel.centerXAnchor.constraint(equalTo: backContainer.centerXAnchor),
            backSymbolLabel.centerYAnchor.constraint(equalTo: backContainer.centerYAnchor, constant: -5),

            backNumberLabel.trailingAnchor.constraint(equalTo: backContainer.trailingAnchor, constant: -4),
            backNumberLabel.bottomAnchor.constraint(equalTo: backContainer.bottomAnchor, constant: -4),
            backNumberLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 18),

            frontContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            frontContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            frontContainer.topAnchor.constraint(equalTo: topAnchor),
            frontContainer.bottomAnchor.constraint(equalTo: bottomAnchor),

            iconImageView.topAnchor.constraint(equalTo: frontContainer.topAnchor, constant: compact ? 3 : 5),
            iconImageView.centerXAnchor.constraint(equalTo: frontContainer.centerXAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: iconSize),
            iconImageView.heightAnchor.constraint(equalToConstant: iconSize),

            nameLabel.topAnchor.constraint(equalTo: iconImageView.bottomAnchor, constant: 1),
            nameLabel.leadingAnchor.constraint(equalTo: frontContainer.leadingAnchor, constant: 3),
            nameLabel.trailingAnchor.constraint(equalTo: frontContainer.trailingAnchor, constant: -3),

            countLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 1),
            countLabel.leadingAnchor.constraint(equalTo: frontContainer.leadingAnchor, constant: 3),
            countLabel.trailingAnchor.constraint(equalTo: frontContainer.trailingAnchor, constant: -3),

            actorLabel.topAnchor.constraint(greaterThanOrEqualTo: countLabel.bottomAnchor, constant: 0),
            actorLabel.leadingAnchor.constraint(equalTo: frontContainer.leadingAnchor, constant: 3),
            actorLabel.trailingAnchor.constraint(equalTo: frontContainer.trailingAnchor, constant: -3),
            actorLabel.bottomAnchor.constraint(equalTo: frontContainer.bottomAnchor, constant: -2)
        ])
    }

    func setPendingState() {
        backContainer.alpha = 0.72
        backNumberLabel.text = "⏳"
    }

    func reveal(item: FlippedCardItem, dimmed: Bool) {
        guard !isRevealed else { return }
        isRevealed = true
        isUserInteractionEnabled = false

        if item.templateId <= 0 {
            iconImageView.image = UIImage(systemName: "dollarsign.circle.fill")
            iconImageView.tintColor = GunnyTheme.gold
            nameLabel.text = "🪙 Vàng"
            nameLabel.textColor = GunnyTheme.gold
            countLabel.text = item.count > 0 ? "x\(GunnyTheme.formatNumber(item.count))" : "Vàng"
        } else if let tpl = AssetManager.shared.items[item.templateId] {
            nameLabel.text = tpl.name
            nameLabel.textColor = GunnyTheme.qualityColor(tpl.quality)
            countLabel.text = "x\(max(1, item.count))"
            let iconPath = AssetManager.shared.iconPath(for: tpl)
            AssetManager.shared.loadImage(relativePath: iconPath) { [weak self] img in
                self?.iconImageView.image = img
            }
        } else {
            nameLabel.text = "Vật phẩm #\(item.templateId)"
            countLabel.text = "x\(max(1, item.count))"
        }

        if dimmed {
            actorLabel.text = "Chưa chọn"
            frontContainer.backgroundColor = GunnyTheme.cardBg
            frontContainer.layer.borderColor = UIColor(white: 1.0, alpha: 0.25).cgColor
            frontContainer.layer.borderWidth = 1.0
        } else if item.isSelf {
            actorLabel.text = "Bạn nhận"
            actorLabel.textColor = GunnyTheme.gold
            frontContainer.backgroundColor = UIColor(red: 0.32, green: 0.23, blue: 0.06, alpha: 0.96)
            frontContainer.layer.borderColor = GunnyTheme.gold.cgColor
            frontContainer.layer.borderWidth = 2.2
        } else {
            actorLabel.text = item.actorName
            frontContainer.backgroundColor = UIColor(red: 0.14, green: 0.19, blue: 0.31, alpha: 0.95)
            frontContainer.layer.borderColor = GunnyTheme.sky.withAlphaComponent(0.65).cgColor
            frontContainer.layer.borderWidth = 1.4
        }

        UIView.transition(with: self, duration: 0.34, options: [.transitionFlipFromLeft, .allowAnimatedContent]) {
            self.backContainer.isHidden = true
            self.frontContainer.isHidden = false
            self.alpha = dimmed ? 0.68 : 1.0
        }
    }

    @objc private func didTap() {
        guard !isRevealed else { return }
        onTap?(cardIndex)
    }
}
