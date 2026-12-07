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
    private let isPlayer: Bool

    private let flipContainer = SKNode()
    private let wingLeftNode = SKSpriteNode()
    private let wingRightNode = SKSpriteNode()
    private let clothNode = SKSpriteNode()
    private let faceNode = SKSpriteNode()
    private let hairNode = SKSpriteNode()
    private let headNode = SKSpriteNode()
    private let armNode = SKSpriteNode()
    private let monsterSprite = SKSpriteNode()
    private var monsterFallbackOrb: SKShapeNode?
    private let auraRing = SKShapeNode(circleOfRadius: 34)
    private let frostOverlay = SKShapeNode(rectOf: CGSize(width: 56, height: 68), cornerRadius: 12)

    private let hudContainer = SKNode()
    private let hpBgNode = SKShapeNode(rectOf: CGSize(width: 68, height: 8), cornerRadius: 4)
    private let hpFillNode = SKSpriteNode(color: .systemGreen, size: CGSize(width: 64, height: 5))
    private let nameLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    private let turnArrow = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let aimSectorNode = SKShapeNode()
    private let aimTicksNode = SKShapeNode()
    private let aimGuideRay = SKShapeNode()
    private let aimGuideOverlayRay = SKShapeNode()

    private var clothFrames: [SKTexture] = []
    private var faceFrames: [SKTexture] = []
    private var hairFrames: [SKTexture] = []
    private var headFrames: [SKTexture] = []
    private var armFrames: [SKTexture] = []
    private var monsterActionFrames: [String: [SKTexture]] = [:]

    private var currentAnim: ChibiAnimState = .stand
    private var animTick: Int = 0

    init(living: BattleLiving) {
        self.livingId = living.livingId
        self.isPlayer = living.isPlayer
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

        aimSectorNode.zPosition = 13
        aimSectorNode.isHidden = true
        addChild(aimSectorNode)

        aimTicksNode.zPosition = 13.5
        aimTicksNode.isHidden = true
        addChild(aimTicksNode)

        aimGuideRay.zPosition = 14
        aimGuideRay.isHidden = true
        addChild(aimGuideRay)

        aimGuideOverlayRay.zPosition = 14.5
        aimGuideOverlayRay.isHidden = true
        addChild(aimGuideOverlayRay)

        if living.isPlayer {
            monsterSprite.isHidden = true
            loadChibiLayers(for: living)
        } else {
            for layer in [clothNode, faceNode, hairNode, headNode, armNode, wingLeftNode, wingRightNode] {
                layer.isHidden = true
            }
            monsterSprite.anchorPoint = CGPoint(x: 0.5, y: 0.0)
            monsterSprite.position = CGPoint(x: 0, y: -4)
            monsterSprite.zPosition = 3
            monsterSprite.isHidden = true
            flipContainer.addChild(monsterSprite)
            loadMonsterAssets(for: living)
        }
        syncState(with: living, isCurrentTurn: false)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func loadMonsterAssets(for living: BattleLiving) {
        let orb = SKShapeNode(circleOfRadius: 20)
        orb.fillColor = UIColor(red: 0.85, green: 0.25, blue: 0.3, alpha: 0.92)
        orb.strokeColor = .yellow
        orb.lineWidth = 2.0
        orb.position = CGPoint(x: 0, y: 24)
        flipContainer.addChild(orb)
        monsterFallbackOrb = orb

        let modelId = living.modelId.isEmpty ? "living\(max(1, abs(living.playerId)))" : living.modelId
        let actions = ["stand", "walk", "attack", "die"]
        for action in actions {
            AssetManager.shared.loadMonsterActionFrames(modelId: modelId, action: action) { [weak self] frames, _ in
                guard let self = self, let frames = frames, !frames.isEmpty else { return }
                self.monsterActionFrames[action] = frames
                if action == "stand", let first = frames.first {
                    self.monsterFallbackOrb?.isHidden = true
                    self.monsterFallbackOrb?.removeFromParent()
                    self.monsterFallbackOrb = nil
                    let sz = self.clampedMonsterSize(for: first)
                    self.monsterSprite.size = sz
                    self.monsterSprite.isHidden = false
                    self.hudContainer.position = CGPoint(x: 0, y: max(0, sz.height - 86))
                }
                self.applyCurrentFrame()
            }
        }
    }

    private func clampedMonsterSize(for tex: SKTexture) -> CGSize {
        let raw = tex.size()
        let rw = max(1.0, raw.width)
        let rh = max(1.0, raw.height)
        let aspect = rw / rh
        var w = rw
        var h = rh
        let maxDim = max(w, h)
        if maxDim > 148.0 {
            let s = 148.0 / maxDim
            w *= s
            h *= s
        } else if maxDim < 72.0 {
            let s = 72.0 / maxDim
            w *= s
            h *= s
        }
        if w > 148.0 {
            w = 148.0
            h = max(40.0, w / aspect)
        }
        if h > 148.0 {
            h = 148.0
            w = max(40.0, h * aspect)
        }
        return CGSize(width: w, height: h)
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

        if !p.wing.isEmpty && p.wing != "default" {
            AssetManager.shared.loadWingTextures(wingPic: p.wing) { [weak self] textures, fps in
                guard let self = self else { return }
                self.wingLeftNode.removeAction(forKey: "wingFrames")
                self.wingLeftNode.removeAction(forKey: "wingFlap")
                self.wingRightNode.removeAction(forKey: "wingFrames")
                self.wingRightNode.removeAction(forKey: "wingFlap")

                guard let textures = textures, let first = textures.first else {
                    self.wingLeftNode.isHidden = true
                    self.wingRightNode.isHidden = true
                    return
                }
                let raw = first.size()
                if raw.width > 0 && raw.height > 0 {
                    let maxDim: CGFloat = 58.0
                    let scale = maxDim / max(raw.width, raw.height)
                    let sz = CGSize(width: max(36, raw.width * scale), height: max(40, raw.height * scale))
                    self.wingLeftNode.size = sz
                    self.wingRightNode.size = sz
                }
                self.wingLeftNode.texture = first
                self.wingRightNode.texture = first
                self.wingLeftNode.xScale = 1.0
                self.wingRightNode.xScale = -1.0
                self.wingLeftNode.isHidden = false
                self.wingRightNode.isHidden = false

                if textures.count > 1 {
                    let dur = 1.0 / max(4.0, fps > 0 ? fps : 12.0)
                    let anim = SKAction.repeatForever(SKAction.animate(with: textures, timePerFrame: dur, resize: false, restore: false))
                    self.wingLeftNode.run(anim, withKey: "wingFrames")
                    self.wingRightNode.run(anim, withKey: "wingFrames")
                }

                let flapL = SKAction.repeatForever(SKAction.sequence([
                    SKAction.group([
                        SKAction.rotate(toAngle: 0.26, duration: 0.34, shortestUnitArc: true),
                        SKAction.scaleX(to: 1.04, duration: 0.34)
                    ]),
                    SKAction.group([
                        SKAction.rotate(toAngle: -0.14, duration: 0.34, shortestUnitArc: true),
                        SKAction.scaleX(to: 0.86, duration: 0.34)
                    ])
                ]))
                let flapR = SKAction.repeatForever(SKAction.sequence([
                    SKAction.group([
                        SKAction.rotate(toAngle: -0.26, duration: 0.34, shortestUnitArc: true),
                        SKAction.scaleX(to: -1.04, duration: 0.34)
                    ]),
                    SKAction.group([
                        SKAction.rotate(toAngle: 0.14, duration: 0.34, shortestUnitArc: true),
                        SKAction.scaleX(to: -0.86, duration: 0.34)
                    ])
                ]))
                self.wingLeftNode.run(flapL, withKey: "wingFlap")
                self.wingRightNode.run(flapR, withKey: "wingFlap")
            }
        } else {
            wingLeftNode.isHidden = true
            wingRightNode.isHidden = true
            wingLeftNode.removeAllActions()
            wingRightNode.removeAllActions()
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

    func applyTerrainSlope(degrees: CGFloat) {
        let clamped = max(-22.0, min(22.0, degrees))
        let targetRad = -clamped * .pi / 180.0
        flipContainer.removeAction(forKey: "slopeTilt")
        flipContainer.run(SKAction.rotate(toAngle: targetRad, duration: 0.12, shortestUnitArc: true), withKey: "slopeTilt")
    }

    func showSpeechBubble(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        childNode(withName: "speechBubble")?.removeFromParent()

        let bubbleRoot = SKNode()
        bubbleRoot.name = "speechBubble"
        bubbleRoot.zPosition = 28
        let hudOffset = hudContainer.position.y

        let label = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        label.text = trimmed
        label.fontSize = 12
        label.fontColor = UIColor(red: 0.12, green: 0.10, blue: 0.06, alpha: 1.0)
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        label.numberOfLines = 0
        label.preferredMaxLayoutWidth = 185
        label.lineBreakMode = .byWordWrapping

        let textRect = label.frame
        let boxW = max(68.0, textRect.width + 20.0)
        let boxH = max(30.0, textRect.height + 14.0)

        let bg = SKShapeNode(rectOf: CGSize(width: boxW, height: boxH), cornerRadius: 10)
        bg.fillColor = UIColor(red: 1.0, green: 0.99, blue: 0.93, alpha: 0.96)
        bg.strokeColor = UIColor(red: 0.72, green: 0.52, blue: 0.14, alpha: 0.95)
        bg.lineWidth = 1.8
        bubbleRoot.addChild(bg)
        bubbleRoot.position = CGPoint(x: 0, y: hudOffset + 124.0 + boxH * 0.5)

        let tailPath = CGMutablePath()
        tailPath.move(to: CGPoint(x: -6, y: -boxH * 0.5 + 1))
        tailPath.addLine(to: CGPoint(x: 6, y: -boxH * 0.5 + 1))
        tailPath.addLine(to: CGPoint(x: 0, y: -boxH * 0.5 - 8))
        tailPath.closeSubpath()
        let tail = SKShapeNode(path: tailPath)
        tail.fillColor = bg.fillColor
        tail.strokeColor = bg.strokeColor
        tail.lineWidth = 1.4
        bubbleRoot.addChild(tail)

        label.zPosition = 1
        bubbleRoot.addChild(label)
        addChild(bubbleRoot)

        bubbleRoot.setScale(0.65)
        bubbleRoot.alpha = 0
        bubbleRoot.run(SKAction.sequence([
            SKAction.group([
                SKAction.fadeIn(withDuration: 0.14),
                SKAction.sequence([
                    SKAction.scale(to: 1.06, duration: 0.12),
                    SKAction.scale(to: 1.0, duration: 0.08)
                ])
            ]),
            SKAction.wait(forDuration: 2.85),
            SKAction.fadeOut(withDuration: 0.35),
            SKAction.removeFromParent()
        ]))
        GunnySoundManager.shared.playBossSpeechTick()
    }

    func updateAimRays(playerAngleDeg: Int, direction: Int, isSelfTurn: Bool, guide: AimGuideSolution?) {
        guard isSelfTurn else {
            aimSectorNode.isHidden = true
            aimTicksNode.isHidden = true
            aimGuideRay.isHidden = true
            aimGuideOverlayRay.isHidden = true
            return
        }
        let origin = CGPoint(x: 0, y: 28)

        let wpn = GameSession.shared.equippedWeaponTemplate
        let minDeg = CGFloat(wpn?.p5 ?? 20)
        let maxDeg = max(minDeg, CGFloat(wpn?.p6 ?? 65))
        let minRad = minDeg * .pi / 180.0
        let maxRad = maxDeg * .pi / 180.0
        let sectorRadius: CGFloat = 82.0

        let sectorPath = CGMutablePath()
        sectorPath.move(to: origin)
        if direction >= 0 {
            sectorPath.addArc(center: origin, radius: sectorRadius, startAngle: minRad, endAngle: maxRad, clockwise: false)
        } else {
            sectorPath.addArc(center: origin, radius: sectorRadius, startAngle: .pi - maxRad, endAngle: .pi - minRad, clockwise: false)
        }
        sectorPath.closeSubpath()
        aimSectorNode.path = sectorPath
        aimSectorNode.fillColor = UIColor(red: 1.0, green: 0.78, blue: 0.22, alpha: 0.18)
        aimSectorNode.strokeColor = UIColor(red: 1.0, green: 0.68, blue: 0.14, alpha: 0.85)
        aimSectorNode.lineWidth = 1.6
        aimSectorNode.isHidden = false

        // Degree scale ticks along outer arc (every 5°, major ticks every 15°)
        let ticksPath = CGMutablePath()
        let startTick = Int(ceil(Double(minDeg) / 5.0)) * 5
        let endTick = Int(floor(Double(maxDeg) / 5.0)) * 5
        let dirSign: CGFloat = direction >= 0 ? 1.0 : -1.0
        if startTick <= endTick {
            for deg in stride(from: startTick, through: endTick, by: 5) {
                let rad = CGFloat(deg) * .pi / 180.0
                let isMajor = (deg % 15 == 0)
                let innerR = sectorRadius - (isMajor ? 8.0 : 4.5)
                let pOut = CGPoint(x: origin.x + cos(rad) * sectorRadius * dirSign, y: origin.y + sin(rad) * sectorRadius)
                let pIn = CGPoint(x: origin.x + cos(rad) * innerR * dirSign, y: origin.y + sin(rad) * innerR)
                ticksPath.move(to: pIn)
                ticksPath.addLine(to: pOut)
            }
        }
        aimTicksNode.path = ticksPath
        aimTicksNode.strokeColor = UIColor(red: 1.0, green: 0.90, blue: 0.45, alpha: 0.72)
        aimTicksNode.lineWidth = 1.1
        aimTicksNode.isHidden = false

        // Long primary needle ray
        aimGuideRay.isHidden = false
        let rayPath = CGMutablePath()
        let rad = CGFloat(playerAngleDeg) * .pi / 180.0
        let tip = CGPoint(x: origin.x + cos(rad) * 104.0 * dirSign, y: origin.y + sin(rad) * 104.0)
        rayPath.move(to: origin)
        rayPath.addLine(to: tip)
        aimGuideRay.path = rayPath
        aimGuideRay.strokeColor = UIColor(red: 1.0, green: 0.78, blue: 0.16, alpha: 0.96)
        aimGuideRay.lineWidth = 2.6
        aimGuideRay.glowWidth = 1.2

        if let g = guide, g.active {
            let gSign: CGFloat = g.direction >= 0 ? 1.0 : -1.0
            let gRad = CGFloat(g.angle) * .pi / 180.0
            let gTip = CGPoint(x: origin.x + cos(gRad) * 126.0 * gSign, y: origin.y + sin(gRad) * 126.0)
            let gPath = CGMutablePath()
            gPath.move(to: origin)
            gPath.addLine(to: gTip)
            aimGuideOverlayRay.path = gPath
            aimGuideOverlayRay.strokeColor = UIColor(red: 0.25, green: 1.0, blue: 0.55, alpha: 0.92)
            aimGuideOverlayRay.lineWidth = 2.2
            aimGuideOverlayRay.glowWidth = 1.0
            aimGuideOverlayRay.isHidden = false
        } else {
            aimGuideOverlayRay.isHidden = true
        }
    }

    func showFloatingDamage(amount: Int, isCrit: Bool, isHeal: Bool) {
        let absAmount = max(0, abs(amount))
        let digits = String(absAmount)
        let prefix = isHeal ? "bloodnuma" : (isCrit ? "bloodnuma" : "bloodnum")

        let floatRoot = SKNode()
        floatRoot.zPosition = 32
        floatRoot.position = CGPoint(x: CGFloat.random(in: -10...10), y: hudContainer.position.y + 112.0)

        var digitSprites: [SKSpriteNode] = []
        var allFound = !digits.isEmpty
        for ch in digits {
            let key = "native_ui/game/asset.game.\(prefix)\(ch)asset.png"
            if let img = AssetManager.shared.swfImage(key), let cg = img.cgImage {
                let tex = SKTexture(cgImage: cg)
                tex.filteringMode = .linear
                let sprite = SKSpriteNode(texture: tex)
                let rawSz = img.size
                let targetH: CGFloat = isCrit ? 28.0 : 22.0
                let scale = rawSz.height > 0 ? (targetH / rawSz.height) : 1.0
                sprite.size = CGSize(width: max(12.0, rawSz.width * scale), height: targetH)
                if isHeal {
                    sprite.color = UIColor(red: 0.25, green: 1.0, blue: 0.45, alpha: 1.0)
                    sprite.colorBlendFactor = 0.65
                }
                digitSprites.append(sprite)
            } else {
                allFound = false
                break
            }
        }

        if allFound && !digitSprites.isEmpty {
            let signLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            signLabel.text = isHeal ? "+" : "-"
            signLabel.fontSize = isCrit ? 24 : 20
            signLabel.fontColor = isHeal
                ? UIColor(red: 0.28, green: 0.98, blue: 0.45, alpha: 1.0)
                : (isCrit ? UIColor(red: 1.0, green: 0.88, blue: 0.22, alpha: 1.0) : UIColor(red: 1.0, green: 0.30, blue: 0.24, alpha: 1.0))
            signLabel.verticalAlignmentMode = .center
            signLabel.horizontalAlignmentMode = .center

            let signWidth: CGFloat = 14.0
            let kerningOverlap: CGFloat = 2.0
            let digitsTotalW = digitSprites.reduce(CGFloat(0)) { $0 + $1.size.width } - CGFloat(max(0, digitSprites.count - 1)) * kerningOverlap
            let totalW = signWidth + digitsTotalW
            var cursorX = -totalW * 0.5 + signWidth * 0.5

            signLabel.position = CGPoint(x: cursorX, y: 0)
            floatRoot.addChild(signLabel)
            cursorX += signWidth * 0.5

            for sp in digitSprites {
                sp.position = CGPoint(x: cursorX + sp.size.width * 0.5, y: 0)
                floatRoot.addChild(sp)
                cursorX += sp.size.width - kerningOverlap
            }

            if isCrit {
                let critTag = SKLabelNode(fontNamed: "AvenirNext-Heavy")
                critTag.text = "💥 BẠO!"
                critTag.fontSize = 14
                critTag.fontColor = UIColor(red: 1.0, green: 0.92, blue: 0.25, alpha: 1.0)
                critTag.verticalAlignmentMode = .bottom
                critTag.position = CGPoint(x: 0, y: 16)
                floatRoot.addChild(critTag)
            }
        } else {
            let lbl = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            lbl.text = isHeal ? "+\(absAmount)" : (isCrit ? "💥 BẠO -\(absAmount)" : "-\(absAmount)")
            lbl.fontSize = isCrit ? 23 : 19
            lbl.fontColor = isHeal
                ? .systemGreen
                : (isCrit ? .systemYellow : UIColor(red: 1.0, green: 0.28, blue: 0.24, alpha: 1.0))
            lbl.verticalAlignmentMode = .center
            floatRoot.addChild(lbl)
        }

        addChild(floatRoot)
        let peakScale: CGFloat = isCrit ? 1.42 : 1.18
        let settleScale: CGFloat = isCrit ? 1.28 : 1.0
        floatRoot.setScale(0.45)
        floatRoot.run(SKAction.sequence([
            SKAction.group([
                SKAction.sequence([
                    SKAction.scale(to: peakScale, duration: 0.12),
                    SKAction.scale(to: settleScale, duration: 0.10)
                ]),
                SKAction.moveBy(x: 0, y: 58, duration: 0.92),
                SKAction.sequence([
                    SKAction.wait(forDuration: 0.52),
                    SKAction.fadeOut(withDuration: 0.40)
                ])
            ]),
            SKAction.removeFromParent()
        ]))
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
        let shootLimit = isPlayer ? 8 : max(8, (monsterActionFrames["attack"]?.count ?? 8))
        if currentAnim == .shoot && animTick > shootLimit {
            currentAnim = .stand
            animTick = 0
        } else if currentAnim == .hit && animTick > 6 {
            currentAnim = .stand
            animTick = 0
        }
    }

    private func applyCurrentFrame() {
        if !isPlayer {
            let actionKey: String
            switch currentAnim {
            case .stand, .hit: actionKey = "stand"
            case .walk: actionKey = "walk"
            case .shoot: actionKey = "attack"
            case .dead: actionKey = "die"
            }
            let frames = monsterActionFrames[actionKey] ?? monsterActionFrames["stand"] ?? []
            guard !frames.isEmpty else { return }
            let idx: Int
            if currentAnim == .dead || currentAnim == .shoot {
                idx = min(animTick, frames.count - 1)
            } else {
                idx = animTick % frames.count
            }
            let tex = frames[idx]
            monsterSprite.texture = tex
            monsterSprite.size = clampedMonsterSize(for: tex)
            return
        }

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
