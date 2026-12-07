import UIKit
import SpriteKit

enum ChibiAnimState {
    case stand
    case walk
    case shoot
    case hit
    case dead
}

final class CharacterSpriteNode: SKNode {
    let livingId: Int

    private let flipContainer = SKNode()
    private let wingLeftNode = SKSpriteNode()
    private let wingRightNode = SKSpriteNode()
    private let clothNode = SKSpriteNode()
    private let faceNode = SKSpriteNode()
    private let hairNode = SKSpriteNode()
    private let headNode = SKSpriteNode()
    private let armNode = SKSpriteNode()
    private let auraRing = SKShapeNode(circleOfRadius: 34)
    private let frostOverlay = SKShapeNode(rectOf: CGSize(width: 56, height: 68), cornerRadius: 12)

    private let hudContainer = SKNode()
    private let hpBgNode = SKShapeNode(rectOf: CGSize(width: 68, height: 8), cornerRadius: 4)
    private let hpFillNode = SKSpriteNode(color: .systemGreen, size: CGSize(width: 64, height: 5))
    private let nameLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    private let turnArrow = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let aimGuideRay = SKShapeNode()

    private var clothFrames: [SKTexture] = []
    private var faceFrames: [SKTexture] = []
    private var hairFrames: [SKTexture] = []
    private var headFrames: [SKTexture] = []
    private var armFrames: [SKTexture] = []

    private var currentAnim: ChibiAnimState = .stand
    private var animTick: Int = 0

    init(living: BattleLiving) {
        self.livingId = living.livingId
        super.init()

        auraRing.strokeColor = UIColor(red: 1.0, green: 0.82, blue: 0.25, alpha: 0.75)
        auraRing.fillColor = UIColor(red: 1.0, green: 0.78, blue: 0.15, alpha: 0.12)
        auraRing.lineWidth = 2.0
        auraRing.position = CGPoint(x: 0, y: 26)
        auraRing.isHidden = living.nimbus <= 0
        addChild(auraRing)

        addChild(flipContainer)

        let bodySize = CGSize(width: 114, height: 95)
        let bodyOffset = CGPoint(x: 0, y: 36)

        for wNode in [wingLeftNode, wingRightNode] {
            wNode.size = CGSize(width: 48, height: 54)
            wNode.zPosition = 1
            wNode.isHidden = true
            flipContainer.addChild(wNode)
        }
        wingLeftNode.anchorPoint = CGPoint(x: 0.9, y: 0.3)
        wingLeftNode.position = CGPoint(x: -8, y: 34)
        wingRightNode.anchorPoint = CGPoint(x: 0.9, y: 0.3)
        wingRightNode.xScale = -1
        wingRightNode.position = CGPoint(x: 4, y: 34)

        let layers: [(SKSpriteNode, CGFloat)] = [
            (clothNode, 2),
            (faceNode, 3),
            (hairNode, 4),
            (headNode, 5),
            (armNode, 6)
        ]
        for (node, z) in layers {
            node.size = bodySize
            node.position = bodyOffset
            node.zPosition = z
            flipContainer.addChild(node)
        }

        frostOverlay.fillColor = UIColor(red: 0.35, green: 0.82, blue: 1.0, alpha: 0.48)
        frostOverlay.strokeColor = UIColor.cyan
        frostOverlay.lineWidth = 2
        frostOverlay.position = CGPoint(x: 0, y: 34)
        frostOverlay.zPosition = 9
        frostOverlay.isHidden = true
        addChild(frostOverlay)

        hudContainer.zPosition = 15
        addChild(hudContainer)

        hpBgNode.fillColor = UIColor(white: 0.06, alpha: 0.8)
        hpBgNode.strokeColor = UIColor(white: 1.0, alpha: 0.3)
        hpBgNode.lineWidth = 1
        hpBgNode.position = CGPoint(x: 0, y: 84)
        hudContainer.addChild(hpBgNode)

        hpFillNode.anchorPoint = CGPoint(x: 0, y: 0.5)
        hpFillNode.position = CGPoint(x: -32, y: 84)
        hudContainer.addChild(hpFillNode)

        nameLabel.fontSize = 12
        nameLabel.verticalAlignmentMode = .bottom
        nameLabel.position = CGPoint(x: 0, y: 92)
        hudContainer.addChild(nameLabel)

        turnArrow.text = "▼"
        turnArrow.fontSize = 18
        turnArrow.fontColor = UIColor(red: 1.0, green: 0.85, blue: 0.2, alpha: 1.0)
        turnArrow.position = CGPoint(x: 0, y: 112)
        turnArrow.isHidden = true
        hudContainer.addChild(turnArrow)
        let bob = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 6, duration: 0.4),
            SKAction.moveBy(x: 0, y: -6, duration: 0.4)
        ])
        turnArrow.run(SKAction.repeatForever(bob))

        aimGuideRay.zPosition = 14
        aimGuideRay.isHidden = true
        addChild(aimGuideRay)

        if living.isPlayer {
            loadChibiLayers(for: living)
        } else {
            buildMonsterPlaceholder()
        }
        syncState(with: living, isCurrentTurn: false)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildMonsterPlaceholder() {
        let orb = SKShapeNode(circleOfRadius: 24)
        orb.fillColor = UIColor(red: 0.85, green: 0.25, blue: 0.3, alpha: 0.92)
        orb.strokeColor = .yellow
        orb.lineWidth = 2.5
        orb.position = CGPoint(x: 0, y: 28)
        flipContainer.addChild(orb)
    }

    private func loadChibiLayers(for living: BattleLiving) {
        let p = AssetManager.parseStyleParts(living.style, sex: living.sex)
        let s = p.sexFolder
        let hasHat = !p.head.isEmpty && p.head != "default"
        let hairSub = hasHat ? "a" : "b"

        AssetManager.shared.loadChibiGameFrames(
            relativePath: "/resource/v1.1/image/equip/\(s)/cloth/\(p.cloth)/1/game.png",
            fallbackPath: "/resource/v1.1/image/equip/\(s)/cloth/default/1/game.png"
        ) { [weak self] frames in
            guard let self = self, let frames = frames else { return }
            self.clothFrames = frames
            self.applyCurrentFrame()
        }

        AssetManager.shared.loadChibiGameFrames(
            relativePath: "/resource/v1.1/image/equip/\(s)/face/\(p.face)/1/game.png",
            fallbackPath: "/resource/v1.1/image/equip/\(s)/face/default/1/game.png"
        ) { [weak self] frames in
            guard let self = self, let frames = frames else { return }
            self.faceFrames = frames
            self.applyCurrentFrame()
        }

        AssetManager.shared.loadChibiGameFrames(
            relativePath: "/resource/v1.1/image/equip/\(s)/hair/\(p.hair)/1/\(hairSub)/game.png",
            fallbackPath: "/resource/v1.1/image/equip/\(s)/hair/default/1/\(hairSub)/game.png"
        ) { [weak self] frames in
            guard let self = self, let frames = frames else { return }
            self.hairFrames = frames
            self.applyCurrentFrame()
        }

        if hasHat {
            AssetManager.shared.loadChibiGameFrames(
                relativePath: "/resource/v1.1/image/equip/\(s)/head/\(p.head)/1/game.png"
            ) { [weak self] frames in
                guard let self = self, let frames = frames else { return }
                self.headFrames = frames
                self.applyCurrentFrame()
            }
        }

        var armPic = p.arm
        if armPic.isEmpty || armPic == "default", let tpl = AssetManager.shared.items[living.weaponId], !tpl.pic.isEmpty {
            armPic = tpl.pic
        }
        AssetManager.shared.loadChibiGameFrames(
            relativePath: "/resource/v1.1/image/arm/\(armPic)/1/1/game.png",
            fallbackPath: "/resource/v1.1/image/arm/axe/1/1/game.png"
        ) { [weak self] frames in
            guard let self = self, let frames = frames else { return }
            self.armFrames = frames
            self.applyCurrentFrame()
        }

        if !p.wing.isEmpty {
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/equip/wing/\(p.wing)/icon.png") { [weak self] img in
                guard let self = self, let cg = img?.cgImage else { return }
                let tex = SKTexture(cgImage: cg)
                self.wingLeftNode.texture = tex
                self.wingRightNode.texture = tex
                self.wingLeftNode.isHidden = false
                self.wingRightNode.isHidden = false
                let flapL = SKAction.sequence([
                    SKAction.rotate(toAngle: 0.28, duration: 0.32),
                    SKAction.rotate(toAngle: -0.15, duration: 0.32)
                ])
                let flapR = SKAction.sequence([
                    SKAction.rotate(toAngle: -0.28, duration: 0.32),
                    SKAction.rotate(toAngle: 0.15, duration: 0.32)
                ])
                self.wingLeftNode.run(SKAction.repeatForever(flapL))
                self.wingRightNode.run(SKAction.repeatForever(flapR))
            }
        }
    }

    func syncState(with living: BattleLiving, isCurrentTurn: Bool) {
        // In Gunny game.png, chibi naturally faces LEFT (-1), so xScale = -1 faces RIGHT (+1)!
        flipContainer.xScale = living.direction >= 0 ? -1.0 : 1.0
        nameLabel.text = living.name
        if living.isSelf {
            nameLabel.fontColor = UIColor(red: 1.0, green: 0.90, blue: 0.30, alpha: 1.0)
            hpFillNode.color = UIColor(red: 0.22, green: 0.92, blue: 0.42, alpha: 1.0)
        } else if living.team == GameSession.shared.selfLiving?.team {
            nameLabel.fontColor = UIColor(red: 0.45, green: 0.85, blue: 1.0, alpha: 1.0)
            hpFillNode.color = UIColor(red: 0.25, green: 0.75, blue: 1.0, alpha: 1.0)
        } else {
            nameLabel.fontColor = UIColor(red: 1.0, green: 0.45, blue: 0.45, alpha: 1.0)
            hpFillNode.color = UIColor(red: 0.96, green: 0.26, blue: 0.26, alpha: 1.0)
        }

        let ratio = max(0.0, min(1.0, CGFloat(living.blood) / CGFloat(max(1, living.maxBlood))))
        hpFillNode.size = CGSize(width: 64.0 * ratio, height: 5.0)
        frostOverlay.isHidden = !living.isFrozen
        alpha = living.isHidden ? (living.isSelf ? 0.55 : 0.08) : (living.isLiving ? 1.0 : 0.35)
        turnArrow.isHidden = !isCurrentTurn || !living.isLiving
        if !living.isLiving {
            playAnim(.dead)
        }
    }

    func updateAimRays(playerAngleDeg: Int, direction: Int, isSelfTurn: Bool, guide: AimGuideSolution?) {
        guard isSelfTurn else {
            aimGuideRay.isHidden = true
            return
        }
        aimGuideRay.isHidden = false
        let path = CGMutablePath()
        let dirSign: CGFloat = direction >= 0 ? 1.0 : -1.0
        let rad = CGFloat(playerAngleDeg) * .pi / 180.0
        let origin = CGPoint(x: 0, y: 28)
        let tip = CGPoint(x: origin.x + cos(rad) * 86.0 * dirSign, y: origin.y + sin(rad) * 86.0)
        path.move(to: origin)
        path.addLine(to: tip)

        if let g = guide, g.active {
            let gSign: CGFloat = g.direction >= 0 ? 1.0 : -1.0
            let gRad = CGFloat(g.angle) * .pi / 180.0
            let gTip = CGPoint(x: origin.x + cos(gRad) * 115.0 * gSign, y: origin.y + sin(gRad) * 115.0)
            path.move(to: origin)
            path.addLine(to: gTip)
        }

        aimGuideRay.path = path
        aimGuideRay.strokeColor = (guide?.active == true)
            ? UIColor(red: 0.25, green: 1.0, blue: 0.55, alpha: 0.9)
            : UIColor(red: 1.0, green: 0.85, blue: 0.25, alpha: 0.85)
        aimGuideRay.lineWidth = 2.2
    }

    func playAnim(_ state: ChibiAnimState) {
        if currentAnim != state {
            currentAnim = state
            animTick = 0
            applyCurrentFrame()
        }
    }

    func stepAnimationTick() {
        animTick += 1
        applyCurrentFrame()
        if currentAnim == .shoot && animTick > 8 {
            currentAnim = .stand
            animTick = 0
        } else if currentAnim == .hit && animTick > 6 {
            currentAnim = .stand
            animTick = 0
        }
    }

    private func applyCurrentFrame() {
        let standSeq = [0, 0, 0, 6, 7, 8, 9, 0]
        let walkSeq = [1, 2, 3, 4, 5]
        let shootSeq = [19, 20, 22, 23, 26, 27]
        let hitSeq = [12, 24, 25]
        let deadSeq = [16, 17, 18]

        let idx: Int
        switch currentAnim {
        case .stand: idx = standSeq[animTick % standSeq.count]
        case .walk: idx = walkSeq[animTick % walkSeq.count]
        case .shoot: idx = shootSeq[min(animTick, shootSeq.count - 1)]
        case .hit: idx = hitSeq[animTick % hitSeq.count]
        case .dead: idx = deadSeq[animTick % deadSeq.count]
        }

        if idx < clothFrames.count { clothNode.texture = clothFrames[idx] }
        if idx < faceFrames.count { faceNode.texture = faceFrames[idx] }
        if idx < hairFrames.count { hairNode.texture = hairFrames[idx] }
        if idx < headFrames.count { headNode.texture = headFrames[idx]; headNode.isHidden = false } else { headNode.isHidden = true }
        if idx < armFrames.count { armNode.texture = armFrames[idx] }
    }
}
