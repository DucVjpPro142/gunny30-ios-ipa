import UIKit
import CoreGraphics

struct GunnyEulerVector {
    var x0: Double
    var x1: Double
    var x2: Double

    init(x0: Double = 0, x1: Double = 0, x2: Double = 0) {
        self.x0 = x0
        self.x1 = x1
        self.x2 = x2
    }

    mutating func computeStep(mass: Double, arf: Double, force: Double, dt: Double = 0.04) {
        x2 = (force - arf * x1) / max(0.01, mass)
        x1 += x2 * dt
        x0 += x1 * dt
    }
}

final class TerrainTileMask {
    let width: Int
    let height: Int
    private var pixels: [UInt8]

    init?(cgImage: CGImage) {
        let w = cgImage.width
        let h = cgImage.height
        guard w > 0, h > 0 else { return nil }
        self.width = w
        self.height = h

        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &rgba,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))

        var mask = [UInt8](repeating: 0, count: w * h)
        for i in 0..<(w * h) {
            mask[i] = rgba[i * 4 + 3] > 25 ? 1 : 0
        }
        self.pixels = mask
    }

    func isEmpty(x: Int, y: Int) -> Bool {
        if x < 0 || x >= width || y < 0 || y >= height {
            return true
        }
        return pixels[y * width + x] == 0
    }

    func isRectEmpty(centerX: Int, centerY: Int, half: Int = 3) -> Bool {
        let h = max(0, half)
        for py in (centerY - h)...(centerY + h) {
            if py < 0 || py >= height { continue }
            let rowOffset = py * width
            for px in (centerX - h)...(centerX + h) {
                if px < 0 || px >= width { continue }
                if pixels[rowOffset + px] != 0 {
                    return false
                }
            }
        }
        return true
    }

    func findYDown(x: Int, startY: Int, maxH: Int) -> Int? {
        guard width > 0, height > 0, maxH > 0 else { return nil }
        let cx = max(0, min(width - 1, x))
        let sy = max(0, startY)
        let ey = min(height - 1, startY + maxH)
        guard sy <= ey else { return nil }

        for y in sy...ey {
            if !isEmpty(x: cx - 1, y: y) || !isEmpty(x: cx + 1, y: y) {
                return y
            }
        }
        return nil
    }

    func findNextWalkPoint(x: Int, y: Int, dir: Int, stepX: Int = 3, stepY: Int = 18) -> CGPoint? {
        guard dir == 1 || dir == -1 else { return nil }
        let nx = x + dir * stepX
        guard nx >= 12, nx <= width - 12 else { return nil }

        if let foundY = findYDown(x: nx, startY: y - stepY - 1, maxH: height) {
            if abs(foundY - y) <= stepY {
                return CGPoint(x: nx, y: foundY)
            }
            if foundY > y {
                return CGPoint(x: nx, y: foundY)
            }
        }
        return nil
    }

    func surfaceSlopeDegrees(x: Int, y: Int) -> CGFloat {
        let yLeft = findYDown(x: x - 10, startY: y - 20, maxH: 45) ?? y
        let yRight = findYDown(x: x + 10, startY: y - 20, maxH: 45) ?? y
        let rad = atan2(CGFloat(yRight - yLeft), 20.0)
        return max(-38.0, min(38.0, rad * 180.0 / .pi))
    }

    func dig(cx: Int, cy: Int, craterImage: UIImage?, fallbackRadius: Int) {
        if let cgMask = craterImage?.cgImage {
            let cw = cgMask.width
            let ch = cgMask.height
            if cw > 0 && ch > 0 {
                var rgba = [UInt8](repeating: 0, count: cw * ch * 4)
                let cs = CGColorSpaceCreateDeviceRGB()
                if let ctx = CGContext(
                    data: &rgba,
                    width: cw,
                    height: ch,
                    bitsPerComponent: 8,
                    bytesPerRow: cw * 4,
                    space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) {
                    ctx.clear(CGRect(x: 0, y: 0, width: cw, height: ch))
                    ctx.draw(cgMask, in: CGRect(x: 0, y: 0, width: cw, height: ch))

                    let startX = cx - cw / 2
                    let startY = cy - ch / 2
                    for row in 0..<ch {
                        let wy = startY + row
                        if wy < 0 || wy >= height { continue }
                        let worldRowOffset = wy * width
                        let maskRowOffset = row * cw
                        for col in 0..<cw {
                            let wx = startX + col
                            if wx < 0 || wx >= width { continue }
                            if rgba[(maskRowOffset + col) * 4 + 3] > 40 {
                                pixels[worldRowOffset + wx] = 0
                            }
                        }
                    }
                    return
                }
            }
        }

        let r = max(20, fallbackRadius)
        let rSq = r * r
        let minY = max(0, cy - r)
        let maxY = min(height - 1, cy + r)
        let minX = max(0, cx - r)
        let maxX = min(width - 1, cx + r)
        guard minY <= maxY, minX <= maxX else { return }

        for py in minY...maxY {
            let dy = py - cy
            let dySq = dy * dy
            let rowOffset = py * width
            for px in minX...maxX {
                let dx = px - cx
                if dx * dx + dySq <= rSq {
                    pixels[rowOffset + px] = 0
                }
            }
        }
    }
}

enum OfflinePhysicsEngine {
    static let ACTION_BOMB = 2
    static let ACTION_FLY_OUT = 4
    static let ACTION_KILL_PLAYER = 5
    static let ACTION_TRANSLATE = 6
    static let ACTION_FORZEN = 7
    static let ACTION_CURE = 11

    struct OfflineShotOutcome {
        let flights: [BombFlight]
        let updatedLivings: [Int: BattleLiving]
        let digPoints: [(x: Int, y: Int, craterId: Int, radius: Int)]
        let totalFlightDurationSec: Double
        let nextLivingMoveEvents: [LivingMoveEvent]
    }

    static func simulateShot(
        shooter: BattleLiving,
        weapon: ItemTemplate?,
        ball: BallMeta,
        map: MapMeta,
        mask: TerrainTileMask,
        allLivings: [Int: BattleLiving],
        force: Int,
        angle: Int,
        wind: Double,
        shootCount: Int,
        ballCount: Int,
        damagePlus: Double,
        isPow: Bool,
        isFreeze: Bool,
        isFly: Bool,
        isCure: Bool
    ) -> OfflineShotOutcome {
        var mutableLivings = allLivings
        if mutableLivings[shooter.livingId] == nil {
            mutableLivings[shooter.livingId] = shooter
        }

        let effectiveShootCount = (isFly || isCure) ? 1 : max(1, min(3, shootCount))
        let effectiveBallCount = (isFly || isCure) ? 1 : max(1, min(3, ballCount))
        let spreadConfigs: [(scale: Double, dAngle: Int)]
        switch effectiveBallCount {
        case 3:
            spreadConfigs = [(1.0, 0), (0.9, -5), (1.1, 5)]
        case 2:
            spreadConfigs = [(1.0, 0), (0.9, -5)]
        default:
            spreadConfigs = [(1.0, 0)]
        }

        let worldDeg = resolveWorldAngleDegrees(angle: angle, direction: shooter.direction)
        let mass = max(1.0, ball.mass)
        let arf = max(0.0, map.dragIndex * ball.dragIndex)
        let mapGravity = map.weight > 0 ? map.weight : 10.0
        let gf = mapGravity * max(1.0, ball.weight) * mass
        let wf = wind * ball.wind

        var flights: [BombFlight] = []
        var digPoints: [(x: Int, y: Int, craterId: Int, radius: Int)] = []
        var maxFlightSec: Double = 0.0
        var nextBombId = 1

        let craterBmp = AssetManager.shared.craterBitmaps(craterId: ball.craterId).crater
        let clampedForce = max(40, min(2200, force))

        for volleyIdx in 0..<effectiveShootCount {
            let volleyDelaySec = Double(volleyIdx) * 0.25
            for spread in spreadConfigs {
                guard let currentShooter = mutableLivings[shooter.livingId], currentShooter.isLiving else {
                    continue
                }

                let muzzle = resolveMuzzlePoint(for: currentShooter, mask: mask)
                let effWorldDeg = worldDeg + Double(spread.dAngle)
                let rad = effWorldDeg * .pi / 180.0
                let vx0 = Int((Double(clampedForce) * spread.scale * cos(rad)).rounded())
                let vy0 = Int((Double(clampedForce) * spread.scale * sin(rad)).rounded())

                var vxVec = GunnyEulerVector(x0: Double(muzzle.x), x1: Double(vx0), x2: 0)
                var vyVec = GunnyEulerVector(x0: Double(muzzle.y), x1: Double(vy0), x2: 0)
                var curX = muzzle.x
                var curY = muzzle.y

                var actions: [BombActionStep] = []
                var terminated = false
                var bombFlightSec = 0.0
                let shouldDig = !isFly && !isCure && ball.hasTunnel

                for step in 1...250 {
                    let tSec = Double(step) * 0.04
                    vxVec.computeStep(mass: mass, arf: arf, force: wf, dt: 0.04)
                    vyVec.computeStep(mass: mass, arf: arf, force: gf, dt: 0.04)

                    let nx = Int(vxVec.x0)
                    let ny = Int(vyVec.x0)
                    let dx = nx - curX
                    let dy = ny - curY
                    let major = max(abs(dx), abs(dy))

                    let subSteps: Int = max(1, (major + 2) / 3)
                    for sub in 1...subSteps {
                        let frac = Double(sub) / Double(subSteps)
                        let px = major == 0 ? nx : curX + Int((Double(dx) * frac).rounded())
                        let py = major == 0 ? ny : curY + Int((Double(dy) * frac).rounded())
                        let timeMs = max(80, Int((tSec * 1000.0).rounded()))

                        if px < -50 || px > mask.width + 50 || py > mask.height + 120 {
                            actions.append(BombActionStep(timeMs: timeMs, type: ACTION_FLY_OUT, p1: px, p2: py, p3: 0, p4: 0))
                            bombFlightSec = tSec
                            terminated = true
                            break
                        }

                        var hitLiving = false
                        for lv in mutableLivings.values where lv.isLiving {
                            if lv.livingId == currentShooter.livingId && tSec < 0.08 {
                                continue
                            }
                            let dFeet = hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y))
                            let dBody = hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y - 14.0))
                            if min(dFeet, dBody) <= 22.0 {
                                hitLiving = true
                                break
                            }
                        }

                        let hitGround = !mask.isRectEmpty(centerX: px, centerY: py, half: 3)
                        if hitLiving || hitGround {
                            let isNoHoleTarget = mutableLivings.values.contains { lv in
                                lv.isLiving && lv.isNoHole &&
                                hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y - 12.0)) <= Double(ball.radii) + 18.0
                            }
                            let canDigNow = shouldDig && !isNoHoleTarget

                            if canDigNow {
                                mask.dig(cx: px, cy: py, craterImage: craterBmp, fallbackRadius: ball.radii)
                                digPoints.append((x: px, y: py, craterId: ball.craterId, radius: ball.radii))
                                actions.append(BombActionStep(timeMs: timeMs, type: ACTION_BOMB, p1: px, p2: py, p3: 1, p4: 0))
                            } else if !isFly {
                                actions.append(BombActionStep(timeMs: timeMs, type: ACTION_BOMB, p1: px, p2: py, p3: 0, p4: 0))
                            }

                            if isFly {
                                let landPoint = resolveFlyLanding(hitX: px, hitY: py, vx: vxVec.x1, vy: vyVec.x1, mask: mask)
                                if var sLv = mutableLivings[currentShooter.livingId] {
                                    sLv.pos = landPoint
                                    mutableLivings[currentShooter.livingId] = sLv
                                }
                                actions.append(BombActionStep(timeMs: timeMs, type: ACTION_TRANSLATE, p1: Int(landPoint.x), p2: Int(landPoint.y), p3: 0, p4: 0))
                            } else if isFreeze {
                                let freezeRadius = Double(max(45, ball.radii))
                                for (lid, var lv) in mutableLivings where lv.isLiving {
                                    let dist = min(
                                        hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y)),
                                        hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y - 14.0))
                                    )
                                    if dist <= freezeRadius {
                                        lv.isFrozen = true
                                        mutableLivings[lid] = lv
                                        actions.append(BombActionStep(timeMs: timeMs, type: ACTION_FORZEN, p1: lid, p2: 0, p3: 0, p4: 0))
                                    }
                                }
                            } else if isCure {
                                let cureRadius = Double(max(80, ball.radii + 30))
                                let deputyTpl = AssetManager.shared.items[currentShooter.deputyWeaponId]
                                let baseHeal = Double(max(240, deputyTpl?.p7 ?? 320))
                                for (lid, var lv) in mutableLivings where lv.isLiving && lv.team == currentShooter.team {
                                    let dist = min(
                                        hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y)),
                                        hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y - 14.0))
                                    )
                                    if dist <= cureRadius {
                                        let falloff = dist < Double(ball.radii) ? 1.0 : 0.7
                                        let heal = max(1, Int((baseHeal * damagePlus * falloff).rounded()))
                                        let newBlood = min(lv.maxBlood, lv.blood + heal)
                                        let gained = max(0, newBlood - lv.blood)
                                        lv.blood = newBlood
                                        mutableLivings[lid] = lv
                                        actions.append(BombActionStep(timeMs: timeMs, type: ACTION_CURE, p1: lid, p2: newBlood, p3: gained > 0 ? gained : heal, p4: 0))
                                    }
                                }
                            } else {
                                let hitRadius = Double(max(24, ball.radii)) + 18.0
                                let atkStats = resolveCombatStats(for: currentShooter, weapon: weapon)
                                let baseDmg = Double(max(65, weapon?.p7 ?? AssetManager.shared.items[currentShooter.weaponId]?.p7 ?? 150))

                                for (lid, var lv) in mutableLivings where lv.isLiving {
                                    let dist = min(
                                        hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y)),
                                        hypot(Double(px) - Double(lv.pos.x), Double(py) - Double(lv.pos.y - 14.0))
                                    )
                                    let isSelfPointBlank = (lid == currentShooter.livingId) && dist <= Double(max(20, ball.radii))
                                    if lv.team == currentShooter.team && !isSelfPointBlank {
                                        continue
                                    }
                                    if dist <= hitRadius {
                                        let defStats = resolveCombatStats(for: lv, weapon: AssetManager.shared.items[lv.weaponId])
                                        let dr = min(0.68, max(0.0, 0.95 * max(0.0, defStats.defence - atkStats.luck) / (600.0 + max(0.0, defStats.defence - atkStats.luck))))
                                        let distFactor = max(0.25, 1.0 - dist / (Double(max(20, ball.radii)) * 4.0))
                                        let rawDmg = baseDmg * (1.0 + atkStats.attack * 0.001) * (1.0 - dr) * max(0.2, damagePlus) * (isPow ? 1.8 : 1.0) * distFactor
                                        let critChance = min(0.65, (atkStats.luck * 45.0 / (800.0 + atkStats.luck)) / 100.0)
                                        let isCrit = Double.random(in: 0..<1) < critChance
                                        let critMult = isCrit ? (1.5 + atkStats.luck * 0.00015) : 1.0
                                        let totalDmg = max(1, Int((rawDmg * critMult).rounded()))
                                        let newBlood = max(0, lv.blood - totalDmg)
                                        lv.blood = newBlood
                                        lv.isFrozen = false
                                        if newBlood == 0 {
                                            lv.isLiving = false
                                        } else if lid != currentShooter.livingId {
                                            lv.dander = min(200, lv.dander + 25)
                                        }
                                        mutableLivings[lid] = lv
                                        actions.append(BombActionStep(timeMs: timeMs, type: ACTION_KILL_PLAYER, p1: lid, p2: totalDmg, p3: isCrit ? 2 : 1, p4: newBlood))
                                    }
                                }
                            }

                            bombFlightSec = tSec
                            terminated = true
                            break
                        }
                    }

                    if terminated { break }
                    curX = nx
                    curY = ny
                }

                if !terminated {
                    let timeMs = 10_000
                    actions.append(BombActionStep(timeMs: timeMs, type: ACTION_FLY_OUT, p1: curX, p2: curY, p3: 0, p4: 0))
                    bombFlightSec = 10.0
                }

                let flight = BombFlight(
                    id: nextBombId,
                    ballId: ball.id,
                    startX: CGFloat(muzzle.x),
                    startY: CGFloat(muzzle.y),
                    vx: CGFloat(vx0),
                    vy: CGFloat(vy0),
                    isHole: !isFly && !isCure && ball.hasTunnel,
                    actions: actions
                )
                flights.append(flight)
                nextBombId += 1
                maxFlightSec = max(maxFlightSec, volleyDelaySec + bombFlightSec + Double(flights.count - 1) * 0.14)
            }
        }

        // Settle livings whose ground was carved away
        var moveEvents: [LivingMoveEvent] = []
        for (lid, var lv) in mutableLivings where lv.isLiving {
            let oldPos = lv.pos
            let lx = Int(oldPos.x.rounded())
            let ly = Int(oldPos.y.rounded())
            if let groundY = mask.findYDown(x: lx, startY: ly - 4, maxH: mask.height) {
                if groundY > ly + 3 {
                    let dropDist = groundY - ly
                    lv.pos = CGPoint(x: oldPos.x, y: CGFloat(groundY))
                    mutableLivings[lid] = lv
                    moveEvents.append(LivingMoveEvent(
                        livingId: lid,
                        fromPos: oldPos,
                        toPos: lv.pos,
                        speed: 14,
                        action: "fall",
                        isJumpOrFall: true,
                        isHeavyFall: dropDist >= 120
                    ))
                }
            } else if mask.height > 0 {
                // Entire ground underneath destroyed -> fell into abyss
                let pitPos = CGPoint(x: oldPos.x, y: CGFloat(mask.height + 80))
                lv.pos = pitPos
                lv.blood = 0
                lv.isLiving = false
                mutableLivings[lid] = lv
                moveEvents.append(LivingMoveEvent(
                    livingId: lid,
                    fromPos: oldPos,
                    toPos: pitPos,
                    speed: 18,
                    action: "fall",
                    isJumpOrFall: true,
                    isHeavyFall: true
                ))
            }
        }

        return OfflineShotOutcome(
            flights: flights,
            updatedLivings: mutableLivings,
            digPoints: digPoints,
            totalFlightDurationSec: maxFlightSec,
            nextLivingMoveEvents: moveEvents
        )
    }

    static func solveBotAim(
        shooter: BattleLiving,
        targets: [BattleLiving],
        mask: TerrainTileMask,
        map: MapMeta,
        ball: BallMeta,
        wind: Double,
        difficulty: OfflineBotDifficulty
    ) -> (angle: Int, force: Int, direction: Int) {
        let enemies = targets.filter { $0.isLiving && $0.team != shooter.team }
        guard let target = enemies.min(by: { lhs, rhs in
            let dl = hypot(Double(lhs.pos.x - shooter.pos.x), Double(lhs.pos.y - shooter.pos.y)) + Double(lhs.blood) * 0.12
            let dr = hypot(Double(rhs.pos.x - shooter.pos.x), Double(rhs.pos.y - shooter.pos.y)) + Double(rhs.blood) * 0.12
            return dl < dr
        }) else {
            return (angle: 45, force: 800, direction: shooter.direction >= 0 ? 1 : -1)
        }

        let dir = target.pos.x >= shooter.pos.x ? 1 : -1
        var orientedShooter = shooter
        orientedShooter.direction = dir
        let muzzle = resolveMuzzlePoint(for: orientedShooter, mask: mask)
        let aimTarget = CGPoint(x: target.pos.x, y: target.pos.y - 14.0)

        let wpn = AssetManager.shared.items[shooter.weaponId]
        let minAllowedAngle = max(15, wpn?.p5 ?? 20)
        let maxAllowedAngle = min(80, max(minAllowedAngle, wpn?.p6 ?? 65))
        let baseCandidates = [25, 35, 45, 55, 65].map { max(minAllowedAngle, min(maxAllowedAngle, $0)) }
        let angleCandidates = Array(Set(baseCandidates)).sorted()

        let mass = max(1.0, ball.mass)
        let arf = max(0.0, map.dragIndex * ball.dragIndex)
        let mapGravity = map.weight > 0 ? map.weight : 10.0
        let gf = mapGravity * max(1.0, ball.weight) * mass
        let wf = wind * ball.wind

        var bestAngle = angleCandidates.first ?? 45
        var bestForce = 850
        var bestScore = Double.greatestFiniteMagnitude

        func evaluateCandidate(elevDeg: Int, candForce: Int) -> Double {
            let worldDeg = dir >= 0 ? -Double(elevDeg) : (180.0 + Double(elevDeg))
            let rad = worldDeg * .pi / 180.0
            let vx0 = Double(candForce) * cos(rad)
            let vy0 = Double(candForce) * sin(rad)

            var vxVec = GunnyEulerVector(x0: Double(muzzle.x), x1: vx0, x2: 0)
            var vyVec = GunnyEulerVector(x0: Double(muzzle.y), x1: vy0, x2: 0)
            var curX = muzzle.x
            var curY = muzzle.y
            var minDist = Double.greatestFiniteMagnitude
            var earlyBlockedPenalty = 0.0

            for step in 1...200 {
                vxVec.computeStep(mass: mass, arf: arf, force: wf, dt: 0.04)
                vyVec.computeStep(mass: mass, arf: arf, force: gf, dt: 0.04)
                let nx = Int(vxVec.x0)
                let ny = Int(vyVec.x0)
                let dx = nx - curX
                let dy = ny - curY
                let major = max(abs(dx), abs(dy))
                let subSteps = max(1, (major + 2) / 3)

                for sub in 1...subSteps {
                    let frac = Double(sub) / Double(subSteps)
                    let px = major == 0 ? nx : curX + Int((Double(dx) * frac).rounded())
                    let py = major == 0 ? ny : curY + Int((Double(dy) * frac).rounded())

                    let dist = hypot(Double(px) - Double(aimTarget.x), Double(py) - Double(aimTarget.y))
                    if dist < minDist {
                        minDist = dist
                    }
                    if dist <= 18.0 {
                        return dist + earlyBlockedPenalty
                    }

                    if px < -50 || px > mask.width + 50 || py > mask.height + 100 {
                        return minDist + 180.0 + earlyBlockedPenalty
                    }
                    if !mask.isRectEmpty(centerX: px, centerY: py, half: 3) {
                        if step <= 8 {
                            earlyBlockedPenalty = 900.0
                        }
                        return minDist + earlyBlockedPenalty
                    }
                }
                curX = nx
                curY = ny
            }
            return minDist + 120.0 + earlyBlockedPenalty
        }

        // Coarse grid scan
        for ang in angleCandidates {
            for f in stride(from: 250, through: 1950, by: 60) {
                let score = evaluateCandidate(elevDeg: ang, candForce: f)
                if score < bestScore {
                    bestScore = score
                    bestAngle = ang
                    bestForce = f
                }
            }
        }

        // Local refinement around best coarse candidate
        let refineAngMin = max(minAllowedAngle, bestAngle - 6)
        let refineAngMax = min(maxAllowedAngle, bestAngle + 6)
        let refineForceMin = max(100, bestForce - 80)
        let refineForceMax = min(2000, bestForce + 80)

        for ang in stride(from: refineAngMin, through: refineAngMax, by: 2) {
            for f in stride(from: refineForceMin, through: refineForceMax, by: 15) {
                let score = evaluateCandidate(elevDeg: ang, candForce: f)
                if score < bestScore {
                    bestScore = score
                    bestAngle = ang
                    bestForce = f
                }
            }
        }

        // Apply difficulty spread for natural AI behavior
        let angJitter = Int(Double.random(in: -difficulty.aimSpreadDegrees...difficulty.aimSpreadDegrees).rounded())
        let forceMult = 1.0 + Double.random(in: -difficulty.powerSpreadPercent...difficulty.powerSpreadPercent)
        let finalAngle = max(10, min(85, bestAngle + angJitter))
        let finalForce = max(80, min(2000, Int((Double(bestForce) * forceMult).rounded())))
        return (angle: finalAngle, force: finalForce, direction: dir)
    }

    // MARK: - Private Helpers

    private static func resolveWorldAngleDegrees(angle: Int, direction: Int) -> Double {
        if direction >= 0 {
            return -Double(abs(angle))
        }
        // Support both positive elevation angle (e.g. 35 -> 215) and pre-converted server angle (e.g. 215)
        if angle >= 90 && angle <= 270 {
            return Double(angle)
        }
        return 180.0 + Double(abs(angle))
    }

    private static func resolveMuzzlePoint(for shooter: BattleLiving, mask: TerrainTileMask) -> (x: Int, y: Int) {
        let dir = shooter.direction >= 0 ? 1 : -1
        let baseX = Int(shooter.pos.x.rounded())
        let baseY = Int(shooter.pos.y.rounded())

        let candidates: [(Int, Int)] = [
            (baseX + dir * 20, baseY - 24),
            (baseX + dir * 20, baseY - 34),
            (baseX, baseY - 28),
            (baseX, baseY - 38)
        ]
        for (cx, cy) in candidates {
            if mask.isRectEmpty(centerX: cx, centerY: cy, half: 3) {
                return (cx, cy)
            }
        }
        return (baseX + dir * 18, baseY - 24)
    }

    private static func resolveFlyLanding(hitX: Int, hitY: Int, vx: Double, vy: Double, mask: TerrainTileMask) -> CGPoint {
        var lx = hitX
        var ly = hitY
        if !mask.isEmpty(x: lx, y: ly) {
            let len = max(1.0, hypot(vx, vy))
            lx -= Int((vx / len * 6.0).rounded())
            ly -= Int((vy / len * 6.0).rounded())
        }
        if let groundY = mask.findYDown(x: lx, startY: ly - 16, maxH: 120) {
            return CGPoint(x: max(15, min(mask.width - 15, lx)), y: max(15, groundY))
        }
        return CGPoint(x: max(15, min(mask.width - 15, lx)), y: max(15, min(mask.height - 10, ly)))
    }

    private static func resolveCombatStats(for living: BattleLiving, weapon: ItemTemplate?) -> (attack: Double, defence: Double, luck: Double) {
        if living.isSelf {
            let p = GameSession.shared.selfPlayer
            return (
                attack: Double(max(60, p.attack)),
                defence: Double(max(40, p.defence)),
                luck: Double(max(30, p.luck))
            )
        }

        var atk = weapon?.attack ?? 0
        var def = weapon?.defence ?? 0
        var lck = weapon?.luck ?? 0

        if let deputy = AssetManager.shared.items[living.deputyWeaponId] {
            atk += deputy.attack
            def += deputy.defence
            lck += deputy.luck
        }

        let parts = living.style.components(separatedBy: ",")
        for part in parts {
            let segs = part.components(separatedBy: "|")
            if let tid = Int(segs[0]), tid > 0, tid != living.weaponId, let item = AssetManager.shared.items[tid] {
                atk += item.attack
                def += item.defence
                lck += item.luck
            }
        }

        if atk <= 0 { atk = max(80, living.maxBlood / 15) }
        if def <= 0 { def = max(50, living.maxBlood / 25) }
        if lck <= 0 { lck = 45 }

        return (Double(atk), Double(def), Double(lck))
    }
}
