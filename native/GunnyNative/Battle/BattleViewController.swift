import UIKit
import SpriteKit

final class BattleViewController: UIViewController {
    private let skView = SKView()
    private var battleScene: BattleScene!
    private let hudStage = FlashStageContainerView()

    // Top-Center Wind Vane
    private let windVaneContainer = UIView()
    private let windValueLabel = UILabel()
    private let windDirArrowLabel = UILabel()
    private let prevWindLabel = UILabel()
    private var lastWindTurnId: Int = -1
    private var currentWindValue: Double = 0
    private var previousWindValue: Double?

    // Top-Left Party Strip & Countdown
    private let turnTimerLabel = UILabel()
    private let partyStripStack = UIStackView()

    // Top-Right Minimap & Skip/Exit
    private let miniMapView = BattleMiniMapView()
    private var skipButton: FlashSpriteButton!

    // Center Banners
    private let missionBannerLabel = UILabel()
    private let guideBannerBtn = UIButton(type: .system)
    private let turnFlashContainer = UIView()
    private let turnFlashLabel = UILabel()

    // Bottom-Center SWF Console (1000x600: x: 222, y: 506, w: 556, h: 90)
    private let angleDialView = UIView()
    private let angleNeedleView = UIImageView()
    private let angleValueLabel = UILabel()

    private let energyTrack = UIView()
    private let energyFill = UIView()
    private let energyValueLabel = UILabel()

    private let powerTrack = UIView()
    private let powerFillClipView = UIView()
    private let powerFillImageView = UIImageView()
    private let powerGuideTick = UIView()
    private let lastPowerMarker = UIView()
    private let powerLabel = UILabel()

    private let powFlameView = UIImageView()
    private let powButton = UIButton(type: .custom)
    private let fireHoldButton = UIButton(type: .custom)

    private var cardFlipOverlay: BattleCardFlipOverlayView?

    private var chargeLink: CADisplayLink?
    private var isChargingPower = false
    private var currentPower: Double = 0
    private var chargeAscending = true

    private var holdMoveTimer: Timer?
    private var holdAngleTimer: Timer?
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
        setupFlashHUD()
        setupThumbControls()
        bindBattleEvents()
        startBattleWorld()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        chargeLink?.invalidate()
        chargeLink = nil
        holdMoveTimer?.invalidate()
        holdMoveTimer = nil
        holdAngleTimer?.invalidate()
        holdAngleTimer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        guidePollTimer?.invalidate()
        guidePollTimer = nil
        GunnySoundManager.shared.stopPowerChargeLoop()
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

    private func setupFlashHUD() {
        hudStage.translatesAutoresizingMaskIntoConstraints = false
        hudStage.backgroundColor = .clear
        hudStage.backdropView.isHidden = true
        hudStage.backdropTintView.isHidden = true
        hudStage.stageView.clipsToBounds = false
        hudStage.passThroughEmptyTouches = true
        view.addSubview(hudStage)

        NSLayoutConstraint.activate([
            hudStage.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hudStage.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hudStage.topAnchor.constraint(equalTo: view.topAnchor),
            hudStage.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let stage = hudStage.stageView

        // 1. Đỉnh Giữa (x: 425, y: 6): Cờ Gió & Gió Lượt Trước
        windVaneContainer.frame = CGRect(x: 425, y: 6, width: 150, height: 64)
        windVaneContainer.isUserInteractionEnabled = false
        stage.addSubview(windVaneContainer)

        let vaneBg = UIImageView(frame: CGRect(x: 34, y: 0, width: 82, height: 42))
        vaneBg.image = AssetManager.shared.swfImage("game/asset.game.vaneasset.png")
        vaneBg.contentMode = .scaleAspectFit
        windVaneContainer.addSubview(vaneBg)

        let vaneTitleIv = UIImageView(frame: CGRect(x: 61, y: 2, width: 27, height: 14))
        vaneTitleIv.image = AssetManager.shared.swfImage("game/asset.game.vanetitleasset.png")
        vaneTitleIv.contentMode = .scaleAspectFit
        windVaneContainer.addSubview(vaneTitleIv)

        windDirArrowLabel.frame = CGRect(x: 12, y: 12, width: 24, height: 24)
        windDirArrowLabel.font = .systemFont(ofSize: 16, weight: .black)
        windDirArrowLabel.textColor = UIColor(red: 0.45, green: 0.92, blue: 1.0, alpha: 1.0)
        windDirArrowLabel.textAlignment = .center
        windDirArrowLabel.text = "➔"
        windDirArrowLabel.layer.shadowColor = UIColor.black.cgColor
        windDirArrowLabel.layer.shadowOpacity = 0.95
        windDirArrowLabel.layer.shadowRadius = 2
        windDirArrowLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        windVaneContainer.addSubview(windDirArrowLabel)

        windValueLabel.frame = CGRect(x: 38, y: 15, width: 74, height: 22)
        windValueLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .black)
        windValueLabel.textColor = .white
        windValueLabel.textAlignment = .center
        windValueLabel.text = "0.0"
        windValueLabel.layer.shadowColor = UIColor.black.cgColor
        windValueLabel.layer.shadowOpacity = 0.95
        windValueLabel.layer.shadowRadius = 2
        windValueLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        windVaneContainer.addSubview(windValueLabel)

        let prevBg = UIImageView(frame: CGRect(x: 20, y: 44, width: 110, height: 18))
        prevBg.image = AssetManager.shared.swfImage("game/asset.game.vanepreviousasset.png")
        prevBg.contentMode = .scaleToFill
        windVaneContainer.addSubview(prevBg)

        let prevDirIv = UIImageView(frame: CGRect(x: 26, y: 46, width: 19, height: 14))
        prevDirIv.image = AssetManager.shared.swfImage("game/asset.game.vanepreviousdirectionasset.png")
        prevDirIv.contentMode = .scaleAspectFit
        windVaneContainer.addSubview(prevDirIv)

        prevWindLabel.frame = CGRect(x: 44, y: 44, width: 82, height: 18)
        prevWindLabel.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
        prevWindLabel.textColor = UIColor(white: 0.95, alpha: 0.92)
        prevWindLabel.textAlignment = .center
        prevWindLabel.text = "Trước: --"
        windVaneContainer.addSubview(prevWindLabel)

        // 2. Góc Trái Trên (x: 10, y: 10): Đồng hồ đếm ngược lượt + Dải thẻ đồng đội/đối thủ
        turnTimerLabel.frame = CGRect(x: 10, y: 10, width: 60, height: 48)
        turnTimerLabel.backgroundColor = UIColor(red: 0.14, green: 0.09, blue: 0.03, alpha: 0.88)
        turnTimerLabel.textColor = UIColor(red: 1.0, green: 0.86, blue: 0.18, alpha: 1.0)
        turnTimerLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .black)
        turnTimerLabel.textAlignment = .center
        turnTimerLabel.layer.cornerRadius = 12
        turnTimerLabel.layer.borderWidth = 2.0
        turnTimerLabel.layer.borderColor = UIColor.black.cgColor
        turnTimerLabel.layer.shadowColor = UIColor.black.cgColor
        turnTimerLabel.layer.shadowOpacity = 0.85
        turnTimerLabel.layer.shadowRadius = 3
        turnTimerLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        turnTimerLabel.clipsToBounds = true
        turnTimerLabel.text = "15s"
        turnTimerLabel.isUserInteractionEnabled = false
        stage.addSubview(turnTimerLabel)

        partyStripStack.frame = CGRect(x: 76, y: 10, width: 320, height: 46)
        partyStripStack.axis = .horizontal
        partyStripStack.spacing = 4
        partyStripStack.alignment = .fill
        partyStripStack.distribution = .fill
        partyStripStack.isUserInteractionEnabled = false
        stage.addSubview(partyStripStack)

        let hostBtn = makePillButton(title: "🛠 Tool/Bot", bg: UIColor(red: 0.24, green: 0.17, blue: 0.05, alpha: 0.88))
        hostBtn.translatesAutoresizingMaskIntoConstraints = true
        hostBtn.frame = CGRect(x: 10, y: 62, width: 92, height: 26)
        hostBtn.isHidden = !(GameSession.shared.endpoint?.isHostAuthorized ?? false)
        hostBtn.addTarget(self, action: #selector(tapOpenHostSheet), for: .touchUpInside)
        stage.addSubview(hostBtn)

        // 3. Góc Phải Trên (x: 785, y: 10): MiniMap + Skip + Thoát
        miniMapView.translatesAutoresizingMaskIntoConstraints = true
        miniMapView.frame = CGRect(x: 840, y: 10, width: 150, height: 76)
        stage.addSubview(miniMapView)
        miniMapView.onRequestCameraFocus = { [weak self] gunnyPt in
            self?.battleScene.isManualPanActive = true
            self?.battleScene.focusCamera(onGunnyPoint: gunnyPt, animated: false)
        }

        let hasSkipImg = AssetManager.shared.swfImage("game/asset.game.mark.skipback.png") != nil
        skipButton = FlashSpriteButton(
            normalKey: "game/asset.game.mark.skipback.png",
            highlightKey: "game/asset.game.mark.skipshine.png",
            title: hasSkipImg ? nil : "⏭ Skip"
        )
        skipButton.frame = CGRect(x: 840, y: 90, width: 80, height: 35)
        if !hasSkipImg {
            skipButton.backgroundColor = UIColor(white: 0.20, alpha: 0.88)
            skipButton.layer.cornerRadius = 8
        }
        skipButton.addTarget(self, action: #selector(tapSkipTurn), for: .touchUpInside)
        stage.addSubview(skipButton)

        let exitBtn = makePillButton(title: "🏳 Thoát", bg: UIColor(red: 0.55, green: 0.14, blue: 0.16, alpha: 0.90))
        exitBtn.translatesAutoresizingMaskIntoConstraints = true
        exitBtn.frame = CGRect(x: 924, y: 91, width: 66, height: 33)
        exitBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
        exitBtn.addTarget(self, action: #selector(tapLeaveBattle), for: .touchUpInside)
        stage.addSubview(exitBtn)

        // Mission & Aim Guide Banners
        missionBannerLabel.frame = CGRect(x: 310, y: 74, width: 380, height: 22)
        missionBannerLabel.backgroundColor = UIColor(red: 0.14, green: 0.11, blue: 0.05, alpha: 0.84)
        missionBannerLabel.textColor = GunnyTheme.gold
        missionBannerLabel.font = .systemFont(ofSize: 11.5, weight: .bold)
        missionBannerLabel.textAlignment = .center
        missionBannerLabel.layer.cornerRadius = 8
        missionBannerLabel.layer.borderWidth = 1
        missionBannerLabel.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.35).cgColor
        missionBannerLabel.clipsToBounds = true
        missionBannerLabel.isHidden = true
        missionBannerLabel.isUserInteractionEnabled = false
        stage.addSubview(missionBannerLabel)

        guideBannerBtn.frame = CGRect(x: 290, y: 98, width: 420, height: 26)
        guideBannerBtn.backgroundColor = UIColor(red: 0.05, green: 0.22, blue: 0.14, alpha: 0.90)
        guideBannerBtn.setTitleColor(UIColor(red: 0.45, green: 1.0, blue: 0.68, alpha: 1.0), for: .normal)
        guideBannerBtn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        guideBannerBtn.titleLabel?.adjustsFontSizeToFitWidth = true
        guideBannerBtn.titleLabel?.minimumScaleFactor = 0.72
        guideBannerBtn.layer.cornerRadius = 9
        guideBannerBtn.layer.borderWidth = 1
        guideBannerBtn.layer.borderColor = UIColor.systemGreen.withAlphaComponent(0.55).cgColor
        guideBannerBtn.isHidden = true
        guideBannerBtn.addTarget(self, action: #selector(applyAimGuideAngle), for: .touchUpInside)
        stage.addSubview(guideBannerBtn)

        // Banner Tới Lượt (asset.game.turnasset.png)
        turnFlashContainer.frame = CGRect(x: 320, y: 215, width: 360, height: 96)
        turnFlashContainer.alpha = 0
        turnFlashContainer.isUserInteractionEnabled = false
        stage.addSubview(turnFlashContainer)

        let turnImg = AssetManager.shared.swfImage("game/asset.game.turnasset.png")
        let turnIv = UIImageView(frame: turnFlashContainer.bounds)
        turnIv.image = turnImg
        turnIv.contentMode = .scaleAspectFit
        turnFlashContainer.addSubview(turnIv)

        turnFlashLabel.frame = turnFlashContainer.bounds
        turnFlashLabel.text = "🎯 TỚI LƯỢT BẠN!"
        turnFlashLabel.font = .systemFont(ofSize: 26, weight: .black)
        turnFlashLabel.textColor = GunnyTheme.gold
        turnFlashLabel.textAlignment = .center
        turnFlashLabel.backgroundColor = UIColor(red: 0.12, green: 0.08, blue: 0.02, alpha: 0.88)
        turnFlashLabel.layer.cornerRadius = 14
        turnFlashLabel.layer.borderWidth = 2
        turnFlashLabel.layer.borderColor = GunnyTheme.gold.cgColor
        turnFlashLabel.clipsToBounds = true
        turnFlashLabel.isHidden = (turnImg != nil)
        turnFlashContainer.addSubview(turnFlashLabel)

        // 4. Đáy Giữa (x: 222, y: 506, w: 556, h: 90): Cụm bảng điều khiển gốc game.swf
        setupBottomSwfConsole(on: stage)
    }

    private func setupBottomSwfConsole(on stage: UIView) {
        let console = UIView(frame: CGRect(x: 222, y: 506, width: 556, height: 90))
        console.clipsToBounds = false
        stage.addSubview(console)

        // Khay Đạo Cụ phía trên (prop.rightback1 + prop.weaponback)
        let propTrayBg = UIImageView(frame: CGRect(x: 86, y: -2, width: 360, height: 44))
        propTrayBg.image = AssetManager.shared.swfImage("game/asset.game.prop.rightback1.png")
        propTrayBg.contentMode = .scaleToFill
        propTrayBg.isUserInteractionEnabled = false
        if propTrayBg.image == nil {
            propTrayBg.backgroundColor = GunnyTheme.panelBg
            propTrayBg.layer.cornerRadius = 10
            propTrayBg.layer.borderWidth = 1.2
            propTrayBg.layer.borderColor = GunnyTheme.woodBorder.cgColor
        }
        console.addSubview(propTrayBg)

        let weaponBackBg = UIImageView(frame: CGRect(x: 448, y: -2, width: 52, height: 44))
        weaponBackBg.image = AssetManager.shared.swfImage("game/asset.game.prop.weaponback.png")
        weaponBackBg.contentMode = .scaleToFill
        weaponBackBg.isUserInteractionEnabled = false
        if weaponBackBg.image == nil {
            weaponBackBg.backgroundColor = GunnyTheme.panelBg
            weaponBackBg.layer.cornerRadius = 10
        }
        console.addSubview(weaponBackBg)

        // 8 nút Viên Ngọc Đạo Cụ corei/game.crazytank.view.prop{1,2,3,4,10,16,12,11}asset.png
        let gemSpecs: [(label: String, imgKey: String, tid: Int, isFly: Bool)] = [
            ("+1", "corei/game.crazytank.view.prop1asset.png", 10002, false),
            ("+2", "corei/game.crazytank.view.prop2asset.png", 10001, false),
            ("+30%", "corei/game.crazytank.view.prop3asset.png", 10006, false),
            ("+50%", "corei/game.crazytank.view.prop4asset.png", 10004, false),
            ("x3", "corei/game.crazytank.view.prop10asset.png", 10003, false),
            ("Bay", "corei/game.crazytank.view.prop16asset.png", 0, true),
            ("Máu", "corei/game.crazytank.view.prop12asset.png", 10009, false),
            ("Băng", "corei/game.crazytank.view.prop11asset.png", 10008, false)
        ]

        let itemBackImg = AssetManager.shared.swfImage("game/asset.game.prop.itemback.png")
        for (i, spec) in gemSpecs.enumerated() {
            let btn = UIButton(type: .custom)
            btn.frame = CGRect(x: 94 + CGFloat(i) * 43.0, y: 1, width: 40, height: 39)
            btn.tag = spec.tid

            let slotBg = UIImageView(frame: btn.bounds)
            slotBg.image = itemBackImg
            slotBg.contentMode = .scaleToFill
            slotBg.isUserInteractionEnabled = false
            btn.addSubview(slotBg)

            let gemImg = AssetManager.shared.swfImage(spec.imgKey)
            let iconIv = UIImageView(frame: CGRect(x: 3, y: 2, width: 34, height: 30))
            iconIv.image = gemImg
            iconIv.contentMode = .scaleAspectFit
            iconIv.isUserInteractionEnabled = false
            btn.addSubview(iconIv)

            let tagLbl = UILabel(frame: CGRect(x: 0, y: 26, width: 40, height: 13))
            tagLbl.text = spec.label
            tagLbl.font = .systemFont(ofSize: 8.5, weight: .black)
            tagLbl.textColor = .white
            tagLbl.textAlignment = .center
            tagLbl.backgroundColor = UIColor.black.withAlphaComponent(0.55)
            tagLbl.layer.cornerRadius = 4
            tagLbl.clipsToBounds = true
            tagLbl.isUserInteractionEnabled = false
            btn.addSubview(tagLbl)

            if spec.isFly {
                btn.addTarget(self, action: #selector(tapFlyProp), for: .touchUpInside)
            } else {
                btn.addTarget(self, action: #selector(tapCombatProp(_:)), for: .touchUpInside)
            }
            console.addSubview(btn)
        }

        // Vũ khí phụ (Khiên / Thiên Sứ)
        let depBtn = UIButton(type: .system)
        depBtn.frame = CGRect(x: 452, y: 2, width: 44, height: 36)
        depBtn.setTitle("🛡Phụ", for: .normal)
        depBtn.setTitleColor(GunnyTheme.gold, for: .normal)
        depBtn.titleLabel?.font = .systemFont(ofSize: 11, weight: .black)
        depBtn.backgroundColor = UIColor(red: 0.14, green: 0.34, blue: 0.24, alpha: 0.88)
        depBtn.layer.cornerRadius = 8
        depBtn.layer.borderWidth = 1
        depBtn.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.55).cgColor
        depBtn.addTarget(self, action: #selector(tapDeputyWeapon), for: .touchUpInside)
        console.addSubview(depBtn)

        // Khay chính (power.back.png 554x46)
        let powerBackIv = UIImageView(frame: CGRect(x: 1, y: 44, width: 554, height: 46))
        powerBackIv.image = AssetManager.shared.swfImage("game/asset.game.power.back.png")
        powerBackIv.contentMode = .scaleToFill
        powerBackIv.isUserInteractionEnabled = false
        if powerBackIv.image == nil {
            powerBackIv.backgroundColor = GunnyTheme.panelBg
            powerBackIv.layer.cornerRadius = 12
            powerBackIv.layer.borderWidth = 1.4
            powerBackIv.layer.borderColor = GunnyTheme.gold.cgColor
        }
        console.addSubview(powerBackIv)

        // Đồng hồ Góc Xoay (bên trái khay)
        angleDialView.frame = CGRect(x: -4, y: 22, width: 76, height: 76)
        angleDialView.backgroundColor = UIColor(red: 0.14, green: 0.09, blue: 0.04, alpha: 0.94)
        angleDialView.layer.cornerRadius = 38
        angleDialView.layer.borderWidth = 2.4
        angleDialView.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.85).cgColor
        angleDialView.isUserInteractionEnabled = false
        console.addSubview(angleDialView)

        let springIv = UIImageView(frame: CGRect(x: 20, y: 10, width: 32, height: 27))
        springIv.image = AssetManager.shared.swfImage("game/asset.game.springarrowasset.png")
        springIv.contentMode = .scaleAspectFit
        springIv.alpha = 0.72
        angleDialView.addSubview(springIv)

        // Vạch chia độ quanh đồng hồ
        for deg in stride(from: 0, through: 180, by: 30) {
            let rad = CGFloat(deg) * .pi / 180.0
            let tick = UIView(frame: CGRect(x: 0, y: 0, width: 5, height: 1.5))
            tick.backgroundColor = GunnyTheme.gold.withAlphaComponent(0.65)
            tick.center = CGPoint(x: 38 + cos(rad) * 31, y: 38 - sin(rad) * 31)
            tick.transform = CGAffineTransform(rotationAngle: -rad)
            angleDialView.addSubview(tick)
        }

        // Kim góc xoay (game/asset.game.arrowcloneasset.png 51x4)
        angleNeedleView.layer.anchorPoint = CGPoint(x: 0.08, y: 0.5)
        angleNeedleView.bounds = CGRect(x: 0, y: 0, width: 36, height: 5)
        angleNeedleView.center = CGPoint(x: 38, y: 38)
        angleNeedleView.image = AssetManager.shared.swfImage("game/asset.game.arrowcloneasset.png")
        angleNeedleView.contentMode = .scaleToFill
        if angleNeedleView.image == nil {
            angleNeedleView.backgroundColor = .systemRed
        }
        angleDialView.addSubview(angleNeedleView)

        let centerCap = UIImageView(frame: CGRect(x: 32.5, y: 32.5, width: 11, height: 11))
        centerCap.image = AssetManager.shared.swfImage("game/asset.game.arrowcenterasset.png")
        centerCap.contentMode = .scaleAspectFit
        if centerCap.image == nil {
            centerCap.backgroundColor = GunnyTheme.gold
            centerCap.layer.cornerRadius = 5.5
        }
        angleDialView.addSubview(centerCap)

        angleValueLabel.frame = CGRect(x: 10, y: 46, width: 56, height: 22)
        angleValueLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .black)
        angleValueLabel.textColor = UIColor(red: 1.0, green: 0.88, blue: 0.25, alpha: 1.0)
        angleValueLabel.textAlignment = .center
        angleValueLabel.text = "35°"
        angleValueLabel.layer.shadowColor = UIColor.black.cgColor
        angleValueLabel.layer.shadowOpacity = 0.95
        angleValueLabel.layer.shadowRadius = 2
        angleValueLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        angleDialView.addSubview(angleValueLabel)

        // Chính giữa khay: Thanh Thể Lực (energy.back.png) + Ống Thuỷ Tinh Thanh Lực (powerstripasset.png)
        energyTrack.frame = CGRect(x: 84, y: 48, width: 368, height: 12)
        energyTrack.layer.cornerRadius = 4
        energyTrack.clipsToBounds = true
        energyTrack.isUserInteractionEnabled = false
        console.addSubview(energyTrack)

        let energyBgIv = UIImageView(frame: energyTrack.bounds)
        energyBgIv.image = AssetManager.shared.swfImage("game/asset.game.energy.back.png")
        energyBgIv.contentMode = .scaleToFill
        if energyBgIv.image == nil {
            energyBgIv.backgroundColor = UIColor(white: 0.1, alpha: 0.9)
        }
        energyTrack.addSubview(energyBgIv)

        energyFill.frame = CGRect(x: 2, y: 2, width: 364, height: 8)
        energyFill.backgroundColor = UIColor(red: 0.18, green: 0.88, blue: 0.65, alpha: 0.96)
        energyFill.layer.cornerRadius = 3
        energyTrack.addSubview(energyFill)

        energyValueLabel.frame = CGRect(x: 270, y: 0, width: 92, height: 12)
        energyValueLabel.font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .black)
        energyValueLabel.textColor = .white
        energyValueLabel.textAlignment = .right
        energyValueLabel.text = "240/240"
        energyTrack.addSubview(energyValueLabel)

        powerTrack.frame = CGRect(x: 84, y: 63, width: 368, height: 22)
        powerTrack.clipsToBounds = false
        powerTrack.isUserInteractionEnabled = false
        console.addSubview(powerTrack)

        let powerBgIv = UIImageView(frame: powerTrack.bounds)
        powerBgIv.image = AssetManager.shared.swfImage("game/asset.game.powerstripasset.png")
        powerBgIv.contentMode = .scaleToFill
        if powerBgIv.image == nil {
            powerBgIv.backgroundColor = UIColor(white: 0.08, alpha: 0.92)
            powerBgIv.layer.cornerRadius = 8
            powerBgIv.layer.borderWidth = 1.2
            powerBgIv.layer.borderColor = UIColor(white: 1.0, alpha: 0.3).cgColor
        }
        powerTrack.addSubview(powerBgIv)

        powerFillClipView.frame = CGRect(x: 2, y: 2, width: 364, height: 18)
        powerFillClipView.clipsToBounds = true
        powerFillClipView.layer.cornerRadius = 6
        powerTrack.addSubview(powerFillClipView)

        powerFillImageView.frame = CGRect(x: 0, y: 0, width: 364, height: 18)
        powerFillImageView.image = AssetManager.shared.swfImage("game/asset.game.powerstriplightasset.png")
        powerFillImageView.contentMode = .scaleToFill
        if powerFillImageView.image == nil {
            powerFillImageView.backgroundColor = UIColor(red: 1.0, green: 0.52, blue: 0.12, alpha: 0.95)
        }
        powerFillClipView.addSubview(powerFillImageView)
        updatePowerBarVisual(power: 0)

        // Thước đo lực 10..90
        for i in 1...9 {
            let x = CGFloat(i) / 10.0 * powerTrack.bounds.width
            let tick = UIView(frame: CGRect(x: x - 0.5, y: powerTrack.bounds.height - 7, width: 1, height: 7))
            tick.backgroundColor = UIColor(white: 1.0, alpha: 0.45)
            powerTrack.addSubview(tick)

            let lbl = UILabel(frame: CGRect(x: x - 9, y: 1, width: 18, height: 9))
            lbl.text = "\(i * 10)"
            lbl.font = .monospacedDigitSystemFont(ofSize: 7.5, weight: .bold)
            lbl.textColor = UIColor(white: 1.0, alpha: 0.65)
            lbl.textAlignment = .center
            powerTrack.addSubview(lbl)
        }

        // Vạch đỏ AimGuide (Host)
        powerGuideTick.frame = CGRect(x: 0, y: 0, width: 3.5, height: 22)
        powerGuideTick.backgroundColor = .systemRed
        powerGuideTick.isHidden = true
        powerTrack.addSubview(powerGuideTick)

        // Kim vàng vạch nhớ mốc lực bắn trước
        lastPowerMarker.frame = CGRect(x: 0, y: -6, width: 10, height: 28)
        lastPowerMarker.isHidden = true
        powerTrack.addSubview(lastPowerMarker)

        let lastLine = UIView(frame: CGRect(x: 4, y: 6, width: 2, height: 22))
        lastLine.backgroundColor = UIColor(red: 1.0, green: 0.94, blue: 0.18, alpha: 1.0)
        lastPowerMarker.addSubview(lastLine)

        let triPath = UIBezierPath()
        triPath.move(to: CGPoint(x: 0, y: 0))
        triPath.addLine(to: CGPoint(x: 10, y: 0))
        triPath.addLine(to: CGPoint(x: 5, y: 6))
        triPath.close()
        let triLayer = CAShapeLayer()
        triLayer.path = triPath.cgPath
        triLayer.fillColor = UIColor(red: 1.0, green: 0.94, blue: 0.18, alpha: 1.0).cgColor
        lastPowerMarker.layer.addSublayer(triLayer)

        powerLabel.frame = powerTrack.bounds
        powerLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .black)
        powerLabel.textColor = .white
        powerLabel.textAlignment = .center
        powerLabel.text = "LỰC: 0"
        powerLabel.layer.shadowColor = UIColor.black.cgColor
        powerLabel.layer.shadowOpacity = 0.95
        powerLabel.layer.shadowRadius = 2
        powerLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        powerTrack.addSubview(powerLabel)

        // Bên phải khay: Nút POW (asset.game.dander.bg.png + danderasset.png + dande.animate_strip.png)
        let powBox = UIView(frame: CGRect(x: 458, y: 12, width: 92, height: 82))
        console.addSubview(powBox)

        let danderBack = UIImageView(frame: powBox.bounds)
        danderBack.image = AssetManager.shared.swfImage("game/asset.game.dander.back.png")
        danderBack.contentMode = .scaleAspectFit
        danderBack.isUserInteractionEnabled = false
        powBox.addSubview(danderBack)

        let danderBg = UIImageView(frame: powBox.bounds)
        danderBg.image = AssetManager.shared.swfImage("game/asset.game.dander.bg.png")
        danderBg.contentMode = .scaleAspectFit
        danderBg.isUserInteractionEnabled = false
        powBox.addSubview(danderBg)

        powFlameView.frame = CGRect(x: -6, y: -10, width: 104, height: 96)
        powFlameView.contentMode = .scaleAspectFit
        powFlameView.isUserInteractionEnabled = false
        powFlameView.isHidden = true
        if let flameFrames = AssetManager.shared.swfFrames("game/asset.game.dande.animate_strip.png"), !flameFrames.isEmpty {
            powFlameView.image = flameFrames.first
            powFlameView.animationImages = flameFrames
            powFlameView.animationDuration = 0.72
        }
        powBox.addSubview(powFlameView)

        let danderBtnImg = AssetManager.shared.swfImage("gameii/asset.game.danderasset.png")
        powButton.frame = powBox.bounds
        if let danderBtnImg = danderBtnImg {
            powButton.setImage(danderBtnImg, for: .normal)
            powButton.imageView?.contentMode = .scaleAspectFit
        } else {
            powButton.setTitle("💥 POW", for: .normal)
            powButton.setTitleColor(.white, for: .normal)
            powButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .black)
            powButton.backgroundColor = UIColor(red: 0.65, green: 0.16, blue: 0.16, alpha: 0.92)
            powButton.layer.cornerRadius = 38
            powButton.layer.borderWidth = 2
            powButton.layer.borderColor = GunnyTheme.gold.cgColor
        }
        powButton.addTarget(self, action: #selector(tapPowToggle), for: .touchUpInside)
        powBox.addSubview(powButton)
    }

    private func setupThumbControls() {
        let safe = view.safeAreaLayoutGuide

        // Góc Trái Dưới: Cụm 4 phím Mũi Tên bán trong suốt (~148x148 pt)
        let dpadContainer = UIView()
        dpadContainer.translatesAutoresizingMaskIntoConstraints = false
        dpadContainer.backgroundColor = .clear
        view.addSubview(dpadContainer)

        let leftBtn = makeDPadButton(title: "◀")
        leftBtn.addTarget(self, action: #selector(holdLeftDown), for: .touchDown)
        leftBtn.addTarget(self, action: #selector(holdMoveUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let rightBtn = makeDPadButton(title: "▶")
        rightBtn.addTarget(self, action: #selector(holdRightDown), for: .touchDown)
        rightBtn.addTarget(self, action: #selector(holdMoveUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let upBtn = makeDPadButton(title: "▲")
        upBtn.addTarget(self, action: #selector(holdAngleUpDown), for: .touchDown)
        upBtn.addTarget(self, action: #selector(holdAngleRelease), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let downBtn = makeDPadButton(title: "▼")
        downBtn.addTarget(self, action: #selector(holdAngleDownDown), for: .touchDown)
        downBtn.addTarget(self, action: #selector(holdAngleRelease), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        for b in [leftBtn, rightBtn, upBtn, downBtn] {
            dpadContainer.addSubview(b)
        }

        // Góc Phải Dưới: Nút SPACE Lớn (Gunny keycap viền vàng)
        fireHoldButton.translatesAutoresizingMaskIntoConstraints = false
        fireHoldButton.backgroundColor = UIColor(red: 0.78, green: 0.24, blue: 0.10, alpha: 0.90)
        fireHoldButton.layer.cornerRadius = 18
        fireHoldButton.layer.borderWidth = 2.4
        fireHoldButton.layer.borderColor = GunnyTheme.gold.cgColor
        fireHoldButton.layer.shadowColor = UIColor.black.cgColor
        fireHoldButton.layer.shadowOpacity = 0.6
        fireHoldButton.layer.shadowRadius = 6
        fireHoldButton.layer.shadowOffset = CGSize(width: 0, height: 3)

        let spaceTitle = UILabel()
        spaceTitle.translatesAutoresizingMaskIntoConstraints = false
        spaceTitle.text = "SPACE"
        spaceTitle.font = .systemFont(ofSize: 20, weight: .black)
        spaceTitle.textColor = GunnyTheme.gold
        spaceTitle.textAlignment = .center
        spaceTitle.isUserInteractionEnabled = false

        let spaceSub = UILabel()
        spaceSub.translatesAutoresizingMaskIntoConstraints = false
        spaceSub.text = "GIỮ GỒNG • NHẢ BẮN"
        spaceSub.font = .systemFont(ofSize: 9.5, weight: .heavy)
        spaceSub.textColor = .white
        spaceSub.textAlignment = .center
        spaceSub.isUserInteractionEnabled = false

        fireHoldButton.addSubview(spaceTitle)
        fireHoldButton.addSubview(spaceSub)
        fireHoldButton.addTarget(self, action: #selector(beginFireCharge), for: .touchDown)
        fireHoldButton.addTarget(self, action: #selector(releaseFireCharge), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        view.addSubview(fireHoldButton)

        NSLayoutConstraint.activate([
            dpadContainer.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 10),
            dpadContainer.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -10),
            dpadContainer.widthAnchor.constraint(equalToConstant: 148),
            dpadContainer.heightAnchor.constraint(equalToConstant: 148),

            upBtn.centerXAnchor.constraint(equalTo: dpadContainer.centerXAnchor),
            upBtn.topAnchor.constraint(equalTo: dpadContainer.topAnchor),

            downBtn.centerXAnchor.constraint(equalTo: dpadContainer.centerXAnchor),
            downBtn.bottomAnchor.constraint(equalTo: dpadContainer.bottomAnchor),

            leftBtn.leadingAnchor.constraint(equalTo: dpadContainer.leadingAnchor),
            leftBtn.centerYAnchor.constraint(equalTo: dpadContainer.centerYAnchor),

            rightBtn.trailingAnchor.constraint(equalTo: dpadContainer.trailingAnchor),
            rightBtn.centerYAnchor.constraint(equalTo: dpadContainer.centerYAnchor),

            fireHoldButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
            fireHoldButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -14),
            fireHoldButton.widthAnchor.constraint(equalToConstant: 120),
            fireHoldButton.heightAnchor.constraint(equalToConstant: 78),

            spaceTitle.centerXAnchor.constraint(equalTo: fireHoldButton.centerXAnchor),
            spaceTitle.centerYAnchor.constraint(equalTo: fireHoldButton.centerYAnchor, constant: -9),

            spaceSub.centerXAnchor.constraint(equalTo: fireHoldButton.centerXAnchor),
            spaceSub.topAnchor.constraint(equalTo: spaceTitle.bottomAnchor, constant: 2)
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
            self.refreshPartyStrip()
            if lv.isSelf {
                self.updateEnergyBar(energy: lv.energy, maxEnergy: lv.maxEnergy)
                self.updateAngleDialNeedle()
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
            self?.refreshPartyStrip()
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
        updateAngleDialNeedle()

        battleScene.setupBattleWorld(mapId: gs.battleMapId, livings: gs.livings, activeTurnId: gs.currentTurnLivingId)
        updateMissionBanner(gs.currentMissionBanner)
        if let me = gs.selfLiving {
            updateEnergyBar(energy: me.energy, maxEnergy: me.maxEnergy)
        }
        updateLastPowerMarker()
        refreshPartyStrip()
        handleTurnUpdate(turnId: gs.currentTurnLivingId, wind: gs.battleWind)

        if gs.endpoint?.isHostAuthorized == true {
            guidePollTimer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in
                self?.pollLiveAimGuide()
            }
        }
    }

    private func handleTurnUpdate(turnId: Int, wind: Double) {
        let gs = GameSession.shared

        if lastWindTurnId != turnId {
            if lastWindTurnId != -1 {
                previousWindValue = currentWindValue
            }
            lastWindTurnId = turnId
        }
        currentWindValue = wind

        let arrow = wind > 0.05 ? "➔" : (wind < -0.05 ? "⬅" : "•")
        windDirArrowLabel.text = arrow
        windValueLabel.text = String(format: "%.1f", abs(wind))
        if let prev = previousWindValue {
            let pArrow = prev > 0.05 ? "▶" : (prev < -0.05 ? "◀" : "•")
            prevWindLabel.text = String(format: "%.1f %@", abs(prev), pArrow)
        } else {
            prevWindLabel.text = "Trước: --"
        }

        for (_, lv) in gs.livings {
            battleScene.upsertLiving(lv, activeTurnId: turnId)
        }
        miniMapView.updateLivings(gs.livings, activeTurnId: turnId)
        refreshPartyStrip()
        if let me = gs.selfLiving {
            updateEnergyBar(energy: me.energy, maxEnergy: me.maxEnergy)
        }
        updateAngleDialNeedle()
        battleScene.isManualPanActive = false
        if let active = gs.livings[turnId] {
            battleScene.focusCamera(onGunnyPoint: active.pos)
        }

        isPowArmed = false
        if isChargingPower {
            isChargingPower = false
            chargeLink?.invalidate()
            chargeLink = nil
            GunnySoundManager.shared.stopPowerChargeLoop()
            updatePowerBarVisual(power: 0)
            powerLabel.text = "LỰC: 0"
        }
        refreshPowState()

        secondsRemaining = gs.battleTurnTimeSec
        turnTimerLabel.text = "\(secondsRemaining)s"
        turnTimerLabel.textColor = UIColor(red: 1.0, green: 0.86, blue: 0.18, alpha: 1.0)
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
                self.turnTimerLabel.textColor = UIColor(red: 1.0, green: 0.86, blue: 0.18, alpha: 1.0)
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

    private func refreshPartyStrip() {
        for sub in partyStripStack.arrangedSubviews {
            partyStripStack.removeArrangedSubview(sub)
            sub.removeFromSuperview()
        }
        let gs = GameSession.shared
        let selfTeam = gs.selfLiving?.team ?? 1
        let sorted = gs.livings.values
            .filter { $0.isPlayer }
            .sorted { a, b in
                if a.isSelf != b.isSelf { return a.isSelf }
                if a.team != b.team { return a.team == selfTeam }
                return a.livingId < b.livingId
            }
            .prefix(4)

        for lv in sorted {
            let chip = UIView()
            chip.widthAnchor.constraint(equalToConstant: 74).isActive = true
            chip.backgroundColor = UIColor(red: 0.11, green: 0.07, blue: 0.04, alpha: 0.86)
            chip.layer.cornerRadius = 8
            chip.layer.borderWidth = (lv.livingId == gs.currentTurnLivingId) ? 2.0 : 1.0
            let teamColor = (lv.team == selfTeam) ? GunnyTheme.sky : GunnyTheme.crimson
            chip.layer.borderColor = (lv.livingId == gs.currentTurnLivingId ? GunnyTheme.gold : teamColor).cgColor
            chip.alpha = lv.isLiving ? 1.0 : 0.45

            let nameLbl = UILabel(frame: CGRect(x: 4, y: 3, width: 66, height: 15))
            nameLbl.text = lv.name
            nameLbl.font = .systemFont(ofSize: 9.5, weight: .black)
            nameLbl.textColor = lv.isSelf ? GunnyTheme.gold : .white
            nameLbl.lineBreakMode = .byTruncatingTail
            chip.addSubview(nameLbl)

            let hpBg = UIView(frame: CGRect(x: 4, y: 21, width: 66, height: 7))
            hpBg.backgroundColor = UIColor(white: 0.15, alpha: 0.9)
            hpBg.layer.cornerRadius = 3
            hpBg.clipsToBounds = true
            chip.addSubview(hpBg)

            let ratio = max(0, min(1, CGFloat(lv.blood) / CGFloat(max(1, lv.maxBlood))))
            let hpFill = UIView(frame: CGRect(x: 0, y: 0, width: 66 * ratio, height: 7))
            hpFill.backgroundColor = (lv.team == selfTeam) ? GunnyTheme.emerald : GunnyTheme.crimson
            hpBg.addSubview(hpFill)

            let hpTxt = UILabel(frame: CGRect(x: 4, y: 30, width: 66, height: 12))
            hpTxt.text = "\(lv.blood)"
            hpTxt.font = .monospacedDigitSystemFont(ofSize: 8.5, weight: .bold)
            hpTxt.textColor = UIColor(white: 0.88, alpha: 0.9)
            hpTxt.textAlignment = .center
            chip.addSubview(hpTxt)

            partyStripStack.addArrangedSubview(chip)
        }
    }

    private func showSelfTurnFlashBanner() {
        turnFlashContainer.layer.removeAllAnimations()
        turnFlashContainer.alpha = 0
        turnFlashContainer.transform = CGAffineTransform(scaleX: 0.80, y: 0.80)
        UIView.animate(withDuration: 0.22, animations: {
            self.turnFlashContainer.alpha = 1.0
            self.turnFlashContainer.transform = .identity
        }) { _ in
            UIView.animate(withDuration: 0.35, delay: 1.05, options: [], animations: {
                self.turnFlashContainer.alpha = 0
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
        let maxW = max(100.0, energyTrack.bounds.width - 4.0)
        energyFill.frame.size.width = maxW * CGFloat(ratio)
        energyFill.backgroundColor = ratio > 0.28
            ? UIColor(red: 0.18, green: 0.86, blue: 0.62, alpha: 0.96)
            : UIColor(red: 0.96, green: 0.36, blue: 0.22, alpha: 0.96)
        energyValueLabel.text = "\(Int(energy.rounded()))/\(Int(cap.rounded()))"
    }

    private func updatePowerBarVisual(power: Double) {
        let clamped = max(0.0, min(100.0, power))
        let maxW = max(100.0, powerTrack.bounds.width - 4.0)
        let fillW = maxW * CGFloat(clamped / 100.0)
        powerFillClipView.frame = CGRect(x: 2, y: 2, width: fillW, height: 18)
        powerFillImageView.frame = CGRect(x: 0, y: 0, width: maxW, height: 18)
    }

    private func updateLastPowerMarker() {
        let last = GameSession.shared.lastShotPower
        guard last > 0 else {
            lastPowerMarker.isHidden = true
            return
        }
        let trackW = max(120.0, powerTrack.bounds.width)
        let clamped = max(0.0, min(100.0, last))
        lastPowerMarker.frame.origin.x = trackW * CGFloat(clamped / 100.0) - 5.0
        lastPowerMarker.isHidden = false
    }

    private func updateAngleDialNeedle() {
        let dir = GameSession.shared.selfLiving?.direction ?? 1
        let mathAngleDeg = dir >= 0 ? Double(playerDisplayAngle) : (180.0 - Double(playerDisplayAngle))
        let rad = -CGFloat(mathAngleDeg) * .pi / 180.0
        angleNeedleView.transform = CGAffineTransform(rotationAngle: rad)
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
                self.powerGuideTick.frame.origin.x = trackW * CGFloat(sol.power / 100.0)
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
        powButton.alpha = ready ? 1.0 : 0.48
        if ready || isPowArmed {
            powFlameView.isHidden = false
            powFlameView.startAnimating()
        } else {
            powFlameView.stopAnimating()
            powFlameView.isHidden = true
        }
    }

    // MARK: - Actions

    @objc private func applyAimGuideAngle() {
        guard currentGuide.active else { return }
        GameSession.shared.sendBattleDirection(currentGuide.direction)
        playerDisplayAngle = currentGuide.angle
        battleScene.localGunAngle = playerDisplayAngle
        angleValueLabel.text = "\(playerDisplayAngle)°"
        updateAngleDialNeedle()
        if let me = GameSession.shared.selfLiving {
            battleScene.upsertLiving(me, activeTurnId: GameSession.shared.currentTurnLivingId)
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    @objc private func holdLeftDown() {
        GameSession.shared.sendBattleDirection(-1)
        updateAngleDialNeedle()
        battleScene.stepLocalWalk(direction: -1)
        holdMoveTimer?.invalidate()
        holdMoveTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            self?.battleScene.stepLocalWalk(direction: -1)
        }
    }

    @objc private func holdRightDown() {
        GameSession.shared.sendBattleDirection(1)
        updateAngleDialNeedle()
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

    @objc private func holdAngleUpDown() {
        adjustAngle(delta: 1)
        holdAngleTimer?.invalidate()
        holdAngleTimer = Timer.scheduledTimer(withTimeInterval: 0.075, repeats: true) { [weak self] _ in
            self?.adjustAngle(delta: 1)
        }
    }

    @objc private func holdAngleDownDown() {
        adjustAngle(delta: -1)
        holdAngleTimer?.invalidate()
        holdAngleTimer = Timer.scheduledTimer(withTimeInterval: 0.075, repeats: true) { [weak self] _ in
            self?.adjustAngle(delta: -1)
        }
    }

    @objc private func holdAngleRelease() {
        holdAngleTimer?.invalidate()
        holdAngleTimer = nil
    }

    private func adjustAngle(delta: Int) {
        let wpn = GameSession.shared.equippedWeaponTemplate
        let minA = (wpn?.p5 ?? 15) - 10
        let maxA = (wpn?.p6 ?? 70) + 15
        playerDisplayAngle = max(minA, min(maxA, playerDisplayAngle + delta))
        battleScene.localGunAngle = playerDisplayAngle
        angleValueLabel.text = "\(playerDisplayAngle)°"
        updateAngleDialNeedle()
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
        updatePowerBarVisual(power: 0)
        powerLabel.text = "LỰC: 0.0"
        GunnySoundManager.shared.startPowerChargeLoop()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        UIView.animate(withDuration: 0.08) {
            self.fireHoldButton.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        }

        chargeLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(stepPowerBar(_:)))
        link.add(to: RunLoop.main, forMode: RunLoop.Mode.common)
        chargeLink = link
    }

    @objc private func stepPowerBar(_ link: CADisplayLink) {
        guard isChargingPower else { return }
        let dt = min(0.05, link.duration)
        let speed = 44.0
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
        updatePowerBarVisual(power: currentPower)
        powerLabel.text = String(format: "LỰC: %.1f", currentPower)
    }

    @objc private func releaseFireCharge() {
        UIView.animate(withDuration: 0.10) {
            self.fireHoldButton.transform = .identity
        }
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
        GunnySoundManager.shared.playButtonClick()
        GameSession.shared.sendBattleSkipTurn()
    }

    @objc private func tapOpenHostSheet() {
        let vc = HostBotPanelViewController()
        present(vc, animated: true)
    }

    @objc private func tapLeaveBattle() {
        GunnySoundManager.shared.playBackClick()
        GameSession.shared.leaveRoom()
    }

    @objc private func onMapPan(_ gr: UIPanGestureRecognizer) {
        battleScene.isManualPanActive = (gr.state == .began || gr.state == .changed)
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
        holdAngleTimer?.invalidate()
        holdAngleTimer = nil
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
        b.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        b.backgroundColor = bg
        b.layer.cornerRadius = 9
        b.layer.borderWidth = 1
        b.layer.borderColor = UIColor(white: 1.0, alpha: 0.22).cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        return b
    }

    private func makeDPadButton(title: String) -> UIButton {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle(title, for: .normal)
        b.setTitleColor(GunnyTheme.gold, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 20, weight: .black)
        b.backgroundColor = UIColor(red: 0.08, green: 0.06, blue: 0.04, alpha: 0.62)
        b.layer.cornerRadius = 23
        b.layer.borderWidth = 1.6
        b.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.65).cgColor
        NSLayoutConstraint.activate([
            b.widthAnchor.constraint(equalToConstant: 46),
            b.heightAnchor.constraint(equalToConstant: 46)
        ])
        return b
    }
}
