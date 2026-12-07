import UIKit
import CoreGraphics

final class LocalOfflineServer {
    struct OfflineRoomSlot {
        var place: Int
        var team: Int // 1 = Xanh (trái 0..3), 2 = Đỏ (phải 4..7)
        var isOpen: Bool
        var isBot: Bool
        var botDifficulty: OfflineBotDifficulty
        var player: PlayerProfile?
    }

    private struct TurnBuffState {
        var shootCount: Int = 1
        var ballCount: Int = 1
        var damagePlus: Double = 1.0
        var isPow: Bool = false
        var isFreeze: Bool = false
        var isFly: Bool = false
        var isCure: Bool = false
        var addedDelay: Int = 0
    }

    private struct RewardCardEntry {
        let templateId: Int
        let count: Int
    }

    weak var session: GameSession?

    private(set) var currentRoom = RoomSummary(
        id: 101,
        type: 0,
        timeType: 2,
        totalPlayer: 1,
        placeCount: 8,
        isLocked: false,
        mapId: 0,
        isPlaying: false,
        name: "Phòng #101 • Đấu Trường Offline",
        gameMode: 0,
        hardLevel: 0
    )
    private(set) var slots: [OfflineRoomSlot] = []

    // Battle state
    private var tileMask: TerrainTileMask?
    private var activeMap: MapMeta?
    private var battleMapId: Int = 1001
    private var battleTurnTimeSec: Int = 10
    private var battleWind: Double = 0
    private var livings: [Int: BattleLiving] = [:]
    private var delayQueue: [Int: Int] = [:]
    private var currentTurnLivingId: Int = -1
    private var selfLivingId: Int = 1
    private var turnBuff = TurnBuffState()
    private var isResolvingShot: Bool = false
    private var battleEnded: Bool = true
    private var battleGeneration: Int = 0
    private var pendingTurnTimeoutWork: DispatchWorkItem?
    private var pendingBotWork: DispatchWorkItem?
    private var pendingPostShotWork: DispatchWorkItem?

    // Settlement card flip state
    private var cardPool: [RewardCardEntry] = []
    private var flippedCardIndices = Set<Int>()
    private var remainingCardPicks: Int = 0

    // Transient Forge storeBag (BagType 12): maps storeSlot -> (sourceBag, originalPlace)
    private var storeBagItems: [Int: InventoryItem] = [:]
    private var storeBagOrigins: [Int: (bagType: Int, place: Int)] = [:]

    private let botNickPool = [
        "Gà Lu Gạch", "Xạ Thủ Tivi", "Pháo Thủ 99", "Thần Boomerang",
        "Ninja Phi Tiêu", "Siêu Gà Vàng", "Bá Chủ Trái Cây", "Cao Thủ Gió"
    ]

    private let botTaunts = [
        "Đón chiêu này nhé!", "Gió hôm nay đẹp đấy!", "Đừng hòng né!",
        "Tập trung nào!", "Ăn đạn đi!", "Haha, chuẩn 100%!"
    ]

    init() {
        resetSlotsEmpty()
    }

    private func resetSlotsEmpty() {
        slots = (0..<8).map { idx in
            OfflineRoomSlot(
                place: idx,
                team: idx < 4 ? 1 : 2,
                isOpen: true,
                isBot: false,
                botDifficulty: .normal,
                player: nil
            )
        }
    }

    // MARK: - Room Management

    func setupDefaultRoom(for host: PlayerProfile, name: String = "Phòng #101 • Đấu Trường Offline", roomType: Int = 0, timeType: Int = 2) {
        cancelAllBattleTimers()
        battleEnded = true
        isResolvingShot = false

        resetSlotsEmpty()
        currentRoom = RoomSummary(
            id: 101,
            type: roomType,
            timeType: timeType,
            totalPlayer: 2,
            placeCount: 8,
            isLocked: false,
            mapId: 0,
            isPlaying: false,
            name: name.isEmpty ? "Phòng #101 • Đấu Trường Offline" : name,
            gameMode: 0,
            hardLevel: 0
        )

        slots[0] = OfflineRoomSlot(
            place: 0,
            team: 1,
            isOpen: true,
            isBot: false,
            botDifficulty: .normal,
            player: host
        )

        let defaultBot = makeBotProfile(place: 4, host: host, difficulty: .normal)
        slots[4] = OfflineRoomSlot(
            place: 4,
            team: 2,
            isOpen: true,
            isBot: true,
            botDifficulty: .normal,
            player: defaultBot
        )

        syncRoomToSession(navigateToRoom: true)
    }

    func addBot(atPlace place: Int, team: Int, difficulty: OfflineBotDifficulty) {
        guard place >= 1 && place < 8 else { return }
        let host = session?.selfPlayer ?? OfflineSaveStore.shared.recomputeStats()
        let botProfile = makeBotProfile(place: place, host: host, difficulty: difficulty)
        let resolvedTeam = (team == 1 || team == 2) ? team : (place < 4 ? 1 : 2)
        slots[place] = OfflineRoomSlot(
            place: place,
            team: resolvedTeam,
            isOpen: true,
            isBot: true,
            botDifficulty: difficulty,
            player: botProfile
        )
        syncRoomToSession(navigateToRoom: false)
    }

    func removeBotOrTogglePlace(atPlace place: Int, open: Bool?) {
        guard place >= 1 && place < 8 else { return }
        if slots[place].player != nil {
            slots[place].player = nil
            slots[place].isBot = false
            slots[place].isOpen = open ?? true
        } else {
            slots[place].isOpen = open ?? !slots[place].isOpen
        }
        syncRoomToSession(navigateToRoom: false)
    }

    func updateRoomSetup(mapId: Int, roomType: Int, timeType: Int, hardLevel: Int, roomName: String? = nil) {
        currentRoom.mapId = mapId
        currentRoom.type = roomType
        currentRoom.timeType = timeType
        currentRoom.hardLevel = hardLevel
        if let rn = roomName, !rn.isEmpty {
            currentRoom.name = rn
        }
        syncRoomToSession(navigateToRoom: false)
    }

    func leaveRoom() {
        cancelAllBattleTimers()
        battleEnded = true
        isResolvingShot = false
        currentRoom.isPlaying = false
        resetSlotsEmpty()
        livings.removeAll()
        tileMask = nil
        activeMap = nil
        session?.applyOfflineLeaveRoom()
    }

    func returnToRoomAfterBattle() {
        cancelAllBattleTimers()
        battleEnded = true
        isResolvingShot = false
        currentRoom.isPlaying = false
        livings.removeAll()
        tileMask = nil
        activeMap = nil

        if let host = session?.selfPlayer {
            slots[0].player = host
        }
        syncRoomToSession(navigateToRoom: false)
        session?.applyOfflineReturnToRoom()
    }

    private func syncRoomToSession(navigateToRoom: Bool) {
        var playersMap: [Int: RoomPlayerSlot] = [:]
        var openStates: [Bool] = []
        var occupiedCount = 0

        for slot in slots {
            openStates.append(slot.isOpen)
            if let p = slot.player {
                occupiedCount += 1
                playersMap[p.id] = RoomPlayerSlot(
                    place: slot.place,
                    team: slot.team,
                    isReady: true,
                    isHost: slot.place == 0,
                    player: p
                )
            }
        }
        currentRoom.totalPlayer = max(1, occupiedCount)
        currentRoom.placeCount = openStates.filter { $0 }.count
        session?.applyOfflineRoomState(
            room: currentRoom,
            players: playersMap,
            placesOpen: openStates,
            navigateToRoom: navigateToRoom
        )
    }

    private func makeBotProfile(place: Int, host: PlayerProfile, difficulty: OfflineBotDifficulty) -> PlayerProfile {
        let items = AssetManager.shared.items
        let isMale = Bool.random()
        let targetSex = isMale ? 1 : 2

        let weapons = items.values.filter { $0.categoryId == 7 }
        let preferredKeywords = ["lu gạch", "brick", "tivi", "tủ lạnh", "tv", "pháo", "cannon", "boomerang", "phi tiêu", "dart", "trái cây", "fruit"]
        let famousWeapons = weapons.filter { tpl in
            let lower = tpl.name.lowercased()
            return preferredKeywords.contains { lower.contains($0) }
        }
        let chosenWeapon = famousWeapons.randomElement()
            ?? weapons.filter { !$0.pic.isEmpty }.randomElement()
            ?? items[7008]

        func pickEquip(cat: Int) -> ItemTemplate? {
            let matches = items.values.filter {
                $0.categoryId == cat && ($0.needSex == 0 || $0.needSex == targetSex) && !$0.pic.isEmpty
            }
            return matches.randomElement()
        }

        let hat = pickEquip(cat: 1)
        let glass = Bool.random() ? pickEquip(cat: 2) : nil
        let hair = pickEquip(cat: 3)
        let cloth = pickEquip(cat: 5)
        let face = pickEquip(cat: 6)
        let wing = (difficulty == .master || difficulty == .legend) ? pickEquip(cat: 15) : nil

        func seg(_ tpl: ItemTemplate?) -> String {
            guard let t = tpl else { return "" }
            return "\(t.id)|\(t.pic)"
        }

        // 16-part style string matching PlayerEquipInventory.cs
        var styleParts = Array(repeating: "", count: 16)
        styleParts[0] = seg(hat)
        styleParts[1] = seg(glass)
        styleParts[2] = seg(hair)
        styleParts[4] = seg(cloth)
        styleParts[5] = seg(face)
        styleParts[6] = seg(chosenWeapon)
        styleParts[8] = seg(wing)

        let hostGrade = max(1, host.grade)
        let gradeOffset: Int
        let statMult: Double
        switch difficulty {
        case .rookie:
            gradeOffset = -1
            statMult = 0.72
        case .normal:
            gradeOffset = 0
            statMult = 0.95
        case .master:
            gradeOffset = 1
            statMult = 1.28
        case .legend:
            gradeOffset = 2
            statMult = 1.62
        }

        let botGrade = max(1, min(60, hostGrade + gradeOffset))
        let baseHP = AssetManager.shared.levelTable
            .first(where: { $0.grade == botGrade })?.blood
            ?? (1000 + botGrade * 120)

        let atk = max(65, Int((Double(max(80, host.attack)) * statMult).rounded()))
        let def = max(45, Int((Double(max(60, host.defence)) * statMult).rounded()))
        let agi = max(45, Int((Double(max(60, host.agility)) * statMult).rounded()))
        let luk = max(35, Int((Double(max(50, host.luck)) * statMult).rounded()))
        let hp = max(850, Int((Double(baseHP) * statMult).rounded()))
        let fp = Int(Double(atk + def + agi + luk) * 1.45 + Double(hp) * 0.45)

        var bot = PlayerProfile()
        bot.id = 20000 + place
        bot.zoneId = 0
        bot.userName = "bot_\(place)"
        let baseName = botNickPool[(place + Int.random(in: 0..<botNickPool.count)) % botNickPool.count]
        bot.nickName = "[\(difficulty.title)] \(baseName)"
        bot.sex = isMale
        bot.grade = botGrade
        bot.attack = atk
        bot.defence = def
        bot.agility = agi
        bot.luck = luk
        bot.hp = hp
        bot.fightPower = fp
        bot.style = styleParts.joined(separator: ",")
        bot.colors = String(repeating: ",", count: 15)
        bot.weaponId = chosenWeapon?.id ?? 7008
        bot.nimbus = difficulty == .legend ? 303 : (difficulty == .master ? 202 : (difficulty == .normal ? 101 : 0))
        return bot
    }

    // MARK: - Battle Loop

    func startBattle() {
        cancelAllBattleTimers()
        battleGeneration += 1
        let gen = battleGeneration

        if let host = session?.selfPlayer {
            slots[0].player = host
        }

        // Ensure at least one opponent on Team 2
        let hasEnemy = slots.contains { $0.player != nil && $0.team == 2 }
        if !hasEnemy {
            let fallbackPlace = slots.first(where: { $0.place >= 4 && $0.player == nil })?.place ?? 4
            addBot(atPlace: fallbackPlace, team: 2, difficulty: .normal)
        }

        let resolvedMapId: Int
        if currentRoom.mapId > 0 && AssetManager.shared.maps[currentRoom.mapId] != nil {
            resolvedMapId = currentRoom.mapId
        } else {
            resolvedMapId = AssetManager.shared.orderedPvPMaps.randomElement()?.id ?? 1001
        }
        battleMapId = resolvedMapId
        battleTurnTimeSec = currentRoom.timeType <= 1 ? 7 : (currentRoom.timeType == 2 ? 10 : 15)

        let mapMeta = AssetManager.shared.maps[resolvedMapId] ?? MapMeta(
            id: resolvedMapId,
            name: "Bản Đồ #\(resolvedMapId)",
            foreW: 1500,
            foreH: 1000,
            deadW: 0,
            deadH: 0,
            hasFore: true,
            hasBack: true,
            hasDead: false,
            type: 3
        )
        activeMap = mapMeta
        currentRoom.isPlaying = true

        AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/map/\(resolvedMapId)/fore.png") { [weak self] foreImg in
            guard let self = self, self.battleGeneration == gen else { return }

            let mask: TerrainTileMask
            if let cg = foreImg?.cgImage, let m = TerrainTileMask(cgImage: cg) {
                mask = m
            } else {
                mask = self.makeFallbackTerrainMask(width: max(1200, mapMeta.foreW), height: max(800, mapMeta.foreH))
            }
            self.tileMask = mask

            self.spawnLivingsAndBeginBattle(mapMeta: mapMeta, mask: mask, gen: gen)
        }
    }

    private func makeFallbackTerrainMask(width: Int, height: Int) -> TerrainTileMask {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        if let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            ctx.setFillColor(UIColor.brown.cgColor)
            let floorH = Int(Double(height) * 0.32)
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: floorH))
            if let cg = ctx.makeImage(), let m = TerrainTileMask(cgImage: cg) {
                return m
            }
        }
        fatalError("Failed to allocate fallback TerrainTileMask")
    }

    private func spawnLivingsAndBeginBattle(mapMeta: MapMeta, mask: TerrainTileMask, gen: Int) {
        livings.removeAll()
        delayQueue.removeAll()
        turnBuff = TurnBuffState()
        isResolvingShot = false
        battleEnded = false
        currentTurnLivingId = -1
        cardPool.removeAll()
        flippedCardIndices.removeAll()
        remainingCardPicks = 0

        let t1Spawns = mapMeta.team1SpawnPoints
        let t2Spawns = mapMeta.team2SpawnPoints

        var t1Idx = 0
        var t2Idx = 0

        for slot in slots {
            guard let p = slot.player else { continue }
            let livingId = slot.place + 1
            let isSelf = !slot.isBot && (p.id == session?.selfPlayer.id)
            if isSelf {
                selfLivingId = livingId
            }

            let rawPt: CGPoint
            if slot.team == 1 {
                if !t1Spawns.isEmpty {
                    rawPt = t1Spawns[t1Idx % t1Spawns.count]
                } else {
                    let x = 240 + (t1Idx * 110) % 340
                    rawPt = CGPoint(x: x, y: 120)
                }
                t1Idx += 1
            } else {
                if !t2Spawns.isEmpty {
                    rawPt = t2Spawns[t2Idx % t2Spawns.count]
                } else {
                    let x = max(680, mask.width - 260 - (t2Idx * 110) % 340)
                    rawPt = CGPoint(x: x, y: 120)
                }
                t2Idx += 1
            }

            let clampedX = max(60, min(mask.width - 60, Int(rawPt.x.rounded())))
            let startSearchY = max(0, Int(rawPt.y.rounded()) - 140)
            let groundY = mask.findYDown(x: clampedX, startY: startSearchY, maxH: mask.height)
                ?? mask.findYDown(x: clampedX, startY: 0, maxH: mask.height)
                ?? max(120, min(mask.height - 80, Int(rawPt.y.rounded())))

            let maxEnergy = Double(240 + max(0, p.agility) / 30)
            let maxHP = max(500, p.hp)
            let lv = BattleLiving(
                livingId: livingId,
                playerId: p.id,
                name: p.nickName,
                isSelf: isSelf,
                isPlayer: true,
                team: slot.team,
                sex: p.sex,
                style: p.style,
                weaponId: p.weaponId > 0 ? p.weaponId : 7008,
                deputyWeaponId: p.deputyWeaponId,
                nimbus: p.nimbus,
                pos: CGPoint(x: clampedX, y: groundY),
                direction: slot.team == 1 ? 1 : -1,
                gunAngle: 35,
                blood: maxHP,
                maxBlood: maxHP,
                dander: 0,
                energy: maxEnergy,
                maxEnergy: maxEnergy,
                isLiving: true,
                isFrozen: false,
                isHidden: false,
                isNoHole: false,
                shootCount: 1,
                livingType: 0,
                modelId: "",
                actionStr: ""
            )

            livings[livingId] = lv
            delayQueue[livingId] = max(0, 120 - min(90, p.agility / 10)) + slot.place
        }

        battleWind = Double(Int.random(in: -35...35)) / 10.0
        session?.applyOfflineBattleStart(
            mapId: battleMapId,
            turnTimeSec: battleTurnTimeSec,
            livings: livings,
            wind: battleWind
        )

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) { [weak self] in
            guard let self = self, self.battleGeneration == gen, !self.battleEnded else { return }
            self.beginNextTurn()
        }
    }

    private func beginNextTurn() {
        guard !battleEnded else { return }
        pendingTurnTimeoutWork?.cancel()
        pendingTurnTimeoutWork = nil
        pendingBotWork?.cancel()
        pendingBotWork = nil

        let team1Alive = livings.values.contains { $0.team == 1 && $0.isLiving && $0.blood > 0 }
        let team2Alive = livings.values.contains { $0.team == 2 && $0.isLiving && $0.blood > 0 }

        if !team1Alive {
            finishBattle(didWin: false)
            return
        }
        if !team2Alive {
            finishBattle(didWin: true)
            return
        }

        let aliveLivings = livings.values.filter { $0.isLiving && $0.blood > 0 }
        guard var actor = aliveLivings.min(by: { lhs, rhs in
            let dl = delayQueue[lhs.livingId] ?? 0
            let dr = delayQueue[rhs.livingId] ?? 0
            if dl != dr { return dl < dr }
            return lhs.livingId < rhs.livingId
        }) else {
            finishBattle(didWin: false)
            return
        }

        if actor.isFrozen {
            actor.isFrozen = false
            livings[actor.livingId] = actor
            delayQueue[actor.livingId] = (delayQueue[actor.livingId] ?? 0) + 120
            session?.applyOfflineLivingUpdate(actor)
            session?.onToastMessage?("❄️ \(actor.name) vừa tan băng (mất lượt)!")

            let gen = battleGeneration
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { [weak self] in
                guard let self = self, self.battleGeneration == gen, !self.battleEnded else { return }
                self.beginNextTurn()
            }
            return
        }

        turnBuff = TurnBuffState()
        battleWind = Double(Int.random(in: -45...45)) / 10.0

        actor.energy = actor.maxEnergy
        actor.dander = min(200, actor.dander + 30)
        actor.shootCount = 1
        livings[actor.livingId] = actor
        currentTurnLivingId = actor.livingId

        session?.applyOfflineTurn(
            turnLivingId: actor.livingId,
            wind: battleWind,
            livings: livings
        )

        let slotIndex = actor.livingId - 1
        let isBotTurn = (slotIndex >= 0 && slotIndex < slots.count) ? slots[slotIndex].isBot : false

        if isBotTurn {
            let diff = slots[slotIndex].botDifficulty
            let gen = battleGeneration
            let work = DispatchWorkItem { [weak self] in
                guard let self = self, self.battleGeneration == gen, !self.battleEnded else { return }
                self.executeBotTurn(livingId: actor.livingId, difficulty: diff)
            }
            pendingBotWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85, execute: work)
        } else {
            let gen = battleGeneration
            let work = DispatchWorkItem { [weak self] in
                guard let self = self,
                      self.battleGeneration == gen,
                      !self.battleEnded,
                      !self.isResolvingShot,
                      self.currentTurnLivingId == actor.livingId else { return }
                self.session?.onToastMessage?("⏱ Hết giờ lượt bắn — tự chuyển lượt!")
                self.delayQueue[actor.livingId] = (self.delayQueue[actor.livingId] ?? 0) + 100
                self.beginNextTurn()
            }
            pendingTurnTimeoutWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(battleTurnTimeSec + 1), execute: work)
        }
    }

    private func executeBotTurn(livingId: Int, difficulty: OfflineBotDifficulty) {
        guard !battleEnded,
              !isResolvingShot,
              currentTurnLivingId == livingId,
              var bot = livings[livingId],
              bot.isLiving,
              let mask = tileMask,
              let map = activeMap else {
            return
        }

        // Bot prop decision
        var usedPow = false
        if bot.dander >= 200 && (difficulty != .rookie || Bool.random()) {
            turnBuff.isPow = true
            bot.dander = 0
            usedPow = true
            livings[livingId] = bot
            session?.applyOfflineLivingUpdate(bot)
            session?.onBattlePowTriggered?(bot.livingId)
        } else if (difficulty == .master || difficulty == .legend) && Double.random(in: 0..<1) < 0.50 {
            if Bool.random() {
                turnBuff.shootCount = 3
                turnBuff.damagePlus *= 0.72
                turnBuff.addedDelay += 140
            } else {
                turnBuff.ballCount = 3
                turnBuff.damagePlus *= 0.58
                turnBuff.addedDelay += 120
            }
        } else if difficulty == .normal && Double.random(in: 0..<1) < 0.30 {
            turnBuff.shootCount = 2
            turnBuff.damagePlus *= 0.85
            turnBuff.addedDelay += 90
        }

        // If bot is deep in a pit near bottom edge, try to fly out
        if !usedPow && bot.pos.y > CGFloat(mask.height - 55) && Double.random(in: 0..<1) < 0.55 {
            turnBuff.isFly = true
        }

        let ballMeta = resolveBallMeta(for: bot, buff: turnBuff)
        let solution = OfflinePhysicsEngine.solveBotAim(
            shooter: bot,
            targets: Array(livings.values),
            mask: mask,
            map: map,
            ball: ballMeta,
            wind: battleWind,
            difficulty: difficulty
        )

        bot.direction = solution.direction >= 0 ? 1 : -1
        bot.gunAngle = solution.angle
        livings[livingId] = bot
        session?.applyOfflineLivingUpdate(bot)

        if Double.random(in: 0..<1) < 0.38, let taunt = botTaunts.randomElement() {
            session?.onBattleLivingSay?(LivingSpeechEvent(livingId: livingId, message: taunt, sayType: 0))
        }

        let fireDelay = usedPow ? 0.55 : 0.30
        let gen = battleGeneration
        let fireWork = DispatchWorkItem { [weak self] in
            guard let self = self,
                  self.battleGeneration == gen,
                  !self.battleEnded,
                  self.currentTurnLivingId == livingId else { return }
            let serverAngle = solution.direction >= 0 ? -solution.angle : (180 + solution.angle)
            self.performShot(
                shooterId: livingId,
                x: Int(bot.pos.x.rounded()),
                y: Int(bot.pos.y.rounded()),
                force: solution.force,
                angle: serverAngle
            )
        }
        pendingBotWork = fireWork
        DispatchQueue.main.asyncAfter(deadline: .now() + fireDelay, execute: fireWork)
    }

    // MARK: - Player Battle Actions

    func handleDirection(_ dir: Int) {
        guard !battleEnded, !isResolvingShot else { return }
        guard var lv = livings[currentTurnLivingId], lv.isSelf else { return }
        lv.direction = dir < 0 ? -1 : 1
        livings[lv.livingId] = lv
        session?.applyOfflineLivingUpdate(lv)
    }

    func handleMove(x: Int, y: Int, dir: Int, isMoving: Bool) {
        guard !battleEnded, !isResolvingShot else { return }
        guard var lv = livings[currentTurnLivingId], lv.isSelf else { return }
        let dist = hypot(Double(x) - Double(lv.pos.x), Double(y) - Double(lv.pos.y))
        if isMoving {
            lv.energy = max(0, lv.energy - max(1.0, dist * 0.5))
        }
        lv.pos = CGPoint(x: x, y: y)
        lv.direction = dir < 0 ? -1 : 1
        livings[lv.livingId] = lv
        session?.applyOfflineLivingUpdate(lv)
    }

    func handleCombatProp(templateId: Int) {
        guard !battleEnded, !isResolvingShot else { return }
        guard var lv = livings[currentTurnLivingId], lv.isSelf else { return }

        switch templateId {
        case 10001: // +2
            turnBuff.shootCount = min(3, turnBuff.shootCount + 2)
            turnBuff.damagePlus *= 0.72
            turnBuff.addedDelay += 140
            lv.shootCount = turnBuff.shootCount
            session?.onToastMessage?("🔥 Đã bật Đạn +2!")
        case 10002: // +1
            turnBuff.shootCount = min(3, turnBuff.shootCount + 1)
            turnBuff.damagePlus *= 0.85
            turnBuff.addedDelay += 90
            lv.shootCount = turnBuff.shootCount
            session?.onToastMessage?("🔥 Đã bật Đạn +1!")
        case 10003: // x3
            turnBuff.ballCount = 3
            turnBuff.damagePlus *= 0.58
            turnBuff.addedDelay += 120
            session?.onToastMessage?("🔱 Đã bật 3 Tia!")
        case 10004: // +50%
            turnBuff.damagePlus *= 1.5
            turnBuff.addedDelay += 100
            session?.onToastMessage?("💥 Đã bật +50% Sát Thương!")
        case 10005: // +30%
            turnBuff.damagePlus *= 1.3
            turnBuff.addedDelay += 80
            session?.onToastMessage?("💥 Đã bật +30% Sát Thương!")
        case 10008: // Freeze
            turnBuff.isFreeze = true
            turnBuff.addedDelay += 120
            session?.onToastMessage?("❄️ Đã nạp Đạn Băng!")
        case 10009: // Cure
            turnBuff.isCure = true
            turnBuff.addedDelay += 80
            session?.onToastMessage?("💚 Đã nạp Hồi Máu!")
        default:
            break
        }

        lv.energy = max(0, lv.energy - 25)
        livings[lv.livingId] = lv
        session?.applyOfflineLivingUpdate(lv)
    }

    func handlePow() {
        guard !battleEnded, !isResolvingShot else { return }
        guard var lv = livings[currentTurnLivingId], lv.isSelf else { return }
        guard lv.dander >= 200 else {
            session?.onToastMessage?("⚠️ Nộ chưa đầy 200!")
            return
        }
        turnBuff.isPow = true
        turnBuff.addedDelay += 150
        lv.dander = 0
        livings[lv.livingId] = lv
        session?.applyOfflineLivingUpdate(lv)
        session?.onBattlePowTriggered?(lv.livingId)
    }

    func handleAirplane() {
        guard !battleEnded, !isResolvingShot else { return }
        guard var lv = livings[currentTurnLivingId], lv.isSelf else { return }
        turnBuff.isFly = true
        turnBuff.addedDelay += 140
        lv.energy = max(0, lv.energy - 30)
        livings[lv.livingId] = lv
        session?.applyOfflineLivingUpdate(lv)
        session?.onToastMessage?("🕊 Đã kích hoạt Máy Bay! Chỉnh góc & lực để bay.")
    }

    func handleDeputyWeapon() {
        guard !battleEnded, !isResolvingShot else { return }
        guard var lv = livings[currentTurnLivingId], lv.isSelf else { return }
        turnBuff.isCure = true
        turnBuff.addedDelay += 80
        lv.energy = max(0, lv.energy - 30)
        livings[lv.livingId] = lv
        session?.applyOfflineLivingUpdate(lv)
        session?.onToastMessage?("🛡 Đã kích hoạt Vũ khí phụ (Hồi phục)!")
    }

    func handleSkipTurn() {
        guard !battleEnded, !isResolvingShot else { return }
        guard let lv = livings[currentTurnLivingId], lv.isSelf else { return }
        pendingTurnTimeoutWork?.cancel()
        pendingTurnTimeoutWork = nil
        delayQueue[lv.livingId] = (delayQueue[lv.livingId] ?? 0) + 90
        beginNextTurn()
    }

    func handleFire(x: Int, y: Int, force: Int, angle: Int) {
        guard !battleEnded, !isResolvingShot else { return }
        guard let lv = livings[currentTurnLivingId], lv.isSelf else { return }
        pendingTurnTimeoutWork?.cancel()
        pendingTurnTimeoutWork = nil
        performShot(shooterId: lv.livingId, x: x, y: y, force: force, angle: angle)
    }

    private func performShot(shooterId: Int, x: Int, y: Int, force: Int, angle: Int) {
        guard !battleEnded, !isResolvingShot,
              var shooter = livings[shooterId],
              let mask = tileMask,
              let map = activeMap else {
            return
        }

        isResolvingShot = true
        shooter.pos = CGPoint(x: x, y: y)
        livings[shooterId] = shooter

        let weapon = AssetManager.shared.items[shooter.weaponId]
        let ball = resolveBallMeta(for: shooter, buff: turnBuff)

        let outcome = OfflinePhysicsEngine.simulateShot(
            shooter: shooter,
            weapon: weapon,
            ball: ball,
            map: map,
            mask: mask,
            allLivings: livings,
            force: force,
            angle: angle,
            wind: battleWind,
            shootCount: turnBuff.shootCount,
            ballCount: turnBuff.ballCount,
            damagePlus: turnBuff.damagePlus,
            isPow: turnBuff.isPow,
            isFreeze: turnBuff.isFreeze,
            isFly: turnBuff.isFly,
            isCure: turnBuff.isCure
        )

        // Update server-side living states immediately for next turn calculation
        var nextLivings = outcome.updatedLivings
        if var updatedShooter = nextLivings[shooterId], updatedShooter.isLiving {
            if !turnBuff.isPow {
                updatedShooter.dander = min(200, updatedShooter.dander + 20)
            }
            nextLivings[shooterId] = updatedShooter
        }
        self.livings = nextLivings
        delayQueue[shooterId] = (delayQueue[shooterId] ?? 0) + 200 + turnBuff.addedDelay

        // Trigger bomb animation in BattleScene while keeping pre-impact HP until bomb lands
        session?.onBattleBombsFired?(shooterId, outcome.flights)

        let waitDuration = max(0.85, min(6.5, outcome.totalFlightDurationSec)) + 1.15
        let gen = battleGeneration
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.battleGeneration == gen, !self.battleEnded else { return }
            self.session?.applyOfflineLivings(self.livings)
            for moveEv in outcome.nextLivingMoveEvents {
                self.session?.onBattleLivingMoved?(moveEv)
            }
            for lid in self.livings.keys {
                self.session?.onBattleLivingUpdated?(lid)
            }
            self.isResolvingShot = false
            self.beginNextTurn()
        }
        pendingPostShotWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + waitDuration, execute: work)
    }

    private func resolveBallMeta(for shooter: BattleLiving, buff: TurnBuffState) -> BallMeta {
        let wb = AssetManager.shared.weaponBalls[shooter.weaponId]
        let ballId: Int
        if buff.isFly {
            ballId = 3
        } else if buff.isFreeze {
            ballId = 1
        } else if buff.isPow {
            ballId = wb?.special ?? wb?.common ?? 1
        } else if buff.ballCount > 1 {
            ballId = wb?.multi ?? wb?.common ?? 1
        } else {
            ballId = wb?.common ?? 1
        }

        if var found = AssetManager.shared.balls[ballId] {
            if buff.isFly || buff.isFreeze || buff.isCure {
                found.hasTunnel = false
            }
            return found
        }
        if var fallback = AssetManager.shared.balls.values.first {
            if buff.isFly || buff.isFreeze || buff.isCure {
                fallback.hasTunnel = false
            }
            return fallback
        }
        var fallbackBall = BallMeta(
            id: ballId,
            name: "Đạn",
            power: 1.0,
            radii: 45,
            craterId: 101,
            spinV: 0,
            amount: 1
        )
        fallbackBall.hasTunnel = !(buff.isFly || buff.isFreeze || buff.isCure)
        return fallbackBall
    }

    private func finishBattle(didWin: Bool) {
        guard !battleEnded else { return }
        battleEnded = true
        isResolvingShot = false
        cancelAllBattleTimers()
        currentRoom.isPlaying = false

        let hostGrade = max(1, session?.selfPlayer.grade ?? 1)
        let enemyCount = max(1, slots.filter { $0.player != nil && $0.team == 2 }.count)
        let gainGP = didWin ? (180 + hostGrade * 35) * enemyCount : (45 + hostGrade * 12)
        let gainOffer = didWin ? (12 + enemyCount * 4) : 2
        let gainGold = didWin ? (650 + enemyCount * 250) : 150

        let leveledUpTo = OfflineSaveStore.shared.addBattleReward(
            didWin: didWin,
            gpGain: gainGP,
            offerGain: gainOffer,
            goldGain: gainGold
        )
        session?.syncOfflineProfileToSession()
        if leveledUpTo > 0 {
            session?.onToastMessage?("🎉 Chúc mừng lên Cấp \(leveledUpTo)!")
        }

        cardPool = buildRewardCards()
        flippedCardIndices.removeAll()
        let maxPicks = didWin ? 2 : 1
        remainingCardPicks = maxPicks

        let settlement = BattleSettlementState(
            didWin: didWin,
            gainGP: gainGP,
            gainOffer: gainOffer,
            totalCards: 9,
            maxPicks: maxPicks,
            isBossStageCard: false,
            hasNextMissionStage: false
        )
        session?.applyOfflineBattleOver(
            didWin: didWin,
            gainGP: gainGP,
            gainOffer: gainOffer,
            settlement: settlement
        )
    }

    private func buildRewardCards() -> [RewardCardEntry] {
        let items = AssetManager.shared.items
        let strStones = items.values.filter { $0.categoryId == 11 && ($0.p1 == 2 || $0.p1 == 35) && $0.level <= 4 }
        let compStones = items.values.filter { $0.categoryId == 11 && $0.p1 == 1 && $0.level <= 3 }
        let rareWeapons = items.values.filter { $0.categoryId == 7 && $0.quality >= 3 }

        var cards: [RewardCardEntry] = []
        for idx in 0..<9 {
            if idx == 4, let wp = rareWeapons.randomElement(), Double.random(in: 0..<1) < 0.35 {
                cards.append(RewardCardEntry(templateId: wp.id, count: 1))
            } else if idx % 3 == 0, let st = strStones.randomElement() {
                cards.append(RewardCardEntry(templateId: st.id, count: Int.random(in: 1...2)))
            } else if idx % 3 == 1, let cs = compStones.randomElement() {
                cards.append(RewardCardEntry(templateId: cs.id, count: 1))
            } else if Bool.random() {
                cards.append(RewardCardEntry(templateId: -100, count: Int.random(in: 5...20) * 100)) // Gold
            } else {
                cards.append(RewardCardEntry(templateId: -400, count: Int.random(in: 2...8) * 25)) // GiftToken
            }
        }
        return cards
    }

    func handleTakeCard(index: Int) {
        guard index >= 0 && index < cardPool.count,
              !flippedCardIndices.contains(index),
              remainingCardPicks > 0 else {
            return
        }

        flippedCardIndices.insert(index)
        remainingCardPicks -= 1

        let entry = cardPool[index]
        OfflineSaveStore.shared.grantLootItem(templateId: entry.templateId, count: entry.count)
        session?.syncOfflineProfileToSession()

        let item = FlippedCardItem(
            index: index,
            actorLivingId: selfLivingId,
            actorName: session?.selfPlayer.nickName ?? "",
            isSelf: true,
            templateId: entry.templateId,
            count: entry.count,
            isAuto: false
        )
        session?.onBattleCardFlipped?(item)

        if remainingCardPicks == 0 {
            let remaining: [FlippedCardItem] = cardPool.enumerated().compactMap { idx, rw in
                guard !flippedCardIndices.contains(idx) else { return nil }
                return FlippedCardItem(
                    index: idx,
                    actorLivingId: 0,
                    actorName: "",
                    isSelf: false,
                    templateId: rw.templateId,
                    count: rw.count,
                    isAuto: true
                )
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                self?.session?.onBattleShowRemainingCards?(remaining)
            }
        }
    }

    private func cancelAllBattleTimers() {
        pendingTurnTimeoutWork?.cancel()
        pendingTurnTimeoutWork = nil
        pendingBotWork?.cancel()
        pendingBotWork = nil
        pendingPostShotWork?.cancel()
        pendingPostShotWork = nil
    }

    // MARK: - Offline Shop, Bag, Forge & Quests

    func handleMoveGoods(fromBag: Int, fromPlace: Int, toBag: Int, toPlace: Int, count: Int) {
        if fromBag == 12 {
            returnStoreSlotToInventory(
                fromPlace,
                preferredBag: (toBag == 0 || toBag == 1) ? toBag : nil,
                preferredPlace: toPlace >= 0 ? toPlace : nil
            )
            syncBagsAndPlayer()
            return
        }

        if toBag == 12 {
            // Move item from EquipBag(0) or PropBag(1) into Forge StoreBag(12)
            guard let save = OfflineSaveStore.shared.save else { return }
            let srcOpt = (fromBag == 0) ? save.equipBag[fromPlace] : (fromBag == 1 ? save.propBag[fromPlace] : nil)
            guard let src = srcOpt else { return }

            // If target store slot already has an item, return it first
            if storeBagItems[toPlace] != nil {
                returnStoreSlotToInventory(toPlace)
            }

            let moveCount = max(1, min(src.count, count))
            var placed = src
            placed.bagType = 12
            placed.place = toPlace
            placed.count = moveCount

            OfflineSaveStore.shared.consumeItem(inBag: fromBag, place: fromPlace, count: moveCount)
            storeBagItems[toPlace] = placed
            storeBagOrigins[toPlace] = (bagType: fromBag, place: fromPlace)
            syncBagsAndPlayer()
            return
        }

        _ = OfflineSaveStore.shared.moveGoods(
            fromBag: fromBag,
            fromPlace: fromPlace,
            toBag: toBag,
            toPlace: toPlace,
            count: count
        )
        syncBagsAndPlayer()
    }

    func handleClearStoreBag() {
        for slot in storeBagItems.keys.sorted() {
            returnStoreSlotToInventory(slot)
        }
        storeBagItems.removeAll()
        storeBagOrigins.removeAll()
        syncBagsAndPlayer()
    }

    private func returnStoreSlotToInventory(_ slot: Int, preferredBag: Int? = nil, preferredPlace: Int? = nil) {
        guard var item = storeBagItems[slot] else { return }
        let origin = storeBagOrigins[slot]
        let isEquip = (AssetManager.shared.items[item.templateId]?.canEquip == true && AssetManager.shared.items[item.templateId]?.categoryId != 11)
        let targetBag = preferredBag ?? origin?.bagType ?? (isEquip ? 0 : 1)

        if targetBag == 0, let save = OfflineSaveStore.shared.save {
            let destPlace: Int
            if let pp = preferredPlace, save.equipBag[pp] == nil {
                destPlace = pp
            } else if let op = origin?.place, save.equipBag[op] == nil {
                destPlace = op
            } else {
                destPlace = (31...240).first(where: { save.equipBag[$0] == nil }) ?? 31
            }
            item.bagType = 0
            item.place = destPlace
            OfflineSaveStore.shared.replaceItem(inBag: 0, place: destPlace, with: item)
        } else {
            OfflineSaveStore.shared.grantLootItem(templateId: item.templateId, count: item.count, strengthen: item.strengthenLevel)
        }
        storeBagItems.removeValue(forKey: slot)
        storeBagOrigins.removeValue(forKey: slot)
    }

    func handleBuyShopGoods(goodsId: Int, tierType: Int, dress: Bool, place: Int, count: Int) {
        guard let listing = AssetManager.shared.shopItems[goodsId],
              let tier = listing.tiers.first(where: { $0.tierType == tierType }) ?? listing.tiers.first,
              let tpl = AssetManager.shared.items[listing.templateId] else {
            session?.onToastMessage?("⚠️ Không tìm thấy vật phẩm trong Cửa Hàng!")
            return
        }

        let safeCount = max(1, min(99, count))
        let totalCost = tier.priceValue * safeCount
        guard OfflineSaveStore.shared.spendCurrency(tier.currency, amount: totalCost) else {
            session?.onToastMessage?("⚠️ Không đủ \(tier.currency.displayName)!")
            return
        }

        let unitMultiplier = (listing.buyType == 1) ? max(1, tier.unit) : 1
        let totalItems = safeCount * unitMultiplier

        if dress && tpl.canEquip && tpl.categoryId != 11 {
            let targetSlot = BagEquipViewController.targetEquipSlot(
                forCategory: tpl.categoryId,
                bag: OfflineSaveStore.shared.save?.equipBag ?? [:]
            ) ?? place
            let newItem = InventoryItem(
                bagType: 0,
                place: targetSlot,
                itemId: 0,
                templateId: tpl.id,
                count: 1,
                strengthenLevel: 0,
                strengthenExp: 0,
                attackCompose: 0,
                defendCompose: 0,
                agilityCompose: 0,
                luckCompose: 0,
                isBinds: true,
                pic: tpl.pic
            )
            OfflineSaveStore.shared.grantEquipDirectly(item: newItem, preferEquipSlot: targetSlot)
            if totalItems > 1 {
                OfflineSaveStore.shared.grantLootItem(templateId: tpl.id, count: totalItems - 1)
            }
        } else {
            OfflineSaveStore.shared.grantLootItem(templateId: tpl.id, count: totalItems)
        }

        GunnySoundManager.shared.play(id: "008")
        syncBagsAndPlayer()
        NotificationCenter.default.post(name: .gunnyShopPurchased, object: "✅ Đã mua \(tpl.name)!")
    }

    func handleStrengthenEquipment() {
        guard var eq = storeBagItems[5], let eqTpl = AssetManager.shared.items[eq.templateId] else {
            session?.onToastMessage?("⚠️ Hãy đặt trang bị cần cường hoá vào lò!")
            return
        }
        let items = AssetManager.shared.items
        var stonePower = 0
        for slot in [0, 1, 2] {
            if let st = storeBagItems[slot], let tpl = items[st.templateId] {
                stonePower += tpl.p2 * max(1, st.count)
            }
        }
        guard stonePower > 0 else {
            session?.onToastMessage?("⚠️ Cần đặt ít nhất 1 Đá Cường Hoá!")
            return
        }

        var luckBonus = 0.0
        if let charm = storeBagItems[4], let ctpl = items[charm.templateId] {
            luckBonus = ctpl.p2 > 0 ? Double(ctpl.p2) : (ctpl.name.contains("25") ? 25.0 : 15.0)
            consumeOneFromStoreSlot(4)
        }
        let hasGodProtect = (storeBagItems[3] != nil)
        if hasGodProtect {
            consumeOneFromStoreSlot(3)
        }
        for slot in [0, 1, 2] where storeBagItems[slot] != nil {
            consumeOneFromStoreSlot(slot)
        }

        let needed = max(1, AssetManager.shared.strengthenRocks[eq.strengthenLevel + 1] ?? 10)
        let rate = min(100.0, (Double(stonePower) / Double(needed)) * 100.0 + luckBonus)
        let ok = Double.random(in: 0..<100) < rate

        if ok {
            eq.strengthenLevel = min(15, eq.strengthenLevel + 1)
            if let evo = AssetManager.shared.strengthenGoods.first(where: { $0.currentEquip == eq.templateId && $0.level == eq.strengthenLevel }),
               let newTpl = items[evo.gainEquip] {
                eq.templateId = newTpl.id
                eq.pic = newTpl.pic
            }
            storeBagItems[5] = eq
        } else if !hasGodProtect && eq.strengthenLevel >= 5 {
            eq.strengthenLevel -= 1
            storeBagItems[5] = eq
        }

        GunnySoundManager.shared.play(id: ok ? "063" : "064")
        let ev = ForgeResultEvent(
            kind: .strengthen,
            isSuccess: ok,
            message: ok
                ? "🔥 \(eqTpl.name) đã lên +\(eq.strengthenLevel)!"
                : (hasGodProtect ? "💥 Thất bại! Bùa Thần Ân đã bảo vệ cấp +\(eq.strengthenLevel)." : "💥 Cường hoá thất bại!")
        )
        syncBagsAndPlayer()
        NotificationCenter.default.post(name: .gunnyForgeResult, object: ev)
        session?.onToastMessage?(ev.message)
    }

    func handleComposeEquipment() {
        guard var eq = storeBagItems[1],
              let stone = storeBagItems[2],
              let stTpl = AssetManager.shared.items[stone.templateId] else {
            session?.onToastMessage?("⚠️ Cần đặt Trang bị và Đá Hợp Thành!")
            return
        }

        let currentStat: Int
        switch stTpl.p3 {
        case 1: currentStat = eq.attackCompose
        case 2: currentStat = eq.defendCompose
        case 3: currentStat = eq.agilityCompose
        case 4: currentStat = eq.luckCompose
        default: currentStat = 0
        }

        guard stTpl.p4 > currentStat else {
            session?.onToastMessage?("⚠️ Chỉ số đá (+\(stTpl.p4)) không cao hơn chỉ số hiện tại (+\(currentStat))!")
            return
        }

        var luckBonus = 0.0
        if let charm = storeBagItems[0], let ctpl = AssetManager.shared.items[charm.templateId] {
            luckBonus = ctpl.p2 > 0 ? Double(ctpl.p2) : (ctpl.name.contains("25") ? 25.0 : 15.0)
            consumeOneFromStoreSlot(0)
        }
        consumeOneFromStoreSlot(2)

        let composeRates = [80, 50, 30, 10, 5]
        let tierIdx = stTpl.p4 >= 10
            ? min(4, max(0, (stTpl.p4 / 10) - 1))
            : min(4, max(0, stTpl.level - 1))
        let rate = min(100.0, Double(composeRates[tierIdx]) + luckBonus)
        let ok = Double.random(in: 0..<100) < rate

        if ok {
            switch stTpl.p3 {
            case 1: eq.attackCompose = stTpl.p4
            case 2: eq.defendCompose = stTpl.p4
            case 3: eq.agilityCompose = stTpl.p4
            case 4: eq.luckCompose = stTpl.p4
            default: break
            }
            storeBagItems[1] = eq
        }

        GunnySoundManager.shared.play(id: ok ? "063" : "064")
        let ev = ForgeResultEvent(
            kind: .compose,
            isSuccess: ok,
            message: ok ? "✨ Hợp thành chỉ số THÀNH CÔNG!" : "💥 Hợp thành thất bại, đá đã tiêu hao."
        )
        syncBagsAndPlayer()
        NotificationCenter.default.post(name: .gunnyForgeResult, object: ev)
        session?.onToastMessage?(ev.message)
    }

    func handleFusionPreview() {
        let filled = [1, 2, 3, 4].compactMap { storeBagItems[$0] }
        guard filled.count == 4,
              let first = filled.first,
              filled.allSatisfy({ $0.templateId == first.templateId }) else {
            session?.applyOfflineFusionPreview([])
            return
        }

        let tid = first.templateId
        let items = AssetManager.shared.items
        let rules = AssetManager.shared.fusionFormulas.filter { rule in
            rule.items.contains(tid) && rule.reward > 0
        }

        var previews: [FusionPreviewItem] = []
        if !rules.isEmpty {
            for r in rules.prefix(4) {
                let rate = max(25, min(100, items[r.reward]?.fusionRate ?? 75))
                previews.append(FusionPreviewItem(templateId: r.reward, validDate: 0, ratePercent: rate, isBind: true))
            }
        } else if let tpl = items[tid] {
            let nextCandidate = items.values
                .filter { $0.fusionType == tpl.fusionType && $0.level == tpl.level + 1 && $0.categoryId == tpl.categoryId }
                .sorted { $0.id < $1.id }
                .first
            let rewardId = nextCandidate?.id ?? tid
            previews.append(FusionPreviewItem(templateId: rewardId, validDate: 0, ratePercent: 75, isBind: true))
        }

        session?.applyOfflineFusionPreview(previews)
    }

    func handleExecuteFusion() {
        let filled = [1, 2, 3, 4].compactMap { storeBagItems[$0] }
        guard filled.count == 4,
              let first = filled.first,
              filled.allSatisfy({ $0.templateId == first.templateId }) else {
            session?.onToastMessage?("⚠️ Cần đủ 4 món giống nhau để dung luyện!")
            return
        }
        guard OfflineSaveStore.shared.spendCurrency(.gold, amount: 400) else {
            session?.onToastMessage?("⚠️ Cần 400 Vàng để dung luyện!")
            return
        }

        let preview = session?.latestFusionPreview.first
        let rewardId = preview?.templateId ?? first.templateId
        let rate = Double(preview?.ratePercent ?? 75)

        for slot in [1, 2, 3, 4] {
            consumeOneFromStoreSlot(slot)
        }

        let ok = Double.random(in: 0..<100) < rate
        if ok, let rTpl = AssetManager.shared.items[rewardId] {
            storeBagItems[0] = InventoryItem(
                bagType: 12, place: 0, itemId: 0, templateId: rTpl.id,
                count: 1, strengthenLevel: 0, strengthenExp: 0,
                attackCompose: 0, defendCompose: 0, agilityCompose: 0, luckCompose: 0,
                isBinds: true, pic: rTpl.pic
            )
        }

        GunnySoundManager.shared.play(id: ok ? "063" : "064")
        let ev = ForgeResultEvent(
            kind: .fusion,
            isSuccess: ok,
            message: ok ? "⚗️ Dung luyện THÀNH CÔNG! Nhận đồ tại ô Kết quả!" : "💥 Dung luyện thất bại!"
        )
        syncBagsAndPlayer()
        NotificationCenter.default.post(name: .gunnyForgeResult, object: ev)
        session?.onToastMessage?(ev.message)
    }

    private func consumeOneFromStoreSlot(_ slot: Int) {
        guard var item = storeBagItems[slot] else { return }
        if item.count > 1 {
            item.count -= 1
            storeBagItems[slot] = item
        } else {
            storeBagItems.removeValue(forKey: slot)
            storeBagOrigins.removeValue(forKey: slot)
        }
    }

    func buildOfflineQuestEntries() -> [QuestEntry] {
        let grade = OfflineSaveStore.shared.save?.grade ?? 1
        let wins = OfflineSaveStore.shared.save?.winCount ?? 0
        let total = OfflineSaveStore.shared.save?.totalCount ?? 0

        return AssetManager.shared.offlineQuests.compactMap { q in
            if !q.canRepeat && OfflineSaveStore.shared.isQuestClaimed(q.id) {
                return nil
            }
            guard grade >= q.needMinLevel && grade <= q.needMaxLevel else { return nil }
            var copy = q
            copy.isAccepted = true
            copy.isComplete = false
            // Make starter / level / battle quests claimable based on offline progress
            let condsDone = copy.conditions.map { c -> QuestConditionItem in
                var cond = c
                if c.type == 1 || c.type == 17 { // Reach grade / login
                    cond.current = min(c.target, grade)
                    cond.isComplete = (grade >= c.target)
                } else if c.type == 3 || c.type == 4 || c.type == 22 { // Win / battle count
                    let prog = (c.type == 22) ? wins : total
                    cond.current = min(c.target, prog)
                    cond.isComplete = (prog >= c.target)
                } else {
                    // Auto-satisfied in offline sandbox if grade met
                    cond.current = c.target
                    cond.isComplete = true
                }
                return cond
            }
            copy.conditions = condsDone
            copy.canClaim = condsDone.allSatisfy { $0.isComplete || $0.isOptional }
            return copy
        }
    }

    func handleClaimQuest(questId: Int, selectedRewardItemId: Int) {
        guard let quest = AssetManager.shared.offlineQuests.first(where: { $0.id == questId }) else { return }
        guard quest.canRepeat || !OfflineSaveStore.shared.isQuestClaimed(questId) else { return }

        OfflineSaveStore.shared.markQuestClaimed(
            questId,
            gp: quest.gp,
            gold: quest.gold,
            money: quest.money,
            giftToken: quest.giftToken,
            medal: quest.medal,
            offer: quest.offer
        )

        for rw in quest.itemRewards {
            if rw.isSelect && selectedRewardItemId > 0 && rw.templateId != selectedRewardItemId {
                continue
            }
            OfflineSaveStore.shared.grantLootItem(
                templateId: rw.templateId,
                count: rw.count,
                strengthen: rw.strengthenLevel
            )
        }

        GunnySoundManager.shared.play(id: "063")
        syncBagsAndPlayer()
        session?.refreshOfflineQuests()
        session?.onToastMessage?("🎁 Đã nhận thưởng nhiệm vụ: \(quest.title)")
    }

    private func syncBagsAndPlayer() {
        session?.syncOfflineProfileToSession(storeBag: storeBagItems)
    }
}
