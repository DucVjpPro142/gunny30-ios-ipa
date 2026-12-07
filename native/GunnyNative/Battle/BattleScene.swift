import UIKit
import SpriteKit

final class BattleScene: SKScene {
    let terrain = DestructibleTerrainNode()
    let worldCam = SKCameraNode()

    private var livingNodes: [Int: CharacterSpriteNode] = [:]
    private var lastAnimStepTime: TimeInterval = 0
    private var isFollowingProjectile = false
    private var lastReportedViewport: CGRect = .zero

    var localGunAngle: Int = 35
    var aimGuide: AimGuideSolution?

    var onViewportChanged: ((CGRect, CGSize) -> Void)?
    var onLocalEnergyChanged: ((Double, Double) -> Void)?

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(red: 0.05, green: 0.08, blue: 0.15, alpha: 1.0)
        addChild(terrain)
        camera = worldCam
        addChild(worldCam)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        worldCam.position = clampCameraTarget(worldCam.position)
        notifyViewportChanged(force: true)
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
            self.worldCam.position = self.clampCameraTarget(self.worldCam.position)
            self.notifyViewportChanged(force: true)
        }
    }

    func upsertLiving(_ lv: BattleLiving, activeTurnId: Int) {
        let scenePt = terrain.toScenePoint(lv.pos)
        let isTurn = (lv.livingId == activeTurnId)
        if let existing = livingNodes[lv.livingId] {
            existing.run(SKAction.move(to: scenePt, duration: 0.08), withKey: "moveAction")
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
            node.applyTerrainSlope(degrees: terrain.terrainTiltDegrees(at: lv.pos))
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
            notifyViewportChanged(force: true)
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
        notifyViewportChanged()
    }

    func zoomCamera(scaleFactor: CGFloat) {
        let nextScale = max(0.45, min(1.85, worldCam.xScale / max(0.2, scaleFactor)))
        worldCam.setScale(nextScale)
        worldCam.position = clampCameraTarget(worldCam.position)
        notifyViewportChanged()
    }

    private func notifyViewportChanged(force: Bool = false) {
        let visW = size.width * worldCam.xScale
        let visH = size.height * worldCam.yScale
        let camLeft = worldCam.position.x - visW * 0.5
        let camTopSK = worldCam.position.y + visH * 0.5
        let camTopGunny = CGFloat(terrain.worldHeight) - camTopSK
        let rect = CGRect(x: camLeft, y: camTopGunny, width: visW, height: visH)
        if force || abs(rect.origin.x - lastReportedViewport.origin.x) > 0.5 ||
            abs(rect.origin.y - lastReportedViewport.origin.y) > 0.5 ||
            abs(rect.width - lastReportedViewport.width) > 0.5 ||
            abs(rect.height - lastReportedViewport.height) > 0.5 {
            lastReportedViewport = rect
            let worldSz = CGSize(width: terrain.worldWidth, height: terrain.worldHeight)
            onViewportChanged?(rect, worldSz)
        }
    }

    private func shakeCamera(intensity: CGFloat) {
        worldCam.removeAction(forKey: "camShake")
        let steps: [(CGFloat, CGFloat)] = [
            (intensity, intensity * 0.65),
            (-intensity * 1.8, -intensity * 1.25),
            (intensity * 1.4, intensity * 0.95),
            (-intensity * 0.9, -intensity * 0.55),
            (intensity * 0.3, intensity * 0.20)
        ]
        var actions: [SKAction] = []
        for (dx, dy) in steps {
            actions.append(SKAction.moveBy(x: dx, y: dy, duration: 0.032))
        }
        actions.append(SKAction.run { [weak self] in
            guard let self = self else { return }
            self.worldCam.position = self.clampCameraTarget(self.worldCam.position)
        })
        worldCam.run(SKAction.sequence(actions), withKey: "camShake")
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
        guard me.energy >= 2.5 else {
            livingNodes[me.livingId]?.playAnim(.stand)
            return
        }

        let stepPx = direction < 0 ? -5 : 5
        if let nextPt = terrain.findStepPosition(fromX: Int(me.pos.x), fromY: Int(me.pos.y), deltaX: stepPx) {
            me.pos = nextPt
            me.direction = direction < 0 ? -1 : 1
            me.energy = max(0, me.energy - 2.5)
            GameSession.shared.updateBattleLiving(me)
            onLocalEnergyChanged?(me.energy, me.maxEnergy)
            GunnySoundManager.shared.playFootstep()
            livingNodes[me.livingId]?.playAnim(.walk)
            livingNodes[me.livingId]?.applyTerrainSlope(degrees: terrain.terrainTiltDegrees(at: nextPt))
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
        let ballMeta = AssetManager.shared.balls[bomb.ballId]
        let shootSoundId = (ballMeta?.shootSound).flatMap { $0.isEmpty ? nil : $0 } ?? "021"
        GunnySoundManager.shared.play(id: shootSoundId)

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

        // Muzzle flash sprite
        let muzzleAngle = atan2(p1.y - p0.y, p1.x - p0.x)
        AssetManager.shared.loadShootMuzzleFrames(ballId: bomb.ballId) { [weak self] frames, fps in
            guard let self = self, let frames = frames, let first = frames.first else { return }
            let muzzle = SKSpriteNode(texture: first)
            let raw = first.size()
            if raw.width > 0 && raw.height > 0 {
                let scale = min(1.0, 88.0 / max(raw.width, raw.height))
                muzzle.size = CGSize(width: max(36, raw.width * scale), height: max(36, raw.height * scale))
            } else {
                muzzle.size = CGSize(width: 68, height: 68)
            }
            muzzle.position = p0
            muzzle.zRotation = muzzleAngle
            muzzle.zPosition = 23
            self.addChild(muzzle)
            let dur = 1.0 / max(8.0, fps > 0 ? fps : 18.0)
            let anim = frames.count > 1
                ? SKAction.animate(with: frames, timePerFrame: dur, resize: false, restore: false)
                : SKAction.group([SKAction.scale(to: 1.25, duration: 0.16), SKAction.fadeOut(withDuration: 0.16)])
            muzzle.run(SKAction.sequence([anim, SKAction.removeFromParent()]))
        }

        // Authentic projectile sprite with glow dot fallback until frames load
        let proj = SKSpriteNode(color: .clear, size: CGSize(width: 44, height: 44))
        proj.position = p0
        proj.zPosition = 22
        addChild(proj)

        let fallbackDot = SKShapeNode(circleOfRadius: 7)
        fallbackDot.fillColor = UIColor(red: 1.0, green: 0.85, blue: 0.25, alpha: 1.0)
        fallbackDot.strokeColor = UIColor(red: 1.0, green: 0.38, blue: 0.12, alpha: 1.0)
        fallbackDot.lineWidth = 2.5
        fallbackDot.glowWidth = 5
        proj.addChild(fallbackDot)

        AssetManager.shared.loadBulletFrames(ballId: bomb.ballId) { [weak proj, weak fallbackDot] frames, fps in
            guard let proj = proj, let frames = frames, let first = frames.first else { return }
            fallbackDot?.isHidden = true
            fallbackDot?.removeFromParent()
            let raw = first.size()
            if raw.width > 0 && raw.height > 0 {
                let scale = 44.0 / max(raw.width, raw.height)
                proj.size = CGSize(width: max(20, raw.width * scale), height: max(20, raw.height * scale))
            }
            proj.texture = first
            if frames.count > 1 {
                let dur = 1.0 / max(8.0, fps > 0 ? fps : 16.0)
                proj.run(SKAction.repeatForever(SKAction.animate(with: frames, timePerFrame: dur, resize: false, restore: false)), withKey: "bulletFrames")
            }
        }

        let shouldSpin = (ballMeta?.isSpin == true) || ((ballMeta?.spinV ?? 0) != 0)
        var lastTrailTick = 0
        var prevPos = p0
        var prevElapsed: CGFloat = 0

        let flyAction = SKAction.customAction(withDuration: duration) { [weak self] node, elapsed in
            guard let self = self else { return }
            let dt = max(0, elapsed - prevElapsed)
            prevElapsed = elapsed

            let t = max(0, min(1, elapsed / CGFloat(duration)))
            let inv = 1.0 - t
            let x = inv * inv * p0.x + 2 * inv * t * p1.x + t * t * p2.x
            let y = inv * inv * p0.y + 2 * inv * t * p1.y + t * t * p2.y
            let nextPos = CGPoint(x: x, y: y)
            let dx = nextPos.x - prevPos.x
            let dy = nextPos.y - prevPos.y
            prevPos = nextPos
            node.position = nextPos

            if shouldSpin {
                node.zRotation += 14.0 * dt
            } else if abs(dx) > 0.01 || abs(dy) > 0.01 {
                node.zRotation = atan2(dy, dx)
            }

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
            let bombSoundId = (ballMeta?.bombSound).flatMap { $0.isEmpty ? nil : $0 } ?? "087"
            GunnySoundManager.shared.play(id: bombSoundId)

            let impactScene = terrain.toScenePoint(impactGunny)
            let radius = CGFloat(ballMeta?.radii ?? 48)
            spawnExplosionEffect(at: impactScene, radius: radius)

            let expSize = max(96.0, radius * 2.6)
            AssetManager.shared.loadExplosionFrames(bombPartical: ballMeta?.bombPartical ?? "", ballId: bomb.ballId) { [weak self] frames, fps in
                guard let self = self, let frames = frames, let first = frames.first else { return }
                let expNode = SKSpriteNode(texture: first)
                let raw = first.size()
                if raw.width > 0 && raw.height > 0 {
                    let aspect = raw.width / raw.height
                    if aspect >= 1.0 {
                        expNode.size = CGSize(width: expSize, height: expSize / aspect)
                    } else {
                        expNode.size = CGSize(width: expSize * aspect, height: expSize)
                    }
                } else {
                    expNode.size = CGSize(width: expSize, height: expSize)
                }
                expNode.position = impactScene
                expNode.zPosition = 26
                self.addChild(expNode)
                let dur = 1.0 / max(10.0, fps > 0 ? fps : 18.0)
                let anim = frames.count > 1
                    ? SKAction.animate(with: frames, timePerFrame: dur, resize: false, restore: false)
                    : SKAction.group([SKAction.scale(to: 1.35, duration: 0.24), SKAction.fadeOut(withDuration: 0.24)])
                expNode.run(SKAction.sequence([anim, SKAction.removeFromParent()]))
            }

            if (ballMeta?.shake == true) || ((ballMeta?.power ?? 1.0) >= 1.2) {
                shakeCamera(intensity: 8.5)
            }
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
                    if newHp == 0 {
                        GunnySoundManager.shared.playDeath()
                    }
                    upsertLiving(lv, activeTurnId: GameSession.shared.currentTurnLivingId)
                    if let pos = livingNodes[lid]?.position {
                        spawnFloatingNumber(text: isCrit ? "💥 BẠO -\(dmg)" : "-\(dmg)", color: isCrit ? .systemYellow : .systemRed, at: pos)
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

    func handleLivingMove(_ ev: LivingMoveEvent) {
        guard let node = livingNodes[ev.livingId] else { return }
        let dest = terrain.toScenePoint(ev.toPos)
        let dist = hypot(dest.x - node.position.x, dest.y - node.position.y)
        let dur = ev.isJumpOrFall
            ? max(0.18, min(0.55, Double(dist) / 360.0))
            : max(0.12, min(0.85, Double(dist) / max(60.0, Double(ev.speed) * 24.0)))

        if ev.isHeavyFall {
            GunnySoundManager.shared.playHeavyFall()
            shakeCamera(intensity: 4.5)
        }

        node.playAnim(.walk)
        if var lv = GameSession.shared.livings[ev.livingId] {
            lv.pos = ev.toPos
            if abs(ev.toPos.x - ev.fromPos.x) > 1 {
                lv.direction = ev.toPos.x >= ev.fromPos.x ? 1 : -1
            }
            GameSession.shared.updateBattleLiving(lv)
            node.syncState(with: lv, isCurrentTurn: lv.livingId == GameSession.shared.currentTurnLivingId)
        }
        node.applyTerrainSlope(degrees: terrain.terrainTiltDegrees(at: ev.toPos))

        node.removeAction(forKey: "moveAction")
        node.run(SKAction.sequence([
            SKAction.move(to: dest, duration: dur),
            SKAction.run { [weak node] in
                if GameSession.shared.livings[ev.livingId]?.isLiving ?? true {
                    node?.playAnim(.stand)
                }
            }
        ]), withKey: "moveAction")
    }

    func handleLivingAttack(_ ev: LivingAttackEvent) {
        livingNodes[ev.attackerId]?.playAnim(.shoot)
        for hit in ev.hits {
            let isAlive = hit.remainingBlood > 0
            livingNodes[hit.targetId]?.playAnim(isAlive ? .hit : .dead)
            if !isAlive {
                GunnySoundManager.shared.playDeath()
            }
            if var target = GameSession.shared.livings[hit.targetId] {
                target.blood = max(0, hit.remainingBlood)
                target.dander = hit.dander
                if target.blood == 0 { target.isLiving = false }
                GameSession.shared.updateBattleLiving(target)
                upsertLiving(target, activeTurnId: GameSession.shared.currentTurnLivingId)
            }
            if let pos = livingNodes[hit.targetId]?.position {
                let text = hit.isCrit ? "💥 BẠO -\(hit.damage)" : "-\(hit.damage)"
                spawnFloatingNumber(text: text, color: hit.isCrit ? .systemYellow : .systemRed, at: pos)
            }
        }
    }

    func handleLivingSpeech(_ ev: LivingSpeechEvent) {
        livingNodes[ev.livingId]?.showSpeechBubble(ev.message)
    }

    func playPowCutInEffect(livingId: Int) {
        GunnySoundManager.shared.playPowCutIn()
        let center = livingNodes[livingId]?.position ?? worldCam.position
        shakeCamera(intensity: 5.0)

        let goldRing = SKShapeNode(circleOfRadius: 24)
        goldRing.position = CGPoint(x: center.x, y: center.y + 32)
        goldRing.strokeColor = UIColor(red: 1.0, green: 0.86, blue: 0.22, alpha: 0.95)
        goldRing.fillColor = UIColor(red: 1.0, green: 0.65, blue: 0.12, alpha: 0.28)
        goldRing.lineWidth = 4
        goldRing.glowWidth = 8
        goldRing.zPosition = 29
        addChild(goldRing)
        goldRing.run(SKAction.sequence([
            SKAction.group([SKAction.scale(to: 4.5, duration: 0.42), SKAction.fadeOut(withDuration: 0.42)]),
            SKAction.removeFromParent()
        ]))

        let crimsonRing = SKShapeNode(circleOfRadius: 18)
        crimsonRing.position = goldRing.position
        crimsonRing.strokeColor = UIColor(red: 1.0, green: 0.22, blue: 0.18, alpha: 0.95)
        crimsonRing.fillColor = .clear
        crimsonRing.lineWidth = 3.5
        crimsonRing.glowWidth = 6
        crimsonRing.zPosition = 30
        addChild(crimsonRing)
        crimsonRing.run(SKAction.sequence([
            SKAction.wait(forDuration: 0.08),
            SKAction.group([SKAction.scale(to: 5.2, duration: 0.44), SKAction.fadeOut(withDuration: 0.44)]),
            SKAction.removeFromParent()
        ]))

        let banner = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        banner.text = "💥 POW!"
        banner.fontSize = 30
        banner.fontColor = UIColor(red: 1.0, green: 0.88, blue: 0.22, alpha: 1.0)
        banner.position = CGPoint(x: center.x, y: center.y + 92)
        banner.zPosition = 32
        banner.setScale(0.4)
        addChild(banner)
        banner.run(SKAction.sequence([
            SKAction.group([
                SKAction.scale(to: 1.25, duration: 0.16),
                SKAction.moveBy(x: 0, y: 18, duration: 0.16)
            ]),
            SKAction.scale(to: 1.0, duration: 0.10),
            SKAction.wait(forDuration: 0.48),
            SKAction.group([
                SKAction.moveBy(x: 0, y: 24, duration: 0.30),
                SKAction.fadeOut(withDuration: 0.30)
            ]),
            SKAction.removeFromParent()
        ]))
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
        lbl.fontSize = 21
        lbl.fontColor = color
        lbl.position = CGPoint(x: pos.x, y: pos.y + 72)
        lbl.zPosition = 30
        lbl.setScale(0.45)
        addChild(lbl)
        lbl.run(SKAction.sequence([
            SKAction.group([
                SKAction.sequence([
                    SKAction.scale(to: 1.24, duration: 0.12),
                    SKAction.scale(to: 1.0, duration: 0.10)
                ]),
                SKAction.moveBy(x: 0, y: 56, duration: 0.88),
                SKAction.sequence([SKAction.wait(forDuration: 0.48), SKAction.fadeOut(withDuration: 0.40)])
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

    override func didFinishUpdate() {
        notifyViewportChanged()
    }
}
