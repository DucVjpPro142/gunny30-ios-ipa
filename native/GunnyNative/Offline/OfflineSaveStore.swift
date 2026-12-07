import Foundation

extension InventoryItem: Codable {
    private enum CodingKeys: String, CodingKey {
        case bagType
        case place
        case itemId
        case templateId
        case count
        case strengthenLevel
        case strengthenExp
        case attackCompose
        case defendCompose
        case agilityCompose
        case luckCompose
        case isBinds
        case pic
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            bagType: try c.decodeIfPresent(Int.self, forKey: .bagType) ?? 0,
            place: try c.decodeIfPresent(Int.self, forKey: .place) ?? 0,
            itemId: try c.decodeIfPresent(Int.self, forKey: .itemId) ?? 0,
            templateId: try c.decodeIfPresent(Int.self, forKey: .templateId) ?? 0,
            count: try c.decodeIfPresent(Int.self, forKey: .count) ?? 1,
            strengthenLevel: try c.decodeIfPresent(Int.self, forKey: .strengthenLevel) ?? 0,
            strengthenExp: try c.decodeIfPresent(Int.self, forKey: .strengthenExp) ?? 0,
            attackCompose: try c.decodeIfPresent(Int.self, forKey: .attackCompose) ?? 0,
            defendCompose: try c.decodeIfPresent(Int.self, forKey: .defendCompose) ?? 0,
            agilityCompose: try c.decodeIfPresent(Int.self, forKey: .agilityCompose) ?? 0,
            luckCompose: try c.decodeIfPresent(Int.self, forKey: .luckCompose) ?? 0,
            isBinds: try c.decodeIfPresent(Bool.self, forKey: .isBinds) ?? true,
            pic: try c.decodeIfPresent(String.self, forKey: .pic) ?? ""
        )
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(bagType, forKey: .bagType)
        try c.encode(place, forKey: .place)
        try c.encode(itemId, forKey: .itemId)
        try c.encode(templateId, forKey: .templateId)
        try c.encode(count, forKey: .count)
        try c.encode(strengthenLevel, forKey: .strengthenLevel)
        try c.encode(strengthenExp, forKey: .strengthenExp)
        try c.encode(attackCompose, forKey: .attackCompose)
        try c.encode(defendCompose, forKey: .defendCompose)
        try c.encode(agilityCompose, forKey: .agilityCompose)
        try c.encode(luckCompose, forKey: .luckCompose)
        try c.encode(isBinds, forKey: .isBinds)
        try c.encode(pic, forKey: .pic)
    }
}

struct OfflineProfileSave: Codable {
    var playerId: Int = 10001
    var nickName: String
    var sex: Bool
    var grade: Int
    var gp: Int
    var gold: Int
    var money: Int
    var giftToken: Int
    var medal: Int
    var offer: Int
    var winCount: Int
    var totalCount: Int
    var pvePermission: String
    var equipBag: [Int: InventoryItem]
    var propBag: [Int: InventoryItem]
    var claimedQuestIds: [Int] = []
    var nextItemId: Int = 100001

    private enum CodingKeys: String, CodingKey {
        case playerId, nickName, sex, grade, gp, gold, money, giftToken, medal, offer
        case winCount, totalCount, pvePermission, equipBag, propBag, claimedQuestIds, nextItemId
    }

    init(
        playerId: Int = 10001,
        nickName: String,
        sex: Bool,
        grade: Int = 1,
        gp: Int = 0,
        gold: Int = 10000,
        money: Int = 0,
        giftToken: Int = 500,
        medal: Int = 0,
        offer: Int = 0,
        winCount: Int = 0,
        totalCount: Int = 0,
        pvePermission: String = "11111111111111111111",
        equipBag: [Int: InventoryItem] = [:],
        propBag: [Int: InventoryItem] = [:],
        claimedQuestIds: [Int] = [],
        nextItemId: Int = 100001
    ) {
        self.playerId = playerId
        self.nickName = nickName
        self.sex = sex
        self.grade = grade
        self.gp = gp
        self.gold = gold
        self.money = money
        self.giftToken = giftToken
        self.medal = medal
        self.offer = offer
        self.winCount = winCount
        self.totalCount = totalCount
        self.pvePermission = pvePermission
        self.equipBag = equipBag
        self.propBag = propBag
        self.claimedQuestIds = claimedQuestIds
        self.nextItemId = nextItemId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.playerId = try c.decodeIfPresent(Int.self, forKey: .playerId) ?? 10001
        self.nickName = try c.decodeIfPresent(String.self, forKey: .nickName) ?? "Tân Thủ"
        self.sex = try c.decodeIfPresent(Bool.self, forKey: .sex) ?? true
        self.grade = max(1, try c.decodeIfPresent(Int.self, forKey: .grade) ?? 1)
        self.gp = max(0, try c.decodeIfPresent(Int.self, forKey: .gp) ?? 0)
        self.gold = max(0, try c.decodeIfPresent(Int.self, forKey: .gold) ?? 10000)
        self.money = max(0, try c.decodeIfPresent(Int.self, forKey: .money) ?? 0)
        self.giftToken = max(0, try c.decodeIfPresent(Int.self, forKey: .giftToken) ?? 500)
        self.medal = max(0, try c.decodeIfPresent(Int.self, forKey: .medal) ?? 0)
        self.offer = max(0, try c.decodeIfPresent(Int.self, forKey: .offer) ?? 0)
        self.winCount = max(0, try c.decodeIfPresent(Int.self, forKey: .winCount) ?? 0)
        self.totalCount = max(0, try c.decodeIfPresent(Int.self, forKey: .totalCount) ?? 0)
        self.pvePermission = try c.decodeIfPresent(String.self, forKey: .pvePermission) ?? "11111111111111111111"
        self.equipBag = try c.decodeIfPresent([Int: InventoryItem].self, forKey: .equipBag) ?? [:]
        self.propBag = try c.decodeIfPresent([Int: InventoryItem].self, forKey: .propBag) ?? [:]
        self.claimedQuestIds = try c.decodeIfPresent([Int].self, forKey: .claimedQuestIds) ?? []
        self.nextItemId = try c.decodeIfPresent(Int.self, forKey: .nextItemId) ?? 100001
    }
}

final class OfflineSaveStore {
    static let shared = OfflineSaveStore()

    private(set) var save: OfflineProfileSave?
    private let saveURL: URL

    var hasCharacter: Bool {
        save != nil
    }

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.saveURL = docs.appendingPathComponent("gunny30_offline_save.json")
        loadFromDisk()
    }

    @discardableResult
    func loadFromDisk() -> Bool {
        guard FileManager.default.fileExists(atPath: saveURL.path),
              let data = try? Data(contentsOf: saveURL),
              let decoded = try? JSONDecoder().decode(OfflineProfileSave.self, from: data) else {
            self.save = nil
            return false
        }
        self.save = decoded
        return true
    }

    func saveToDisk() {
        guard let save = save else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted]
            let data = try encoder.encode(save)
            try data.write(to: saveURL, options: .atomic)
        } catch {
            // Keep running in memory if disk write fails
        }
    }

    func createStarterCharacter(nickName: String, isMale: Bool) {
        let cleanNick = nickName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalNick = cleanNick.isEmpty ? "Chiến Binh Gà" : String(cleanNick.prefix(16))

        var profile = OfflineProfileSave(
            playerId: 10001,
            nickName: finalNick,
            sex: isMale,
            grade: 1,
            gp: 0,
            gold: 10000,
            money: 0,
            giftToken: 500,
            medal: 0,
            offer: 0,
            winCount: 0,
            totalCount: 0,
            pvePermission: "11111111111111111111",
            equipBag: [:],
            propBag: [:],
            claimedQuestIds: [],
            nextItemId: 100001
        )

        let items = AssetManager.shared.items
        let targetSex = isMale ? 1 : 2

        func allocateId() -> Int {
            let id = profile.nextItemId
            profile.nextItemId += 1
            return id
        }

        // Starter weapon: TemplateID 7008 or first categoryId == 7 with needSex == 0
        let starterWeapon: ItemTemplate? = items[7008]
            ?? items.values
                .filter { $0.categoryId == 7 && $0.needSex == 0 && !$0.pic.isEmpty }
                .sorted { $0.id < $1.id }
                .first
            ?? items.values
                .filter { $0.categoryId == 7 }
                .sorted { $0.id < $1.id }
                .first

        if let wp = starterWeapon {
            profile.equipBag[6] = InventoryItem(
                bagType: 0, place: 6, itemId: allocateId(), templateId: wp.id,
                count: 1, strengthenLevel: 0, strengthenExp: 0,
                attackCompose: 0, defendCompose: 0, agilityCompose: 0, luckCompose: 0,
                isBinds: true, pic: wp.pic
            )
        }

        // Starter Hat (0), Hair (2), Cloth (4), Face (5)
        let starterSlots: [(slot: Int, categoryId: Int)] = [
            (0, 1), // Hat
            (2, 3), // Hair
            (4, 5), // Cloth
            (5, 6)  // Face
        ]

        for entry in starterSlots {
            let candidates = items.values
                .filter { tpl in
                    tpl.categoryId == entry.categoryId
                        && (tpl.needSex == 0 || tpl.needSex == targetSex)
                        && !tpl.pic.isEmpty
                }
                .sorted { a, b in
                    let aSexMatch = (a.needSex == targetSex) ? 0 : 1
                    let bSexMatch = (b.needSex == targetSex) ? 0 : 1
                    if aSexMatch != bSexMatch { return aSexMatch < bSexMatch }
                    if a.quality != b.quality { return a.quality < b.quality }
                    return a.id < b.id
                }
            if let tpl = candidates.first {
                profile.equipBag[entry.slot] = InventoryItem(
                    bagType: 0, place: entry.slot, itemId: allocateId(), templateId: tpl.id,
                    count: 1, strengthenLevel: 0, strengthenExp: 0,
                    attackCompose: 0, defendCompose: 0, agilityCompose: 0, luckCompose: 0,
                    isBinds: true, pic: tpl.pic
                )
            }
        }

        // Starter Strengthen Stones Lv.1 & Lv.2 in propBag
        let stones = items.values
            .filter { $0.categoryId == 11 && ($0.p1 == 2 || $0.p1 == 35) }
            .sorted { a, b in
                if a.level != b.level { return a.level < b.level }
                return a.id < b.id
            }

        let lv1Stone = stones.first(where: { $0.level == 1 }) ?? stones.first
        let lv2Stone = stones.first(where: { $0.level == 2 }) ?? stones.dropFirst().first

        var propSlot = 0
        if let s1 = lv1Stone {
            profile.propBag[propSlot] = InventoryItem(
                bagType: 1, place: propSlot, itemId: allocateId(), templateId: s1.id,
                count: 5, strengthenLevel: 0, strengthenExp: 0,
                attackCompose: 0, defendCompose: 0, agilityCompose: 0, luckCompose: 0,
                isBinds: true, pic: s1.pic
            )
            propSlot += 1
        }
        if let s2 = lv2Stone, s2.id != lv1Stone?.id {
            profile.propBag[propSlot] = InventoryItem(
                bagType: 1, place: propSlot, itemId: allocateId(), templateId: s2.id,
                count: 3, strengthenLevel: 0, strengthenExp: 0,
                attackCompose: 0, defendCompose: 0, agilityCompose: 0, luckCompose: 0,
                isBinds: true, pic: s2.pic
            )
        }

        self.save = profile
        _ = recomputeStats()
        saveToDisk()
    }

    func resetCharacter() {
        save = nil
        try? FileManager.default.removeItem(at: saveURL)
    }

    func recomputeStats() -> PlayerProfile {
        guard let save = save else { return PlayerProfile() }

        let baseHP = AssetManager.shared.levelTable
            .first(where: { $0.grade == save.grade })?.blood
            ?? (1000 + save.grade * 120)

        var attack = 0
        var defence = 0
        var agility = 0
        var luck = 0
        var maxStrengthen = 0

        for (place, item) in save.equipBag where place >= 0 && place <= 30 {
            guard let tpl = AssetManager.shared.items[item.templateId] else { continue }
            let mult = 1.0 + 0.1 * Double(item.strengthenLevel)
            attack += Int((Double(tpl.attack) * mult).rounded()) + item.attackCompose
            defence += Int((Double(tpl.defence) * mult).rounded()) + item.defendCompose
            agility += Int((Double(tpl.agility) * mult).rounded()) + item.agilityCompose
            luck += Int((Double(tpl.luck) * mult).rounded()) + item.luckCompose
            if item.strengthenLevel > maxStrengthen {
                maxStrengthen = item.strengthenLevel
            }
        }

        // 16-part style string matching PlayerEquipInventory.cs
        let styleSlots = [0, 1, 2, 3, 4, 5, 6, 11, 13, 14, 15, 16, 17, 18, 19, 20]
        let styleParts: [String] = styleSlots.map { slot in
            guard let item = save.equipBag[slot] else { return "" }
            let pic = !item.pic.isEmpty ? item.pic : (AssetManager.shared.items[item.templateId]?.pic ?? "")
            return "\(item.templateId)|\(pic)"
        }
        let styleString = styleParts.joined(separator: ",")

        let nimbus: Int
        if maxStrengthen >= 12 {
            nimbus = 303
        } else if maxStrengthen >= 9 {
            nimbus = 202
        } else if maxStrengthen >= 5 {
            nimbus = 101
        } else {
            nimbus = 0
        }

        let fightPower = Int(Double(attack + defence + agility + luck) * 1.45 + Double(baseHP) * 0.45)

        var profile = PlayerProfile()
        profile.id = save.playerId
        profile.zoneId = 0
        profile.userName = "offline_\(save.playerId)"
        profile.nickName = save.nickName
        profile.sex = save.sex
        profile.grade = save.grade
        profile.gp = save.gp
        profile.gold = save.gold
        profile.money = save.money
        profile.giftToken = save.giftToken
        profile.medal = save.medal
        profile.attack = attack
        profile.defence = defence
        profile.agility = agility
        profile.luck = luck
        profile.hp = baseHP
        profile.fightPower = fightPower
        profile.style = styleString
        profile.colors = String(repeating: ",", count: 15)
        profile.skin = ""
        profile.hide = 1111111111
        profile.nimbus = nimbus
        profile.weaponId = save.equipBag[6]?.templateId ?? 7008
        profile.deputyWeaponId = save.equipBag[15]?.templateId ?? 0
        profile.vipLevel = 0
        profile.consortiaName = ""
        profile.winCount = save.winCount
        profile.totalCount = save.totalCount
        return profile
    }

    // MARK: - Bag & Economy Operations

    @discardableResult
    func moveGoods(fromBag: Int, fromPlace: Int, toBag: Int, toPlace: Int, count: Int = 1) -> Bool {
        guard var s = save else { return false }
        guard fromBag == 0 || fromBag == 1, toBag == 0 || toBag == 1 else { return false }
        if fromBag == toBag && fromPlace == toPlace { return false }

        var srcItemOpt: InventoryItem?
        if fromBag == 0 {
            srcItemOpt = s.equipBag[fromPlace]
        } else {
            srcItemOpt = s.propBag[fromPlace]
        }
        guard var srcItem = srcItemOpt else { return false }

        let targetSex = s.sex ? 1 : 2
        let srcTpl = AssetManager.shared.items[srcItem.templateId]

        var resolvedToPlace = toPlace
        if resolvedToPlace < 0 {
            if toBag == 0 {
                resolvedToPlace = (31...200).first(where: { s.equipBag[$0] == nil }) ?? -1
            } else {
                resolvedToPlace = (0...200).first(where: { s.propBag[$0] == nil }) ?? -1
            }
            guard resolvedToPlace >= 0 else { return false }
        }

        // Validate equipping into equip slots 0..30
        if toBag == 0 && resolvedToPlace <= 30 {
            guard let tpl = srcTpl, tpl.canEquip else { return false }
            if tpl.needSex != 0 && tpl.needSex != targetSex { return false }
            if !canEquipSlot(resolvedToPlace, containCategory: tpl.categoryId) {
                return false
            }
        }

        let dstItemOpt: InventoryItem? = (toBag == 0) ? s.equipBag[resolvedToPlace] : s.propBag[resolvedToPlace]

        // Validate swap back if moving from equip slot 0..30 onto another item
        if fromBag == 0 && fromPlace <= 30, let dst = dstItemOpt, let dstTpl = AssetManager.shared.items[dst.templateId] {
            if !dstTpl.canEquip || (dstTpl.needSex != 0 && dstTpl.needSex != targetSex) || !canEquipSlot(fromPlace, containCategory: dstTpl.categoryId) {
                return false
            }
        }

        let moveCount = max(1, min(srcItem.count, count))

        if var dstItem = dstItemOpt {
            // Stack if same template in propBag
            let maxStack = AssetManager.shared.items[dstItem.templateId]?.maxCount ?? 999
            if toBag == 1 && dstItem.templateId == srcItem.templateId && maxStack > 1 && dstItem.count < maxStack {
                let addable = min(moveCount, maxStack - dstItem.count)
                dstItem.count += addable
                srcItem.count -= addable
                s.propBag[resolvedToPlace] = dstItem
                if srcItem.count <= 0 {
                    if fromBag == 0 { s.equipBag.removeValue(forKey: fromPlace) }
                    else { s.propBag.removeValue(forKey: fromPlace) }
                } else {
                    if fromBag == 0 { s.equipBag[fromPlace] = srcItem }
                    else { s.propBag[fromPlace] = srcItem }
                }
            } else {
                // Swap entire stacks
                var newDst = srcItem
                newDst.bagType = toBag
                newDst.place = resolvedToPlace

                var newSrc = dstItem
                newSrc.bagType = fromBag
                newSrc.place = fromPlace

                if toBag == 0 { s.equipBag[resolvedToPlace] = newDst } else { s.propBag[resolvedToPlace] = newDst }
                if fromBag == 0 { s.equipBag[fromPlace] = newSrc } else { s.propBag[fromPlace] = newSrc }
            }
        } else {
            if moveCount < srcItem.count && srcItem.count > 1 {
                srcItem.count -= moveCount
                if fromBag == 0 { s.equipBag[fromPlace] = srcItem } else { s.propBag[fromPlace] = srcItem }

                let splitItem = InventoryItem(
                    bagType: toBag,
                    place: resolvedToPlace,
                    itemId: s.nextItemId,
                    templateId: srcItem.templateId,
                    count: moveCount,
                    strengthenLevel: srcItem.strengthenLevel,
                    strengthenExp: srcItem.strengthenExp,
                    attackCompose: srcItem.attackCompose,
                    defendCompose: srcItem.defendCompose,
                    agilityCompose: srcItem.agilityCompose,
                    luckCompose: srcItem.luckCompose,
                    isBinds: srcItem.isBinds,
                    pic: srcItem.pic
                )
                s.nextItemId += 1
                if toBag == 0 { s.equipBag[resolvedToPlace] = splitItem } else { s.propBag[resolvedToPlace] = splitItem }
            } else {
                if fromBag == 0 { s.equipBag.removeValue(forKey: fromPlace) } else { s.propBag.removeValue(forKey: fromPlace) }
                srcItem.bagType = toBag
                srcItem.place = resolvedToPlace
                if toBag == 0 { s.equipBag[resolvedToPlace] = srcItem } else { s.propBag[resolvedToPlace] = srcItem }
            }
        }

        self.save = s
        saveToDisk()
        return true
    }

    private func canEquipSlot(_ slot: Int, containCategory cat: Int) -> Bool {
        switch cat {
        case 1: return slot == 0
        case 2: return slot == 1
        case 3: return slot == 2
        case 4: return slot == 3
        case 5: return slot == 4
        case 6: return slot == 5
        case 7, 27: return slot == 6
        case 8, 28: return slot == 7 || slot == 8
        case 9, 29: return slot == 9 || slot == 10 || slot == 16
        case 13: return slot == 11
        case 14: return slot == 12
        case 15: return slot == 13
        case 16: return slot == 14
        case 17, 31: return slot == 15
        default: return false
        }
    }

    @discardableResult
    func addBattleReward(didWin: Bool, gpGain: Int, offerGain: Int, goldGain: Int) -> Int {
        guard var s = save else { return 0 }
        let oldGrade = s.grade
        s.totalCount += 1
        if didWin { s.winCount += 1 }
        s.gp += max(0, gpGain)
        s.offer += max(0, offerGain)
        s.gold += max(0, goldGain)

        let computedGrade = gradeForGP(s.gp)
        if computedGrade > s.grade {
            s.grade = computedGrade
        }

        self.save = s
        saveToDisk()
        return s.grade > oldGrade ? s.grade : 0
    }

    private func gradeForGP(_ gp: Int) -> Int {
        let table = AssetManager.shared.levelTable
        if !table.isEmpty {
            var best = 1
            for entry in table {
                if gp >= entry.gp && entry.grade > best {
                    best = entry.grade
                }
            }
            return min(60, max(1, best))
        }
        var g = 1
        while g < 60 && gp >= (g * g * 120) {
            g += 1
        }
        return g
    }

    func grantLootItem(templateId: Int, count: Int = 1, strengthen: Int = 0) {
        guard var s = save else { return }
        let safeCount = max(1, count)

        // Support virtual currency template IDs used in Gunny drop/card tables
        switch templateId {
        case -100:
            s.gold += safeCount
            self.save = s
            saveToDisk()
            return
        case -200:
            s.money += safeCount
            self.save = s
            saveToDisk()
            return
        case -300:
            s.medal += safeCount
            self.save = s
            saveToDisk()
            return
        case -400:
            s.giftToken += safeCount
            self.save = s
            saveToDisk()
            return
        default:
            break
        }

        guard let tpl = AssetManager.shared.items[templateId] else { return }
        let isEquipBagItem = tpl.canEquip && ![10, 11, 12, 20, 40].contains(tpl.categoryId)

        if isEquipBagItem {
            for _ in 0..<safeCount {
                guard let freeSlot = (31...240).first(where: { s.equipBag[$0] == nil }) else { break }
                s.equipBag[freeSlot] = InventoryItem(
                    bagType: 0,
                    place: freeSlot,
                    itemId: s.nextItemId,
                    templateId: tpl.id,
                    count: 1,
                    strengthenLevel: max(0, strengthen),
                    strengthenExp: 0,
                    attackCompose: 0,
                    defendCompose: 0,
                    agilityCompose: 0,
                    luckCompose: 0,
                    isBinds: true,
                    pic: tpl.pic
                )
                s.nextItemId += 1
            }
        } else {
            let maxStack = max(1, tpl.maxCount)
            var remaining = safeCount

            if maxStack > 1 {
                for slot in s.propBag.keys.sorted() {
                    guard remaining > 0, var existing = s.propBag[slot], existing.templateId == tpl.id, existing.count < maxStack else {
                        continue
                    }
                    let add = min(remaining, maxStack - existing.count)
                    existing.count += add
                    remaining -= add
                    s.propBag[slot] = existing
                }
            }

            while remaining > 0 {
                guard let freeSlot = (0...240).first(where: { s.propBag[$0] == nil }) else { break }
                let stack = min(remaining, maxStack)
                s.propBag[freeSlot] = InventoryItem(
                    bagType: 1,
                    place: freeSlot,
                    itemId: s.nextItemId,
                    templateId: tpl.id,
                    count: stack,
                    strengthenLevel: 0,
                    strengthenExp: 0,
                    attackCompose: 0,
                    defendCompose: 0,
                    agilityCompose: 0,
                    luckCompose: 0,
                    isBinds: true,
                    pic: tpl.pic
                )
                s.nextItemId += 1
                remaining -= stack
            }
        }

        self.save = s
        saveToDisk()
    }

    // MARK: - Internal Helpers for Shop / Forge / Quests

    @discardableResult
    func spendCurrency(_ currency: ShopCurrencyKind, amount: Int) -> Bool {
        guard var s = save, amount >= 0 else { return false }
        switch currency {
        case .money:
            guard s.money >= amount else { return false }
            s.money -= amount
        case .gold:
            guard s.gold >= amount else { return false }
            s.gold -= amount
        case .giftToken:
            guard s.giftToken >= amount else { return false }
            s.giftToken -= amount
        case .medal:
            guard s.medal >= amount else { return false }
            s.medal -= amount
        case .offer:
            guard s.offer >= amount else { return false }
            s.offer -= amount
        case .other:
            return false
        }
        self.save = s
        saveToDisk()
        return true
    }

    func grantEquipDirectly(item: InventoryItem, preferEquipSlot: Int?) {
        guard var s = save else { return }
        var placed = item
        placed.bagType = 0
        if placed.itemId <= 0 {
            placed.itemId = s.nextItemId
            s.nextItemId += 1
        }
        if let slot = preferEquipSlot, slot >= 0, slot <= 30,
           let tpl = AssetManager.shared.items[item.templateId],
           canEquipSlot(slot, containCategory: tpl.categoryId) {
            if var oldEquipped = s.equipBag[slot],
               let freeInv = (31...240).first(where: { s.equipBag[$0] == nil }) {
                oldEquipped.place = freeInv
                s.equipBag[freeInv] = oldEquipped
            }
            placed.place = slot
            s.equipBag[slot] = placed
        } else if let freeInv = (31...240).first(where: { s.equipBag[$0] == nil }) {
            placed.place = freeInv
            s.equipBag[freeInv] = placed
        }
        self.save = s
        saveToDisk()
    }

    func replaceItem(inBag bagType: Int, place: Int, with item: InventoryItem?) {
        guard var s = save else { return }
        if bagType == 0 {
            if var it = item {
                it.bagType = 0
                it.place = place
                s.equipBag[place] = it
            } else {
                s.equipBag.removeValue(forKey: place)
            }
        } else if bagType == 1 {
            if var it = item {
                it.bagType = 1
                it.place = place
                s.propBag[place] = it
            } else {
                s.propBag.removeValue(forKey: place)
            }
        }
        self.save = s
        saveToDisk()
    }

    func consumeItem(inBag bagType: Int, place: Int, count: Int = 1) {
        guard var s = save else { return }
        let dec = max(1, count)
        if bagType == 0, var it = s.equipBag[place] {
            it.count -= dec
            if it.count <= 0 {
                s.equipBag.removeValue(forKey: place)
            } else {
                s.equipBag[place] = it
            }
        } else if bagType == 1, var it = s.propBag[place] {
            it.count -= dec
            if it.count <= 0 {
                s.propBag.removeValue(forKey: place)
            } else {
                s.propBag[place] = it
            }
        }
        self.save = s
        saveToDisk()
    }

    func isQuestClaimed(_ questId: Int) -> Bool {
        save?.claimedQuestIds.contains(questId) ?? false
    }

    func markQuestClaimed(_ questId: Int, gp: Int, gold: Int, money: Int, giftToken: Int, medal: Int, offer: Int) {
        guard var s = save else { return }
        if !s.claimedQuestIds.contains(questId) {
            s.claimedQuestIds.append(questId)
        }
        s.gp += max(0, gp)
        s.gold += max(0, gold)
        s.money += max(0, money)
        s.giftToken += max(0, giftToken)
        s.medal += max(0, medal)
        s.offer += max(0, offer)
        let newGrade = gradeForGP(s.gp)
        if newGrade > s.grade {
            s.grade = newGrade
        }
        self.save = s
        saveToDisk()
    }

    // MARK: - GM Gift Box Actions

    func gmAddCurrency(money: Int = 0, gold: Int = 0, giftToken: Int = 0, medal: Int = 0, offer: Int = 0) {
        guard var s = save else { return }
        s.money = max(0, s.money + money)
        s.gold = max(0, s.gold + gold)
        s.giftToken = max(0, s.giftToken + giftToken)
        s.medal = max(0, s.medal + medal)
        s.offer = max(0, s.offer + offer)
        self.save = s
        saveToDisk()
    }

    func gmAddLevels(_ deltaLevels: Int) {
        guard var s = save else { return }
        let targetGrade = max(1, min(60, s.grade + deltaLevels))
        s.grade = targetGrade
        if let entry = AssetManager.shared.levelTable.first(where: { $0.grade == targetGrade }) {
            s.gp = max(s.gp, entry.gp)
        } else {
            let fallbackGP = (targetGrade - 1) * (targetGrade - 1) * 120
            s.gp = max(s.gp, fallbackGP)
        }
        self.save = s
        saveToDisk()
    }

    func gmGrantStarterForgePack() {
        let items = AssetManager.shared.items

        // Strengthen stones (category 11, p1 in [2, 35])
        let strStones = items.values
            .filter { $0.categoryId == 11 && ($0.p1 == 2 || $0.p1 == 35) }
            .sorted { ($0.level, $0.id) < ($1.level, $1.id) }
        for lv in 1...5 {
            if let st = strStones.first(where: { $0.level == lv }) {
                grantLootItem(templateId: st.id, count: 10)
            }
        }
        if strStones.isEmpty {
            for fallbackId in [11018, 11019, 11020, 11021, 11022, 11023] where items[fallbackId] != nil {
                grantLootItem(templateId: fallbackId, count: 10)
            }
        }

        // Luck charms (p1 == 3) & God protection charm (p1 == 7)
        let luckCharms = items.values
            .filter { $0.categoryId == 11 && $0.p1 == 3 }
            .sorted { ($0.p2, $0.id) < ($1.p2, $1.id) }
        for charm in luckCharms.prefix(2) {
            grantLootItem(templateId: charm.id, count: 5)
        }
        if let godCharm = items.values.first(where: { $0.categoryId == 11 && $0.p1 == 7 }) {
            grantLootItem(templateId: godCharm.id, count: 5)
        }

        // Compose stones (p1 == 1, p3 in 1..4)
        for elem in 1...4 {
            let elemStones = items.values
                .filter { $0.categoryId == 11 && $0.p1 == 1 && $0.p3 == elem }
                .sorted { ($0.p4, $0.id) < ($1.p4, $1.id) }
            if let midStone = elemStones.dropFirst(min(2, max(0, elemStones.count - 1))).first ?? elemStones.first {
                grantLootItem(templateId: midStone.id, count: 5)
            }
        }
    }

    func gmGrantTemplateItem(templateId: Int, count: Int = 1, strengthen: Int = 0) {
        grantLootItem(templateId: templateId, count: count, strengthen: strengthen)
    }
}
