import UIKit
import SpriteKit

final class BattleViewController: UIViewController {
    private let skView = SKView()
    private var battleScene: BattleScene!

    private let windBadge = UILabel()
    private let turnTimerLabel = UILabel()
    private let missionBannerLabel = UILabel()
    private let guideBannerBtn = UIButton(type: .system)
    private let turnFlashBanner = UILabel()
    private let angleValueLabel = UILabel()

    private let propStack = UIStackView()
    private let miniMapView = BattleMiniMapView()

    private let energyTitleLabel = UILabel()
    private let energyTrack = UIView()
    private let energyFill = UIView()
    private let energyValueLabel = UILabel()
    private var energyFillWidthConstraint: NSLayoutConstraint!

    private let powerTrack = UIView()
    private let powerFillClipView = UIView()
    private let powerFill = UIView()
    private let powerGuideTick = UIView()
    private let lastPowerMarker = UIView()
    private let lastPowerLine = UIView()
    private let lastPowerTriangleLayer = CAShapeLayer()
    private var rulerTicks: [UIView] = []
    private var rulerLabels: [UILabel] = []
    private let powerLabel = UILabel()

    private let powButton = UIButton(type: .system)
    private let fireHoldButton = UIButton(type: .custom)

    private var powerFillWidthConstraint: NSLayoutConstraint!
    private var guideTickLeadingConstraint: NSLayoutConstraint!
    private var lastPowerLeadingConstraint: NSLayoutConstraint!

    private var cardFlipOverlay: BattleCardFlipOverlayView?

    private var chargeLink: CADisplayLink?
    private var isChargingPower = false
    private var currentPower: Double = 0
    private var chargeAscending = true

    private var holdMoveTimer: Timer?
    private var countdownTimer: Timer?
    private var guidePollTimer: Timer?
    private var secondsRemaining: Int = 15
    private var playerDisplayAngle: Int = 35
    private var isPowArmed = false
    private var currentGuide = AimGuideSolution()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupSpriteKitView()
        setupTopHUD()
        setupTouchControls()
        bindBattleEvents()
        startBattleWorld()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        chargeLink?.invalidate()
        chargeLink = nil
        holdMoveTimer?.invalidate()
        holdMoveTimer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        guidePollTimer?.invalidate()
        guidePollTimer = nil
        GunnySoundManager.shared.stopPowerChargeLoop()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutPowerRulerTicks()
        updateLastPowerMarker()
    }

    private func setupSpriteKitView() {
        skView.translatesAutoresizingMaskIntoConstraints = false
        skView.preferredFramesPerSecond = 120
        skView.ignoresSiblingOrder = true
        view.addSubview(skView)
        NSLayoutConstraint.activate([
            skView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skView.topAnchor.constraint(equalTo: view.topAnchor),
            skView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        battleScene = BattleScene(size: CGSize(width: max(844, view.bounds.width), height: max(390, view.bounds.height)))
        battleScene.scaleMode = .resizeFill
        skView.presentScene(battleScene)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(onMapPan(_:)))
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(onMapPinch(_:)))
        skView.addGestureRecognizer(pan)
        skView.addGestureRecognizer(pinch)
    }

    private func setupTopHUD() {
        let safe = view.safeAreaLayoutGuide

        windBadge.translatesAutoresizingMaskIntoConstraints = false
        windBadge.backgroundColor = UIColor(white: 0.06, alpha: 0.82)
        windBadge.textColor = UIColor(red: 0.45, green: 0.90, blue: 1.0, alpha: 1.0)
        windBadge.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        windBadge.textAlignment = .center
        windBadge.layer.cornerRadius = 10
        windBadge.layer.borderWidth = 1
        windBadge.layer.borderColor = UIColor.cyan.withAlphaComponent(0.4).cgColor
        windBadge.clipsToBounds = true
        windBadge.text = "  Gió 0.0  "
        view.addSubview(windBadge)

        turnTimerLabel.translatesAutoresizingMaskIntoConstraints = false
        turnTimerLabel.backgroundColor = UIColor(red: 0.16, green: 0.11, blue: 0.04, alpha: 0.88)
        turnTimerLabel.textColor = UIColor(red: 1.0, green: 0.84, blue: 0.22, alpha: 1.0)
        turnTimerLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .heavy)
        turnTimerLabel.textAlignment = .center
        turnTimerLabel.layer.cornerRadius = 12
        turnTimerLabel.layer.borderWidth = 1.5
        turnTimerLabel.layer.borderColor = UIColor.systemYellow.withAlphaComponent(0.55).cgColor
        turnTimerLabel.clipsToBounds = true
        turnTimerLabel.text = "15s"
        view.addSubview(turnTimerLabel)

        missionBannerLabel.translatesAutoresizingMaskIntoConstraints = false
        missionBannerLabel.backgroundColor = UIColor(red: 0.14, green: 0.11, blue: 0.05, alpha: 0.82)
        missionBannerLabel.textColor = GunnyTheme.gold
        missionBannerLabel.font = .systemFont(ofSize: 11.5, weight: .bold)
        missionBannerLabel.textAlignment = .center
        missionBannerLabel.layer.cornerRadius = 8
        missionBannerLabel.layer.borderWidth = 1
        missionBannerLabel.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.35).cgColor
        missionBannerLabel.clipsToBounds = true
        missionBannerLabel.isHidden = true

        guideBannerBtn.translatesAutoresizingMaskIntoConstraints = false
        guideBannerBtn.backgroundColor = UIColor(red: 0.05, green: 0.22, blue: 0.14, alpha: 0.88)
        guideBannerBtn.setTitleColor(UIColor(red: 0.45, green: 1.0, blue: 0.68, alpha: 1.0), for: .normal)
        guideBannerBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        guideBannerBtn.layer.cornerRadius = 10
        guideBannerBtn.layer.borderWidth = 1
        guideBannerBtn.layer.borderColor = UIColor.systemGreen.withAlphaComponent(0.5).cgColor
        guideBannerBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        guideBannerBtn.isHidden = true
        guideBannerBtn.addTarget(self, action: #selector(applyAimGuideAngle), for: .touchUpInside)

        let topBannerStack = UIStackView(arrangedSubviews: [missionBannerLabel, guideBannerBtn])
        topBannerStack.translatesAutoresizingMaskIntoConstraints = false
        topBannerStack.axis = .vertical
        topBannerStack.alignment = .center
        topBannerStack.spacing = 4
        view.addSubview(topBannerStack)

        turnFlashBanner.translatesAutoresizingMaskIntoConstraints = false
        turnFlashBanner.text = "  🎯 TỚI LƯỢT BẠN!  "
        turnFlashBanner.font = .systemFont(ofSize: 20, weight: .black)
        turnFlashBanner.textColor = GunnyTheme.gold
        turnFlashBanner.backgroundColor = UIColor(red: 0.12, green: 0.08, blue: 0.02, alpha: 0.90)
        turnFlashBanner.layer.cornerRadius = 14
        turnFlashBanner.layer.borderWidth = 1.8
        turnFlashBanner.layer.borderColor = GunnyTheme.gold.cgColor
        turnFlashBanner.clipsToBounds = true
        turnFlashBanner.textAlignment = .center
        turnFlashBanner.alpha = 0
        turnFlashBanner.isUserInteractionEnabled = false
        view.addSubview(turnFlashBanner)

        let exitBtn = makePillButton(title: "🏳 Thoát", bg: UIColor(red: 0.45, green: 0.12, blue: 0.14, alpha: 0.85))
        exitBtn.addTarget(self, action: #selector(tapLeaveBattle), for: .touchUpInside)
        view.addSubview(exitBtn)

        let hostBtn = makePillButton(title: "🛠 Tool/Bot", bg: UIColor(red: 0.24, green: 0.17, blue: 0.05, alpha: 0.88))
        hostBtn.isHidden = !(GameSession.shared.endpoint?.isHostAuthorized ?? false)
        hostBtn.addTarget(self, action: #selector(tapOpenHostSheet), for: .touchUpInside)
        view.addSubview(hostBtn)

        NSLayoutConstraint.activate([
            exitBtn.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 10),
            exitBtn.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),

            hostBtn.leadingAnchor.constraint(equalTo: exitBtn.trailingAnchor, constant: 8),
            hostBtn.centerYAnchor.constraint(equalTo: exitBtn.centerYAnchor),

            windBadge.centerXAnchor.constraint(equalTo: view.centerXAnchor, constant: -42),
            windBadge.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
            windBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 110),
            windBadge.heightAnchor.constraint(equalToConstant: 32),

            turnTimerLabel.leadingAnchor.constraint(equalTo: windBadge.trailingAnchor, constant: 8),
            turnTimerLabel.centerYAnchor.constraint(equalTo: windBadge.centerYAnchor),
            turnTimerLabel.widthAnchor.constraint(equalToConstant: 56),
            turnTimerLabel.heightAnchor.constraint(equalToConstant: 32),

            missionBannerLabel.heightAnchor.constraint(equalToConstant: 22),

            topBannerStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            topBannerStack.topAnchor.constraint(equalTo: windBadge.bottomAnchor, constant: 6),

            turnFlashBanner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            turnFlashBanner.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -44),
            turnFlashBanner.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    private func setupTouchControls() {
        let safe = view.safeAreaLayoutGuide

        // Prop quick bar (top-right)
        propStack.translatesAutoresizingMaskIntoConstraints = false
        propStack.axis = .horizontal
        propStack.spacing = 5
        view.addSubview(propStack)

        let props: [(String, Int)] = [
            ("+2", 10001), ("+1", 10002), ("3 Tia", 10003),
            ("+50%", 10004), ("Băng", 10008), ("Tim", 10009)
        ]
        for (title, tid) in props {
            let b = makePillButton(title: title, bg: UIColor(white: 0.12, alpha: 0.84))
            b.tag = tid
            b.addTarget(self, action: #selector(tapCombatProp(_:)), for: .touchUpInside)
            propStack.addArrangedSubview(b)
        }

        let flyBtn = makePillButton(title: "🕊 Bay", bg: UIColor(red: 0.10, green: 0.28, blue: 0.48, alpha: 0.88))
        flyBtn.addTarget(self, action: #selector(tapFlyProp), for: .touchUpInside)
        propStack.addArrangedSubview(flyBtn)

        let depBtn = makePillButton(title: "🛡 Phụ", bg: UIColor(red: 0.14, green: 0.34, blue: 0.24, alpha: 0.88))
        depBtn.addTarget(self, action: #selector(tapDeputyWeapon), for: .touchUpInside)
        propStack.addArrangedSubview(depBtn)

        let skipBtn = makePillButton(title: "⏭ Bỏ lượt", bg: UIColor(white: 0.20, alpha: 0.85))
        skipBtn.addTarget(self, action: #selector(tapSkipTurn), for: .touchUpInside)
        propStack.addArrangedSubview(skipBtn)

        view.addSubview(miniMapView)
        miniMapView.onRequestCameraFocus = { [weak self] gunnyPt in
            self?.battleScene.focusCamera(onGunnyPoint: gunnyPt, animated: false)
        }

        // Left D-Pad + Angle cluster
        let leftBtn = makeCircleControl(title: "◀", size: 52)
        leftBtn.addTarget(self, action: #selector(holdLeftDown), for: .touchDown)
        leftBtn.addTarget(self, action: #selector(holdMoveUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let rightBtn = makeCircleControl(title: "▶", size: 52)
        rightBtn.addTarget(self, action: #selector(holdRightDown), for: .touchDown)
        rightBtn.addTarget(self, action: #selector(holdMoveUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let upBtn = makeCircleControl(title: "▲", size: 46)
        upBtn.addTarget(self, action: #selector(tapAngleUp), for: .touchDown)

        let downBtn = makeCircleControl(title: "▼", size: 46)
        downBtn.addTarget(self, action: #selector(tapAngleDown), for: .touchDown)

        angleValueLabel.translatesAutoresizingMaskIntoConstraints = false
        angleValueLabel.text = "35°"
        angleValueLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .heavy)
        angleValueLabel.textColor = .systemYellow
        angleValueLabel.textAlignment = .center

        for v in [leftBtn, rightBtn, upBtn, downBtn, angleValueLabel] {
            view.addSubview(v)
        }

        // Slim Energy Bar (THỂ LỰC) directly above Power Bar
        energyTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        energyTitleLabel.text = "THỂ LỰC"
        energyTitleLabel.font = .systemFont(ofSize: 9.5, weight: .heavy)
        energyTitleLabel.textColor = GunnyTheme.sky
        view.addSubview(energyTitleLabel)

        energyTrack.translatesAutoresizingMaskIntoConstraints = false
        energyTrack.backgroundColor = UIColor(white: 0.08, alpha: 0.88)
        energyTrack.layer.cornerRadius = 4
        energyTrack.layer.borderWidth = 1
        energyTrack.layer.borderColor = UIColor(white: 1.0, alpha: 0.22).cgColor
        energyTrack.clipsToBounds = true
        view.addSubview(energyTrack)

        energyFill.translatesAutoresizingMaskIntoConstraints = false
        energyFill.backgroundColor = UIColor(red: 0.18, green: 0.86, blue: 0.62, alpha: 0.96)
        energyTrack.addSubview(energyFill)
        energyFillWidthConstraint = energyFill.widthAnchor.constraint(equalToConstant: 120)

        energyValueLabel.translatesAutoresizingMaskIntoConstraints = false
        energyValueLabel.font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .bold)
        energyValueLabel.textColor = UIColor(white: 0.9, alpha: 0.92)
        energyValueLabel.text = "240/240"
        view.addSubview(energyValueLabel)

        // Bottom Ruler Power Bar
        powerTrack.translatesAutoresizingMaskIntoConstraints = false
        powerTrack.backgroundColor = UIColor(white: 0.08, alpha: 0.88)
        powerTrack.layer.cornerRadius = 11
        powerTrack.layer.borderWidth = 1.5
        powerTrack.layer.borderColor = UIColor(white: 1.0, alpha: 0.28).cgColor
        powerTrack.clipsToBounds = false
        view.addSubview(powerTrack)

        powerFillClipView.translatesAutoresizingMaskIntoConstraints = false
        powerFillClipView.layer.cornerRadius = 11
        powerFillClipView.clipsToBounds = true
        powerFillClipView.isUserInteractionEnabled = false
        powerTrack.addSubview(powerFillClipView)

        powerFill.translatesAutoresizingMaskIntoConstraints = false
        powerFill.backgroundColor = UIColor(red: 1.0, green: 0.52, blue: 0.12, alpha: 0.95)
        powerFillClipView.addSubview(powerFill)

        for i in 1...9 {
            let tick = UIView()
            tick.backgroundColor = UIColor(white: 1.0, alpha: 0.32)
            tick.isUserInteractionEnabled = false
            powerTrack.addSubview(tick)
            rulerTicks.append(tick)

            let lbl = UILabel()
            lbl.text = "\(i * 10)"
            lbl.font = .monospacedDigitSystemFont(ofSize: 7.5, weight: .bold)
            lbl.textColor = UIColor(white: 1.0, alpha: 0.45)
            lbl.textAlignment = .center
            lbl.isUserInteractionEnabled = false
            powerTrack.addSubview(lbl)
            rulerLabels.append(lbl)
        }

        powerGuideTick.translatesAutoresizingMaskIntoConstraints = false
        powerGuideTick.backgroundColor = .systemRed
        powerGuideTick.isHidden = true
        powerTrack.addSubview(powerGuideTick)

        lastPowerMarker.translatesAutoresizingMaskIntoConstraints = false
        lastPowerMarker.isHidden = true
        lastPowerMarker.isUserInteractionEnabled = false
        powerTrack.addSubview(lastPowerMarker)

        lastPowerLine.translatesAutoresizingMaskIntoConstraints = false
        lastPowerLine.backgroundColor = UIColor(red: 1.0, green: 0.94, blue: 0.18, alpha: 1.0)
        lastPowerMarker.addSubview(lastPowerLine)

        let triPath = UIBezierPath()
        triPath.move(to: CGPoint(x: 0, y: 0))
        triPath.addLine(to: CGPoint(x: 10, y: 0))
        triPath.addLine(to: CGPoint(x: 5, y: 6))
        triPath.close()
        lastPowerTriangleLayer.path = triPath.cgPath
        lastPowerTriangleLayer.fillColor = UIColor(red: 1.0, green: 0.94, blue: 0.18, alpha: 1.0).cgColor
        lastPowerMarker.layer.addSublayer(lastPowerTriangleLayer)

        powerLabel.translatesAutoresizingMaskIntoConstraints = false
        powerLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .heavy)
        powerLabel.textColor = .white
        powerLabel.text = "LỰC: 0"
        powerTrack.addSubview(powerLabel)

        powerFillWidthConstraint = powerFill.widthAnchor.constraint(equalToConstant: 0)
        guideTickLeadingConstraint = powerGuideTick.leadingAnchor.constraint(equalTo: powerTrack.leadingAnchor, constant: 0)
        lastPowerLeadingConstraint = lastPowerMarker.leadingAnchor.constraint(equalTo: powerTrack.leadingAnchor, constant: 0)

        // Right POW + Hold-to-Fire button
        powButton.translatesAutoresizingMaskIntoConstraints = false
        powButton.setTitle("💥 NỘ", for: .normal)
        powButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .heavy)
        powButton.setTitleColor(.white, for: .normal)
        powButton.backgroundColor = UIColor(red: 0.55, green: 0.15, blue: 0.15, alpha: 0.88)
        powButton.layer.cornerRadius = 22
        powButton.layer.borderWidth = 1.5
        powButton.layer.borderColor = UIColor.systemOrange.cgColor
        powButton.addTarget(self, action: #selector(tapPowToggle), for: .touchUpInside)
        view.addSubview(powButton)

        fireHoldButton.translatesAutoresizingMaskIntoConstraints = false
        fireHoldButton.setTitle("🔥 GIỮ\nBẮN", for: .normal)
        fireHoldButton.titleLabel?.numberOfLines = 2
        fireHoldButton.titleLabel?.textAlignment = .center
        fireHoldButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .black)
        fireHoldButton.backgroundColor = UIColor(red: 0.88, green: 0.28, blue: 0.12, alpha: 0.94)
        fireHoldButton.layer.cornerRadius = 38
        fireHoldButton.layer.borderWidth = 2.5
        fireHoldButton.layer.borderColor = UIColor(red: 1.0, green: 0.85, blue: 0.35, alpha: 1.0).cgColor
        fireHoldButton.addTarget(self, action: #selector(beginFireCharge), for: .touchDown)
        fireHoldButton.addTarget(self, action: #selector(releaseFireCharge), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        view.addSubview(fireHoldButton)

        NSLayoutConstraint.activate([
            propStack.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -10),
            propStack.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),

            miniMapView.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -10),
            miniMapView.topAnchor.constraint(equalTo: propStack.bottomAnchor, constant: 8),
            miniMapView.widthAnchor.constraint(equalToConstant: 146),
            miniMapView.heightAnchor.constraint(equalToConstant: 74),

            leftBtn.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 14),
            leftBtn.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -42),

            rightBtn.leadingAnchor.constraint(equalTo: leftBtn.trailingAnchor, constant: 54),
            rightBtn.centerYAnchor.constraint(equalTo: leftBtn.centerYAnchor),

            upBtn.centerXAnchor.constraint(equalTo: leftBtn.trailingAnchor, constant: 27),
            upBtn.bottomAnchor.constraint(equalTo: leftBtn.topAnchor, constant: -4),

            downBtn.centerXAnchor.constraint(equalTo: upBtn.centerXAnchor),
            downBtn.topAnchor.constraint(equalTo: leftBtn.bottomAnchor, constant: -10),

            angleValueLabel.centerXAnchor.constraint(equalTo: upBtn.centerXAnchor),
            angleValueLabel.centerYAnchor.constraint(equalTo: leftBtn.centerYAnchor),

            fireHoldButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            fireHoldButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -18),
            fireHoldButton.widthAnchor.constraint(equalToConstant: 76),
            fireHoldButton.heightAnchor.constraint(equalToConstant: 76),

            powButton.trailingAnchor.constraint(equalTo: fireHoldButton.leadingAnchor, constant: -12),
            powButton.centerYAnchor.constraint(equalTo: fireHoldButton.centerYAnchor),
            powButton.widthAnchor.constraint(equalToConstant: 72),
            powButton.heightAnchor.constraint(equalToConstant: 44),

            powerTrack.leadingAnchor.constraint(equalTo: rightBtn.trailingAnchor, constant: 18),
            powerTrack.trailingAnchor.constraint(equalTo: powButton.leadingAnchor, constant: -14),
            powerTrack.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -18),
            powerTrack.heightAnchor.constraint(equalToConstant: 24),

            energyTitleLabel.leadingAnchor.constraint(equalTo: powerTrack.leadingAnchor),
            energyTitleLabel.bottomAnchor.constraint(equalTo: powerTrack.topAnchor, constant: -4),

            energyValueLabel.trailingAnchor.constraint(equalTo: powerTrack.trailingAnchor),
            energyValueLabel.centerYAnchor.constraint(equalTo: energyTitleLabel.centerYAnchor),

            energyTrack.leadingAnchor.constraint(equalTo: energyTitleLabel.trailingAnchor, constant: 6),
            energyTrack.trailingAnchor.constraint(equalTo: energyValueLabel.leadingAnchor, constant: -6),
            energyTrack.centerYAnchor.constraint(equalTo: energyTitleLabel.centerYAnchor),
            energyTrack.heightAnchor.constraint(equalToConstant: 7),

            energyFill.leadingAnchor.constraint(equalTo: energyTrack.leadingAnchor),
            energyFill.topAnchor.constraint(equalTo: energyTrack.topAnchor),
            energyFill.bottomAnchor.constraint(equalTo: energyTrack.bottomAnchor),
            energyFillWidthConstraint,

            powerFillClipView.leadingAnchor.constraint(equalTo: powerTrack.leadingAnchor),
            powerFillClipView.trailingAnchor.constraint(equalTo: powerTrack.trailingAnchor),
            powerFillClipView.topAnchor.constraint(equalTo: powerTrack.topAnchor),
            powerFillClipView.bottomAnchor.constraint(equalTo: powerTrack.bottomAnchor),

            powerFill.leadingAnchor.constraint(equalTo: powerFillClipView.leadingAnchor),
            powerFill.topAnchor.constraint(equalTo: powerFillClipView.topAnchor),
            powerFill.bottomAnchor.constraint(equalTo: powerFillClipView.bottomAnchor),
            powerFillWidthConstraint,

            guideTickLeadingConstraint,
            powerGuideTick.topAnchor.constraint(equalTo: powerTrack.topAnchor),
            powerGuideTick.bottomAnchor.constraint(equalTo: powerTrack.bottomAnchor),
            powerGuideTick.widthAnchor.constraint(equalToConstant: 3.5),

            lastPowerLeadingConstraint,
            lastPowerMarker.topAnchor.constraint(equalTo: powerTrack.topAnchor, constant: -6),
            lastPowerMarker.bottomAnchor.constraint(equalTo: powerTrack.bottomAnchor),
            lastPowerMarker.widthAnchor.constraint(equalToConstant: 10),

            lastPowerLine.centerXAnchor.constraint(equalTo: lastPowerMarker.centerXAnchor),
            lastPowerLine.topAnchor.constraint(equalTo: lastPowerMarker.topAnchor, constant: 6),
            lastPowerLine.bottomAnchor.constraint(equalTo: lastPowerMarker.bottomAnchor),
            lastPowerLine.widthAnchor.constraint(equalToConstant: 2),

            powerLabel.centerXAnchor.constraint(equalTo: powerTrack.centerXAnchor),
            powerLabel.centerYAnchor.constraint(equalTo: powerTrack.centerYAnchor)
        ])
    }

    private func bindBattleEvents() {
        battleScene.onViewportChanged = { [weak self] rect, worldSize in
            self?.miniMapView.updateViewport(rect, worldSize: worldSize)
        }
        battleScene.terrain.onTerrainModified = { [weak self] in
            self?.miniMapView.updateTerrainImage(self?.battleScene.terrain.currentForeUIImage())
        }
        battleScene.onLocalEnergyChanged = { [weak self] energy, maxEnergy in
            self?.updateEnergyBar(energy: energy, maxEnergy: maxEnergy)
        }

        let gs = GameSession.shared
        gs.onBattleTurnChanged = { [weak self] turnId, wind in
            self?.handleTurnUpdate(turnId: turnId, wind: wind)
        }
        gs.onBattleLivingUpdated = { [weak self] lid in
            guard let self = self, let lv = gs.livings[lid] else { return }
            self.battleScene.upsertLiving(lv, activeTurnId: gs.currentTurnLivingId)
            self.miniMapView.updateLivings(gs.livings, activeTurnId: gs.currentTurnLivingId)
            if lv.isSelf {
                self.updateEnergyBar(energy: lv.energy, maxEnergy: lv.maxEnergy)
            }
            self.refreshPowState()
        }
        gs.onBattleBombsFired = { [weak self] shooterId, flights in
            self?.battleScene.playBombs(shooterId: shooterId, flights: flights)
            self?.miniMapView.updateLivings(gs.livings, activeTurnId: gs.currentTurnLivingId)
        }
        gs.onBattleLivingMoved = { [weak self] ev in
            self?.battleScene.handleLivingMove(ev)
            self?.miniMapView.updateLivings(gs.livings, activeTurnId: gs.currentTurnLivingId)
        }
        gs.onBattleLivingAttack = { [weak self] ev in
            self?.battleScene.handleLivingAttack(ev)
            self?.miniMapView.updateLivings(gs.livings, activeTurnId: gs.currentTurnLivingId)
        }
        gs.onBattleLivingSay = { [weak self] ev in
            self?.battleScene.handleLivingSpeech(ev)
        }
        gs.onBattlePowTriggered = { [weak self] lid in
            self?.battleScene.playPowCutInEffect(livingId: lid)
        }
        gs.onBattleMissionBanner = { [weak self] banner in
            self?.updateMissionBanner(banner)
        }
        gs.onBattleSettlement = { [weak self] state in
            self?.presentSettlementOverlay(state)
        }
        gs.onBattleCardFlipped = { [weak self] item in
            self?.cardFlipOverlay?.revealFlippedCard(item)
        }
        gs.onBattleShowRemainingCards = { [weak self] items in
            self?.cardFlipOverlay?.revealRemainingCards(items)
        }
        gs.onBattleGameOver = { [weak self] didWin, gp, _ in
            self?.showBattleResultOverlay(didWin: didWin, gainGP: gp)
        }
    }

    private func startBattleWorld() {
        let gs = GameSession.shared
        GunnySoundManager.shared.playBattleMusic()
        if let wpn = gs.equippedWeaponTemplate {
            playerDisplayAngle = max(wpn.p5, min(wpn.p6, 40))
        }
        battleScene.localGunAngle = playerDisplayAngle
        angleValueLabel.text = "\(playerDisplayAngle)°"
        battleScene.setupBattleWorld(mapId: gs.battleMapId, livings: gs.livings, activeTurnId: gs.currentTurnLivingId)
        updateMissionBanner(gs.currentMissionBanner)
        if let me = gs.selfLiving {
            updateEnergyBar(energy: me.energy, maxEnergy: me.maxEnergy)
        }
        updateLastPowerMarker()
        handleTurnUpdate(turnId: gs.currentTurnLivingId, wind: gs.battleWind)

        if gs.endpoint?.isHostAuthorized == true {
            guidePollTimer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in
                self?.pollLiveAimGuide()
            }
        }
    }

    private func handleTurnUpdate(turnId: Int, wind: Double) {
        let gs = GameSession.shared
        let arrow = wind >= 0 ? "▶" : "◀"
        windBadge.text = String(format: "  Gió %+.1f %@  ", wind, arrow)

        for (_, lv) in gs.livings {
            battleScene.upsertLiving(lv, activeTurnId: turnId)
        }
        miniMapView.updateLivings(gs.livings, activeTurnId: turnId)
        if let me = gs.selfLiving {
            updateEnergyBar(energy: me.energy, maxEnergy: me.maxEnergy)
        }
        if let active = gs.livings[turnId] {
            battleScene.focusCamera(onGunnyPoint: active.pos)
        }
        isPowArmed = false
        if isChargingPower {
            isChargingPower = false
            chargeLink?.invalidate()
            chargeLink = nil
            GunnySoundManager.shared.stopPowerChargeLoop()
            powerFillWidthConstraint.constant = 0
            powerLabel.text = "LỰC: 0"
        }
        refreshPowState()

        secondsRemaining = gs.battleTurnTimeSec
        turnTimerLabel.text = "\(secondsRemaining)s"
        turnTimerLabel.textColor = UIColor(red: 1.0, green: 0.84, blue: 0.22, alpha: 1.0)
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            self.secondsRemaining = max(0, self.secondsRemaining - 1)
            self.turnTimerLabel.text = "\(self.secondsRemaining)s"
            if self.secondsRemaining <= 4 && self.secondsRemaining > 0 {
                GunnySoundManager.shared.playCountdownTick(urgent: true)
                self.turnTimerLabel.textColor = UIColor(red: 1.0, green: 0.30, blue: 0.28, alpha: 1.0)
                UIView.animate(withDuration: 0.14, animations: {
                    self.turnTimerLabel.transform = CGAffineTransform(scaleX: 1.14, y: 1.14)
                }) { _ in
                    UIView.animate(withDuration: 0.14) {
                        self.turnTimerLabel.transform = .identity
                    }
                }
            } else if self.secondsRemaining > 4 {
                GunnySoundManager.shared.playCountdownTick(urgent: false)
                self.turnTimerLabel.textColor = UIColor(red: 1.0, green: 0.84, blue: 0.22, alpha: 1.0)
            }
        }

        let isMyTurn = (gs.selfLiving?.livingId == turnId)
        GunnySoundManager.shared.playTurnStart(isSelf: isMyTurn)
        if isMyTurn {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            showSelfTurnFlashBanner()
        }
        pollLiveAimGuide()
    }

    private func showSelfTurnFlashBanner() {
        turnFlashBanner.layer.removeAllAnimations()
        turnFlashBanner.alpha = 0
        turnFlashBanner.transform = CGAffineTransform(scaleX: 0.82, y: 0.82)
        UIView.animate(withDuration: 0.22, animations: {
            self.turnFlashBanner.alpha = 1.0
            self.turnFlashBanner.transform = .identity
        }) { _ in
            UIView.animate(withDuration: 0.35, delay: 1.05, options: [], animations: {
                self.turnFlashBanner.alpha = 0
            })
        }
    }

    private func updateMissionBanner(_ banner: MissionStageBanner?) {
        guard let banner = banner, !banner.name.isEmpty || !banner.title.isEmpty else {
            missionBannerLabel.isHidden = true
            return
        }
        let stageInfo = banner.totalSession > 0 ? " [\(banner.sessionId)/\(banner.totalSession)]" : ""
        let text = banner.title.isEmpty ? "  \(banner.name)\(stageInfo)  " : "  \(banner.name) — \(banner.title)\(stageInfo)  "
        missionBannerLabel.text = text
        missionBannerLabel.isHidden = false
    }

    private func updateEnergyBar(energy: Double, maxEnergy: Double) {
        let cap = max(1.0, maxEnergy)
        let ratio = max(0.0, min(1.0, energy / cap))
        let trackW = max(100.0, energyTrack.bounds.width)
        energyFillWidthConstraint.constant = trackW * CGFloat(ratio)
        energyFill.backgroundColor = ratio > 0.28
            ? UIColor(red: 0.18, green: 0.86, blue: 0.62, alpha: 0.96)
            : UIColor(red: 0.96, green: 0.36, blue: 0.22, alpha: 0.96)
        energyValueLabel.text = "\(Int(energy.rounded()))/\(Int(cap.rounded()))"
    }

    private func layoutPowerRulerTicks() {
        let w = powerTrack.bounds.width
        let h = powerTrack.bounds.height
        guard w > 20, h > 8 else { return }
        for idx in 0..<rulerTicks.count {
            let frac = CGFloat(idx + 1) / 10.0
            let x = w * frac
            rulerTicks[idx].frame = CGRect(x: x - 0.5, y: h - 7, width: 1.0, height: 7)
            rulerLabels[idx].frame = CGRect(x: x - 9, y: 1, width: 18, height: 9)
        }
    }

    private func updateLastPowerMarker() {
        let last = GameSession.shared.lastShotPower
        guard last > 0 else {
            lastPowerMarker.isHidden = true
            return
        }
        let trackW = max(120.0, powerTrack.bounds.width)
        let clamped = max(0.0, min(100.0, last))
        lastPowerLeadingConstraint.constant = trackW * CGFloat(clamped / 100.0) - 5.0
        lastPowerMarker.isHidden = false
    }

    private func pollLiveAimGuide() {
        guard let ep = GameSession.shared.endpoint, ep.isHostAuthorized else { return }
        GameSession.shared.api.fetchAimGuide(endpoint: ep) { [weak self] sol in
            guard let self = self else { return }
            self.currentGuide = sol
            self.battleScene.aimGuide = sol
            self.battleScene.refreshAimOverlay()
            if sol.active {
                let dirTxt = sol.direction >= 0 ? "Phải ▶" : "◀ Trái"
                self.guideBannerBtn.isHidden = false
                self.guideBannerBtn.setTitle(String(format: "🎯 %@ (%@) | Góc %d° | Lực %.1f [Chạm Áp Góc]", sol.targetName, dirTxt, sol.angle, sol.power), for: .normal)
                let trackW = max(120, self.powerTrack.bounds.width)
                self.guideTickLeadingConstraint.constant = trackW * CGFloat(sol.power / 100.0)
                self.powerGuideTick.isHidden = false
            } else {
                self.guideBannerBtn.isHidden = true
                self.powerGuideTick.isHidden = true
            }
        }
    }

    private func refreshPowState() {
        let dander = GameSession.shared.selfLiving?.dander ?? 0
        let ready = dander >= 200
        powButton.alpha = ready ? 1.0 : 0.45
        powButton.backgroundColor = isPowArmed
            ? UIColor.systemOrange
            : (ready ? UIColor(red: 0.78, green: 0.16, blue: 0.16, alpha: 0.95) : UIColor(white: 0.2, alpha: 0.7))
    }

    // MARK: - Actions

    @objc private func applyAimGuideAngle() {
        guard currentGuide.active else { return }
        GameSession.shared.sendBattleDirection(currentGuide.direction)
        playerDisplayAngle = currentGuide.angle
        battleScene.localGunAngle = playerDisplayAngle
        angleValueLabel.text = "\(playerDisplayAngle)°"
        if let me = GameSession.shared.selfLiving {
            battleScene.upsertLiving(me, activeTurnId: GameSession.shared.currentTurnLivingId)
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    @objc private func holdLeftDown() {
        GameSession.shared.sendBattleDirection(-1)
        battleScene.stepLocalWalk(direction: -1)
        holdMoveTimer?.invalidate()
        holdMoveTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            self?.battleScene.stepLocalWalk(direction: -1)
        }
    }

    @objc private func holdRightDown() {
        GameSession.shared.sendBattleDirection(1)
        battleScene.stepLocalWalk(direction: 1)
        holdMoveTimer?.invalidate()
        holdMoveTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            self?.battleScene.stepLocalWalk(direction: 1)
        }
    }

    @objc private func holdMoveUp() {
        holdMoveTimer?.invalidate()
        holdMoveTimer = nil
        battleScene.stopLocalWalk()
    }

    @objc private func tapAngleUp() {
        adjustAngle(delta: 1)
    }

    @objc private func tapAngleDown() {
        adjustAngle(delta: -1)
    }

    private func adjustAngle(delta: Int) {
        let wpn = GameSession.shared.equippedWeaponTemplate
        let minA = (wpn?.p5 ?? 15) - 10
        let maxA = (wpn?.p6 ?? 70) + 15
        playerDisplayAngle = max(minA, min(maxA, playerDisplayAngle + delta))
        battleScene.localGunAngle = playerDisplayAngle
        angleValueLabel.text = "\(playerDisplayAngle)°"
        battleScene.refreshAimOverlay()
        GunnySoundManager.shared.playAngleTick()
        UISelectionFeedbackGenerator().selectionChanged()
    }

    @objc private func beginFireCharge() {
        guard let me = GameSession.shared.selfLiving,
              me.isLiving,
              GameSession.shared.currentTurnLivingId == me.livingId else {
            return
        }
        isChargingPower = true
        currentPower = 0
        chargeAscending = true
        powerFillWidthConstraint.constant = 0
        powerLabel.text = "LỰC: 0.0"
        GunnySoundManager.shared.startPowerChargeLoop()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        chargeLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(stepPowerBar(_:)))
        link.add(to: RunLoop.main, forMode: RunLoop.Mode.common)
        chargeLink = link
    }

    @objc private func stepPowerBar(_ link: CADisplayLink) {
        guard isChargingPower else { return }
        let dt = min(0.05, link.duration)
        let speed = 44.0 // ~2.27s for 0..100 just like Gunny Flash!
        if chargeAscending {
            currentPower += speed * dt
            if currentPower >= 100.0 {
                currentPower = 100.0
                chargeAscending = false
            }
        } else {
            currentPower -= speed * dt
            if currentPower <= 0.0 {
                currentPower = 0.0
                chargeAscending = true
            }
        }
        let w = max(120, powerTrack.bounds.width)
        powerFillWidthConstraint.constant = w * CGFloat(currentPower / 100.0)
        powerLabel.text = String(format: "LỰC: %.1f", currentPower)
    }

    @objc private func releaseFireCharge() {
        guard isChargingPower else { return }
        isChargingPower = false
        chargeLink?.invalidate()
        chargeLink = nil
        GunnySoundManager.shared.stopPowerChargeLoop()
        GunnySoundManager.shared.playFireRelease()

        GameSession.shared.lastShotPower = currentPower
        updateLastPowerMarker()

        guard let me = GameSession.shared.selfLiving else { return }
        let force = max(40, min(2000, Int((currentPower * 20.0).rounded())))

        // ConvertGunny player elevation angle + facing direction into server shoot angle
        let serverAngle: Int
        if me.direction >= 0 {
            serverAngle = -playerDisplayAngle
        } else {
            serverAngle = 180 + playerDisplayAngle
        }

        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        GameSession.shared.sendBattleFire(
            x: Int(me.pos.x),
            y: Int(me.pos.y),
            force: force,
            angle: serverAngle
        )
    }

    @objc private func tapPowToggle() {
        guard let me = GameSession.shared.selfLiving, me.dander >= 200 else { return }
        isPowArmed.toggle()
        if isPowArmed {
            GunnySoundManager.shared.playPropUse()
            GameSession.shared.sendBattlePowStunt()
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        }
        refreshPowState()
    }

    @objc private func tapCombatProp(_ sender: UIButton) {
        GunnySoundManager.shared.playPropUse()
        GameSession.shared.sendBattleCombatProp(templateId: sender.tag)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @objc private func tapFlyProp() {
        GunnySoundManager.shared.playPropUse()
        GameSession.shared.sendBattleAirplane()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    @objc private func tapDeputyWeapon() {
        GunnySoundManager.shared.playPropUse()
        GameSession.shared.sendBattleDeputyWeapon()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    @objc private func tapSkipTurn() {
        GameSession.shared.sendBattleSkipTurn()
    }

    @objc private func tapOpenHostSheet() {
        let vc = HostBotPanelViewController()
        present(vc, animated: true)
    }

    @objc private func tapLeaveBattle() {
        GameSession.shared.leaveRoom()
    }

    @objc private func onMapPan(_ gr: UIPanGestureRecognizer) {
        let d = gr.translation(in: skView)
        gr.setTranslation(.zero, in: skView)
        battleScene.panCamera(deltaView: d)
    }

    @objc private func onMapPinch(_ gr: UIPinchGestureRecognizer) {
        battleScene.zoomCamera(scaleFactor: gr.scale)
        gr.scale = 1.0
    }

    private func showBattleResultOverlay(didWin: Bool, gainGP: Int) {
        guard cardFlipOverlay == nil else { return }
        let fallbackState = BattleSettlementState(
            didWin: didWin,
            gainGP: gainGP,
            gainOffer: 0,
            totalCards: 9,
            maxPicks: 1,
            isBossStageCard: false,
            hasNextMissionStage: false
        )
        presentSettlementOverlay(fallbackState)
    }

    private func presentSettlementOverlay(_ state: BattleSettlementState) {
        guard cardFlipOverlay == nil else { return }
        isChargingPower = false
        chargeLink?.invalidate()
        chargeLink = nil
        holdMoveTimer?.invalidate()
        holdMoveTimer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        GunnySoundManager.shared.stopPowerChargeLoop()

        let overlay = BattleCardFlipOverlayView(state: state)
        overlay.alpha = 0
        overlay.onPickCard = { idx in
            GameSession.shared.sendTakeCard(index: idx, isBossStageCard: state.isBossStageCard)
        }
        overlay.onContinue = { [weak self] in
            self?.dismissSettlementAndAdvance()
        }
        view.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        cardFlipOverlay = overlay
        UIView.animate(withDuration: 0.24) {
            overlay.alpha = 1.0
        }
    }

    private func dismissSettlementAndAdvance() {
        cardFlipOverlay?.removeFromSuperview()
        cardFlipOverlay = nil
        GameSession.shared.advanceOrExitAfterSettlement()
    }

    private func makePillButton(title: String, bg: UIColor) -> UIButton {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        b.backgroundColor = bg
        b.layer.cornerRadius = 9
        b.layer.borderWidth = 1
        b.layer.borderColor = UIColor(white: 1.0, alpha: 0.22).cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
        return b
    }

    private func makeCircleControl(title: String, size: CGFloat) -> UIButton {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 18, weight: .black)
        b.backgroundColor = UIColor(white: 0.10, alpha: 0.82)
        b.layer.cornerRadius = size * 0.5
        b.layer.borderWidth = 1.5
        b.layer.borderColor = UIColor(red: 1.0, green: 0.82, blue: 0.28, alpha: 0.55).cgColor
        NSLayoutConstraint.activate([
            b.widthAnchor.constraint(equalToConstant: size),
            b.heightAnchor.constraint(equalToConstant: size)
        ])
        return b
    }
}
