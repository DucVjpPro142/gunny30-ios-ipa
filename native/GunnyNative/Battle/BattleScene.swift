import UIKit
import SpriteKit

final class BattleScene: SKScene {
    let terrain = DestructibleTerrainNode()
    let worldCam = SKCameraNode()

    private var livingNodes: [Int: CharacterSpriteNode] = [:]
    private var lastAnimStepTime: TimeInterval = 0
    private var isFollowingProjectile = false

    var localGunAngle: Int = 35
    var aimGuide: AimGuideSolution?

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(red: 0.05, green: 0.08, blue: 0.15, alpha: 1.0)
        addChild(terrain)
        camera = worldCam
        addChild(worldCam)
    }

    func setupBattleWorld(mapId: Int, livings: [Int: BattleLiving], activeTurnId: Int) {
        for (_, node) in livingNodes {
            node.removeFromParent()
        }
        livingNodes.removeAll()

        terrain.loadMap(mapId: mapId) { [weak self] in
            guard let self = self else { return }
            for (_, lv) in livings {
                self.upsertLiving(lv, activeTurnId: activeTurnId)
            }
            if let me = GameSession.shared.selfLiving {
                self.focusCamera(onGunnyPoint: me.pos, animated: false)
            } else {
                self.worldCam.position = CGPoint(x: self.terrain.worldWidth / 2, y: self.terrain.worldHeight / 2)
            }
            let fitScale = max(0.65, min(1.35, CGFloat(self.terrain.worldHeight) / max(375.0, self.size.height * 1.15)))
            self.worldCam.setScale(fitScale)
        }
    }

    func upsertLiving(_ lv: BattleLiving, activeTurnId: Int) {
        let scenePt = terrain.toScenePoint(lv.pos)
        let isTurn = (lv.livingId == activeTurnId)
        if let existing = livingNodes[lv.livingId] {
            existing.run(SKAction.move(to: scenePt, duration: 0.10))
            existing.syncState(with: lv, isCurrentTurn: isTurn)
            if lv.isSelf {
                existing.updateAimRays(playerAngleDeg: localGunAngle, direction: lv.direction, isSelfTurn: isTurn, guide: aimGuide)
            }
        } else {
            let node = CharacterSpriteNode(living: lv)
            node.position = scenePt
            node.zPosition = lv.isSelf ? 12 : 10
            addChild(node)
            livingNodes[lv.livingId] = node
            node.syncState(with: lv, isCurrentTurn: isTurn)
            if lv.isSelf {
                node.updateAimRays(playerAngleDeg: localGunAngle, direction: lv.direction, isSelfTurn: isTurn, guide: aimGuide)
            }
        }
    }

    func refreshAimOverlay() {
        guard let me = GameSession.shared.selfLiving,
              let node = livingNodes[me.livingId] else { return }
        let isMyTurn = (GameSession.shared.currentTurnLivingId == me.livingId)
        node.updateAimRays(playerAngleDeg: localGunAngle, direction: me.direction, isSelfTurn: isMyTurn, guide: aimGuide)
    }

    func focusCamera(onGunnyPoint gpt: CGPoint, animated: Bool = true) {
        let target = clampCameraTarget(terrain.toScenePoint(gpt))
        if animated {
            worldCam.removeAction(forKey: "camMove")
            worldCam.run(SKAction.move(to: target, duration: 0.28), withKey: "camMove")
        } else {
            worldCam.position = target
        }
    }

    func panCamera(deltaView: CGPoint) {
        guard !isFollowingProjectile else { return }
        let sc = worldCam.xScale
        let next = CGPoint(
            x: worldCam.position.x - deltaView.x * sc,
            y: worldCam.position.y + deltaView.y * sc
        )
        worldCam.position = clampCameraTarget(next)
    }

    func zoomCamera(scaleFactor: CGFloat) {
        let nextScale = max(0.45, min(1.85, worldCam.xScale / max(0.2, scaleFactor)))
        worldCam.setScale(nextScale)
        worldCam.position = clampCameraTarget(worldCam.position)
    }

    private func clampCameraTarget(_ pt: CGPoint) -> CGPoint {
        let halfW = (size.width * worldCam.xScale) * 0.5
        let halfH = (size.height * worldCam.yScale) * 0.5
        let w = CGFloat(terrain.worldWidth)
        let h = CGFloat(terrain.worldHeight)
        let minX = min(halfW, w * 0.5)
        let maxX = max(w - halfW, w * 0.5)
        let minY = min(halfH, h * 0.5)
        let maxY = max(h - halfH, h * 0.5)
        return CGPoint(x: max(minX, min(maxX, pt.x)), y: max(minY, min(maxY, pt.y)))
    }

    func stepLocalWalk(direction: Int) {
        guard var me = GameSession.shared.selfLiving,
              me.isLiving,
              !me.isFrozen,
              GameSession.shared.currentTurnLivingId == me.livingId else { return }

        let stepPx = direction < 0 ? -5 : 5
        if let nextPt = terrain.findStepPosition(fromX: Int(me.pos.x), fromY: Int(me.pos.y), deltaX: stepPx) {
            me.pos = nextPt
            me.direction = direction < 0 ? -1 : 1
            livingNodes[me.livingId]?.playAnim(.walk)
            upsertLiving(me, activeTurnId: GameSession.shared.currentTurnLivingId)
            GameSession.shared.sendBattleMove(x: Int(nextPt.x), y: Int(nextPt.y), dir: me.direction, isMoving: true)
        }
    }

    func stopLocalWalk() {
        guard let me = GameSession.shared.selfLiving else { return }
        livingNodes[me.livingId]?.playAnim(.stand)
        GameSession.shared.sendBattleMove(x: Int(me.pos.x), y: Int(me.pos.y), dir: me.direction, isMoving: false)
    }

    func playBombs(shooterId: Int, flights: [BombFlight]) {
        livingNodes[shooterId]?.playAnim(.shoot)
        guard !flights.isEmpty else { return }

        isFollowingProjectile = true
        for (idx, bomb) in flights.enumerated() {
            let delay = Double(idx) * 0.14
            run(SKAction.sequence([
                SKAction.wait(forDuration: delay),
                SKAction.run { [weak self] in
                    self?.launchSingleBomb(bomb, isPrimaryCameraTarget: idx == flights.count - 1)
                }
            ]))
        }
    }

    private func launchSingleBomb(_ bomb: BombFlight, isPrimaryCameraTarget: Bool) {
        let startGunny = CGPoint(x: bomb.startX, y: bomb.startY)
        var endGunny = CGPoint(x: bomb.startX + bomb.vx * 2.0, y: bomb.startY + 200)
        var flightMs = 900

        for act in bomb.actions {
            if act.type == 2 || act.type == 6 { // BOMB or TRANSLATE
                endGunny = CGPoint(x: CGFloat(act.p1), y: CGFloat(act.p2))
                flightMs = max(280, act.timeMs)
                break
            } else if act.type == 4 { // FLY_OUT
                endGunny = CGPoint(x: bomb.startX + bomb.vx * 4.5, y: CGFloat(terrain.worldHeight + 120))
                flightMs = max(450, act.timeMs)
                break
            }
        }

        let duration = max(0.30, min(1.85, Double(flightMs) / 1000.0))
        let p0 = terrain.toScenePoint(startGunny)
        let p2 = terrain.toScenePoint(endGunny)
        let apexLift = max(65.0, abs(p2.x - p0.x) * 0.32 + max(0, -bomb.vy) * 0.45)
        let p1 = CGPoint(x: (p0.x + p2.x) * 0.5, y: max(p0.y, p2.y) + apexLift)

        let proj = SKShapeNode(circleOfRadius: 8)
        proj.fillColor = UIColor(red: 1.0, green: 0.88, blue: 0.25, alpha: 1.0)
        proj.strokeColor = UIColor(red: 1.0, green: 0.38, blue: 0.12, alpha: 1.0)
        proj.lineWidth = 3
        proj.glowWidth = 5
        proj.position = p0
        proj.zPosition = 22
        addChild(proj)

        var lastTrailTick = 0
        let flyAction = SKAction.customAction(withDuration: duration) { [weak self] node, elapsed in
            guard let self = self else { return }
            let t = max(0, min(1, elapsed / CGFloat(duration)))
            let inv = 1.0 - t
            let x = inv * inv * p0.x + 2 * inv * t * p1.x + t * t * p2.x
            let y = inv * inv * p0.y + 2 * inv * t * p1.y + t * t * p2.y
            node.position = CGPoint(x: x, y: y)

            let tick = Int(t * 24)
            if tick > lastTrailTick {
                lastTrailTick = tick
                let dot = SKShapeNode(circleOfRadius: 4)
                dot.fillColor = UIColor(red: 1.0, green: 0.65, blue: 0.18, alpha: 0.7)
                dot.strokeColor = .clear
                dot.position = node.position
                dot.zPosition = 20
                self.addChild(dot)
                dot.run(SKAction.sequence([
                    SKAction.group([SKAction.fadeOut(withDuration: 0.28), SKAction.scale(to: 0.2, duration: 0.28)]),
                    SKAction.removeFromParent()
                ]))
            }

            if isPrimaryCameraTarget {
                self.worldCam.position = self.clampCameraTarget(node.position)
            }
        }

        proj.run(SKAction.sequence([
            flyAction,
            SKAction.run { [weak self] in
                self?.applyBombImpact(bomb, impactGunny: endGunny, releaseCamera: isPrimaryCameraTarget)
            },
            SKAction.removeFromParent()
        ]))
    }

    private func applyBombImpact(_ bomb: BombFlight, impactGunny: CGPoint, releaseCamera: Bool) {
        let ballMeta = AssetManager.shared.balls[bomb.ballId]
        let hasBomb = bomb.actions.contains(where: { $0.type == 2 })

        if hasBomb {
            let impactScene = terrain.toScenePoint(impactGunny)
            spawnExplosionEffect(at: impactScene, radius: CGFloat(ballMeta?.radii ?? 48))
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()

            if bomb.isHole {
                terrain.digCrater(
                    gunnyX: impactGunny.x,
                    gunnyY: impactGunny.y,
                    craterId: ballMeta?.craterId ?? 101,
                    fallbackRadius: CGFloat(ballMeta?.radii ?? 45)
                )
            }
        }

        for act in bomb.actions {
            switch act.type {
            case 5: // KILL_PLAYER (p1=livingId, p2=damage, p3=crit, p4=newBlood)
                let lid = act.p1
                let dmg = act.p2
                let isCrit = act.p3 == 2
                let newHp = max(0, act.p4)
                if let existingLv = GameSession.shared.livings[lid] {
                    var lv = existingLv
                    lv.blood = newHp
                    if newHp == 0 { lv.isLiving = false }
                    GameSession.shared.updateBattleLiving(lv)
                    livingNodes[lid]?.playAnim(newHp > 0 ? .hit : .dead)
                    upsertLiving(lv, activeTurnId: GameSession.shared.currentTurnLivingId)
                    if let pos = livingNodes[lid]?.position {
                        spawnFloatingNumber(text: isCrit ? "-\(dmg) BẠO!" : "-\(dmg)", color: isCrit ? .systemYellow : .systemRed, at: pos)
                    }
                }
            case 6: // TRANSLATE (Airplane teleport)
                for (lid, existingLv) in GameSession.shared.livings where lid == GameSession.shared.currentTurnLivingId {
                    var lv = existingLv
                    lv.pos = CGPoint(x: act.p1, y: act.p2)
                    GameSession.shared.updateBattleLiving(lv)
                    upsertLiving(lv, activeTurnId: GameSession.shared.currentTurnLivingId)
                }
            case 7: // FORZEN
                if let existingLv = GameSession.shared.livings[act.p1] {
                    var lv = existingLv
                    lv.isFrozen = true
                    GameSession.shared.updateBattleLiving(lv)
                    upsertLiving(lv, activeTurnId: GameSession.shared.currentTurnLivingId)
                }
            case 11: // CURE
                if let existingLv = GameSession.shared.livings[act.p1] {
                    var lv = existingLv
                    lv.blood = max(0, act.p2)
                    GameSession.shared.updateBattleLiving(lv)
                    upsertLiving(lv, activeTurnId: GameSession.shared.currentTurnLivingId)
                    if let pos = livingNodes[act.p1]?.position {
                        spawnFloatingNumber(text: "+\(act.p3)", color: .systemGreen, at: pos)
                    }
                }
            default:
                break
            }
        }

        // Settle any living standing above carved hole
        for (_, existingLv) in GameSession.shared.livings where existingLv.isLiving {
            var lv = existingLv
            if let settled = terrain.findStepPosition(fromX: Int(lv.pos.x), fromY: Int(lv.pos.y), deltaX: 0) {
                if abs(settled.y - lv.pos.y) > 2 {
                    lv.pos = settled
                    GameSession.shared.updateBattleLiving(lv)
                    upsertLiving(lv, activeTurnId: GameSession.shared.currentTurnLivingId)
                }
            }
        }

        if releaseCamera {
            run(SKAction.sequence([
                SKAction.wait(forDuration: 0.45),
                SKAction.run { [weak self] in
                    self?.isFollowingProjectile = false
                    let activeId = GameSession.shared.currentTurnLivingId
                    if let active = GameSession.shared.livings[activeId] {
                        self?.focusCamera(onGunnyPoint: active.pos)
                    }
                }
            ]))
        }
    }

    private func spawnExplosionEffect(at pos: CGPoint, radius: CGFloat) {
        let ring = SKShapeNode(circleOfRadius: max(18, radius * 0.4))
        ring.position = pos
        ring.fillColor = UIColor(red: 1.0, green: 0.72, blue: 0.18, alpha: 0.85)
        ring.strokeColor = UIColor(red: 1.0, green: 0.25, blue: 0.08, alpha: 1.0)
        ring.lineWidth = 4
        ring.glowWidth = 8
        ring.zPosition = 25
        addChild(ring)
        ring.run(SKAction.sequence([
            SKAction.group([
                SKAction.scale(to: 2.6, duration: 0.26),
                SKAction.fadeOut(withDuration: 0.26)
            ]),
            SKAction.removeFromParent()
        ]))
    }

    private func spawnFloatingNumber(text: String, color: UIColor, at pos: CGPoint) {
        let lbl = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        lbl.text = text
        lbl.fontSize = 20
        lbl.fontColor = color
        lbl.position = CGPoint(x: pos.x, y: pos.y + 72)
        lbl.zPosition = 30
        addChild(lbl)
        lbl.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 0, y: 54, duration: 0.85),
                SKAction.sequence([SKAction.wait(forDuration: 0.45), SKAction.fadeOut(withDuration: 0.40)])
            ]),
            SKAction.removeFromParent()
        ]))
    }

    override func update(_ currentTime: TimeInterval) {
        if currentTime - lastAnimStepTime >= 0.10 {
            lastAnimStepTime = currentTime
            for (_, node) in livingNodes {
                node.stepAnimationTick()
            }
        }
    }
}
