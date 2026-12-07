import UIKit
import SpriteKit

final class BattleViewController: UIViewController {
    private let skView = SKView()
    private var battleScene: BattleScene!

    private let windBadge = UILabel()
    private let turnTimerLabel = UILabel()
    private let guideBannerBtn = UIButton(type: .system)
    private let angleValueLabel = UILabel()

    private let powerTrack = UIView()
    private let powerFill = UIView()
    private let powerGuideTick = UIView()
    private let powerLabel = UILabel()

    private let powButton = UIButton(type: .system)
    private let fireHoldButton = UIButton(type: .custom)

    private var powerFillWidthConstraint: NSLayoutConstraint!
    private var guideTickLeadingConstraint: NSLayoutConstraint!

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
        holdMoveTimer?.invalidate()
        countdownTimer?.invalidate()
        guidePollTimer?.invalidate()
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
        view.addSubview(guideBannerBtn)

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

            guideBannerBtn.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            guideBannerBtn.topAnchor.constraint(equalTo: windBadge.bottomAnchor, constant: 6)
        ])
    }

    private func setupTouchControls() {
        let safe = view.safeAreaLayoutGuide

        // Prop quick bar (top-right)
        let propStack = UIStackView()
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

        // Bottom Power Bar
        powerTrack.translatesAutoresizingMaskIntoConstraints = false
        powerTrack.backgroundColor = UIColor(white: 0.08, alpha: 0.88)
        powerTrack.layer.cornerRadius = 11
        powerTrack.layer.borderWidth = 1.5
        powerTrack.layer.borderColor = UIColor(white: 1.0, alpha: 0.28).cgColor
        powerTrack.clipsToBounds = true
        view.addSubview(powerTrack)

        powerFill.translatesAutoresizingMaskIntoConstraints = false
        powerFill.backgroundColor = UIColor(red: 1.0, green: 0.52, blue: 0.12, alpha: 0.95)
        powerTrack.addSubview(powerFill)

        powerGuideTick.translatesAutoresizingMaskIntoConstraints = false
        powerGuideTick.backgroundColor = .systemRed
        powerGuideTick.isHidden = true
        powerTrack.addSubview(powerGuideTick)

        powerLabel.translatesAutoresizingMaskIntoConstraints = false
        powerLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .heavy)
        powerLabel.textColor = .white
        powerLabel.text = "LỰC: 0"
        powerTrack.addSubview(powerLabel)

        powerFillWidthConstraint = powerFill.widthAnchor.constraint(equalToConstant: 0)
        guideTickLeadingConstraint = powerGuideTick.leadingAnchor.constraint(equalTo: powerTrack.leadingAnchor, constant: 0)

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

            powerFill.leadingAnchor.constraint(equalTo: powerTrack.leadingAnchor),
            powerFill.topAnchor.constraint(equalTo: powerTrack.topAnchor),
            powerFill.bottomAnchor.constraint(equalTo: powerTrack.bottomAnchor),
            powerFillWidthConstraint,

            guideTickLeadingConstraint,
            powerGuideTick.topAnchor.constraint(equalTo: powerTrack.topAnchor),
            powerGuideTick.bottomAnchor.constraint(equalTo: powerTrack.bottomAnchor),
            powerGuideTick.widthAnchor.constraint(equalToConstant: 3.5),

            powerLabel.centerXAnchor.constraint(equalTo: powerTrack.centerXAnchor),
            powerLabel.centerYAnchor.constraint(equalTo: powerTrack.centerYAnchor)
        ])
    }

    private func bindBattleEvents() {
        let gs = GameSession.shared
        gs.onBattleTurnChanged = { [weak self] turnId, wind in
            self?.handleTurnUpdate(turnId: turnId, wind: wind)
        }
        gs.onBattleLivingUpdated = { [weak self] lid in
            guard let self = self, let lv = gs.livings[lid] else { return }
            self.battleScene.upsertLiving(lv, activeTurnId: gs.currentTurnLivingId)
            self.refreshPowState()
        }
        gs.onBattleBombsFired = { [weak self] shooterId, flights in
            self?.battleScene.playBombs(shooterId: shooterId, flights: flights)
        }
        gs.onBattleGameOver = { [weak self] didWin, gp, _ in
            self?.showBattleResultOverlay(didWin: didWin, gainGP: gp)
        }
    }

    private func startBattleWorld() {
        let gs = GameSession.shared
        if let wpn = gs.equippedWeaponTemplate {
            playerDisplayAngle = max(wpn.p5, min(wpn.p6, 40))
        }
        battleScene.localGunAngle = playerDisplayAngle
        angleValueLabel.text = "\(playerDisplayAngle)°"
        battleScene.setupBattleWorld(mapId: gs.battleMapId, livings: gs.livings, activeTurnId: gs.currentTurnLivingId)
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
        if let active = gs.livings[turnId] {
            battleScene.focusCamera(onGunnyPoint: active.pos)
        }
        isPowArmed = false
        refreshPowState()

        secondsRemaining = gs.battleTurnTimeSec
        turnTimerLabel.text = "\(secondsRemaining)s"
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            self.secondsRemaining = max(0, self.secondsRemaining - 1)
            self.turnTimerLabel.text = "\(self.secondsRemaining)s"
        }

        let isMyTurn = (gs.selfLiving?.livingId == turnId)
        if isMyTurn {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        pollLiveAimGuide()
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
            GameSession.shared.sendBattlePowStunt()
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        }
        refreshPowState()
    }

    @objc private func tapCombatProp(_ sender: UIButton) {
        GameSession.shared.sendBattleCombatProp(templateId: sender.tag)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @objc private func tapFlyProp() {
        GameSession.shared.sendBattleAirplane()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    @objc private func tapDeputyWeapon() {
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
        let alert = UIAlertController(
            title: didWin ? "🏆 CHIẾN THẮNG!" : "💀 KẾT THÚC TRẬN ĐẤU",
            message: "Kinh nghiệm nhận được: +\(gainGP) EXP\nĐã tự động lật thẻ bài thưởng cuối trận!",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Về Phòng Chờ", style: .default) { _ in
            GameSession.shared.returnFromBattleToRoom()
        })
        present(alert, animated: true)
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
