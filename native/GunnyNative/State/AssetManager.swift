import UIKit
import SpriteKit

final class AssetManager {
    static let shared = AssetManager()

    private let memImages = NSCache<NSString, UIImage>()
    private var frameSheetCache: [String: [SKTexture]] = [:]
    private let cacheLock = NSLock()
    private let diskDir: URL
    private let remoteCacheDir: URL
    private let urlSession: URLSession

    var endpoint: ServerEndpointConfig?

    private(set) var items: [Int: ItemTemplate] = [:]
    private(set) var maps: [Int: MapMeta] = [:]
    private(set) var orderedPvPMaps: [MapMeta] = []
    private(set) var balls: [Int: BallMeta] = [:]
    private(set) var weaponBalls: [Int: WeaponBallConfig] = [:]
    private(set) var strengthenRocks: [Int: Int] = [:]
    private(set) var shopItems: [Int: ShopItemListing] = [:]
    private(set) var shopTabs: [Int: [Int]] = [:]
    private(set) var pveDungeons: [PveDungeonMeta] = []
    private(set) var strengthenGoods: [StrengthenEvolutionRule] = []
    private(set) var fusionFormulas: [FusionFormulaRule] = []
    private(set) var levelTable: [LevelExpEntry] = []
    private(set) var offlineQuests: [QuestEntry] = []
    private(set) var swfAssets: [String: SWFSpriteSheetMeta] = [:]

    private(set) var atlasSprites: [String: AtlasSpriteMeta] = [:]
    private(set) var atlasAliases: [String: String] = [:]
    private(set) var monsterActions: [String: [String: String]] = [:]
    private(set) var uiFiles: [String: String] = [:]

    var nativeBundleRoot: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("NativeBundleAssets", isDirectory: true)
    }

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        self.diskDir = base.appendingPathComponent("GunnyNativeAssets", isDirectory: true)
        self.remoteCacheDir = base.appendingPathComponent("NativeBundleAssets_Remote", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: remoteCacheDir, withIntermediateDirectories: true)

        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        self.urlSession = URLSession(configuration: cfg)
        memImages.countLimit = 450

        loadNativeAtlasManifest()
        loadEmbeddedPakMetadata()
    }

    private func loadEmbeddedPakMetadata() {
        guard PakArchive.shared.isLoaded else { return }
        if let dbData = PakArchive.shared.data(for: "offline_db.json"),
           let dbJson = try? JSONSerialization.jsonObject(with: dbData) as? [String: Any] {
            applyBootstrapJSON(dbJson)
        }
        if let mfData = PakArchive.shared.data(for: "ui_layout_manifest.json"),
           let mfJson = try? JSONSerialization.jsonObject(with: mfData) as? [String: Any],
           let rawAssets = mfJson["assets"] as? [String: [String: Any]] {
            var parsed: [String: SWFSpriteSheetMeta] = [:]
            for (k, info) in rawAssets {
                let meta = SWFSpriteSheetMeta(
                    key: k.lowercased(),
                    w: info["w"] as? Int ?? 0,
                    h: info["h"] as? Int ?? 0,
                    cols: info["cols"] as? Int ?? 1,
                    frames: info["frames"] as? Int ?? 1,
                    fw: info["fw"] as? Int ?? (info["w"] as? Int ?? 0),
                    fh: info["fh"] as? Int ?? (info["h"] as? Int ?? 0)
                )
                parsed[k.lowercased()] = meta
            }
            self.swfAssets = parsed
        }
    }

    private func loadNativeAtlasManifest() {
        var loadedData: Data?
        if PakArchive.shared.isLoaded {
            loadedData = PakArchive.shared.data(for: "resource/native_v1/native_atlas.json")
        }
        if loadedData == nil {
            let manifestURL = nativeBundleRoot?.appendingPathComponent("native_atlas.json")
                ?? Bundle.main.url(forResource: "native_atlas", withExtension: "json", subdirectory: "NativeBundleAssets")
                ?? Bundle.main.url(forResource: "native_atlas", withExtension: "json")
            if let url = manifestURL {
                loadedData = try? Data(contentsOf: url)
            }
        }
        guard let data = loadedData,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }

        if let ui = root["ui"] as? [String: String] {
            var parsedUI: [String: String] = [:]
            for (k, v) in ui {
                parsedUI[k.lowercased()] = v
            }
            self.uiFiles = parsedUI
        }

        if let monsters = root["monsters"] as? [String: [String: String]] {
            var parsedMonsters: [String: [String: String]] = [:]
            for (livingKey, actionMap) in monsters {
                var lowerActions: [String: String] = [:]
                for (act, spriteKey) in actionMap {
                    lowerActions[act.lowercased()] = spriteKey.lowercased()
                }
                parsedMonsters[livingKey.lowercased()] = lowerActions
            }
            self.monsterActions = parsedMonsters
        }

        var parsedSprites: [String: AtlasSpriteMeta] = [:]
        var parsedAliases: [String: String] = [:]

        if let sprites = root["sprites"] as? [String: [String: Any]] {
            for (rawKey, info) in sprites {
                let fw = (info["fw"] as? NSNumber)?.intValue ?? 0
                let fh = (info["fh"] as? NSNumber)?.intValue ?? 0
                // Filter out 1x1 blank placeholders (e.g. wing_game_15001, living151_die, shootmovie58, shootmovie72)
                guard fw > 4, fh > 4 else { continue }

                let cols = max(1, (info["cols"] as? NSNumber)?.intValue ?? 1)
                let rows = max(1, (info["rows"] as? NSNumber)?.intValue ?? 1)
                let frames = max(1, (info["frames"] as? NSNumber)?.intValue ?? 1)
                let fps = (info["fps"] as? NSNumber)?.doubleValue ?? 24.0
                let relPath = info["relPath"] as? String ?? ""
                guard !relPath.isEmpty else { continue }

                let key = rawKey.lowercased()
                let meta = AtlasSpriteMeta(
                    key: key,
                    category: info["category"] as? String ?? "",
                    inBundle: info["inBundle"] as? Bool ?? false,
                    relPath: relPath,
                    cols: cols,
                    rows: rows,
                    frames: frames,
                    fw: fw,
                    fh: fh,
                    fps: fps
                )
                parsedSprites[key] = meta

                if let aliases = info["aliases"] as? [String] {
                    for alias in aliases {
                        parsedAliases[alias.lowercased()] = key
                    }
                }
            }
        }

        if let aliases = root["aliases"] as? [String: String] {
            for (rawAlias, rawTarget) in aliases {
                let target = rawTarget.lowercased()
                if parsedSprites[target] != nil {
                    parsedAliases[rawAlias.lowercased()] = target
                }
            }
        }

        self.atlasSprites = parsedSprites
        self.atlasAliases = parsedAliases
    }

    func applyBootstrapJSON(_ json: [String: Any]) {
        var newMaps: [Int: MapMeta] = [:]
        if let arr = json["maps"] as? [[String: Any]] {
            for m in arr {
                let id = m["id"] as? Int ?? 0
                guard id > 0 else { continue }
                newMaps[id] = MapMeta(
                    id: id,
                    name: m["name"] as? String ?? "Map \(id)",
                    foreW: m["foreW"] as? Int ?? 1500,
                    foreH: m["foreH"] as? Int ?? 1000,
                    deadW: m["deadW"] as? Int ?? 0,
                    deadH: m["deadH"] as? Int ?? 0,
                    hasFore: m["hasFore"] as? Bool ?? false,
                    hasBack: m["hasBack"] as? Bool ?? true,
                    hasDead: m["hasDead"] as? Bool ?? false,
                    type: m["type"] as? Int ?? 3,
                    posX: m["posX"] as? String ?? "",
                    posX1: m["posX1"] as? String ?? "",
                    weight: (m["weight"] as? NSNumber)?.doubleValue ?? 70.0,
                    dragIndex: (m["dragIndex"] as? NSNumber)?.doubleValue ?? 1.0,
                    backMusic: m["backMusic"] as? String ?? ""
                )
            }
        }
        self.maps = newMaps
        self.orderedPvPMaps = newMaps.values
            .filter { $0.id >= 1001 && $0.id <= 1400 && ($0.type == 2 || $0.type == 3 || $0.type == 1) }
            .sorted { $0.id < $1.id }

        var newBalls: [Int: BallMeta] = [:]
        if let arr = json["balls"] as? [[String: Any]] {
            let parseBool: (Any?) -> Bool = { val in
                if let b = val as? Bool { return b }
                if let n = val as? NSNumber { return n.intValue != 0 }
                if let s = val as? String { return s == "true" || s == "1" }
                return false
            }
            for b in arr {
                let id = b["id"] as? Int ?? 0
                guard id > 0 else { continue }
                newBalls[id] = BallMeta(
                    id: id,
                    name: b["name"] as? String ?? "",
                    power: (b["power"] as? NSNumber)?.doubleValue ?? 1.0,
                    radii: b["radii"] as? Int ?? 45,
                    craterId: b["craterId"] as? Int ?? 101,
                    spinV: b["spinV"] as? Int ?? 0,
                    amount: b["amount"] as? Int ?? 1,
                    flyingPartical: b["flyingPartical"] as? String ?? "",
                    bombPartical: b["bombPartical"] as? String ?? "",
                    shootSound: b["shootSound"] as? String ?? "",
                    bombSound: b["bombSound"] as? String ?? "",
                    isSpin: parseBool(b["isSpin"]),
                    shake: parseBool(b["shake"]),
                    mass: (b["mass"] as? NSNumber)?.doubleValue ?? 10.0,
                    wind: (b["wind"] as? NSNumber)?.doubleValue ?? 240.0,
                    dragIndex: (b["dragIndex"] as? NSNumber)?.doubleValue ?? 1.0,
                    weight: (b["weight"] as? NSNumber)?.doubleValue ?? 70.0,
                    hasTunnel: b["hasTunnel"] == nil ? true : parseBool(b["hasTunnel"])
                )
            }
        }
        self.balls = newBalls

        var newWB: [Int: WeaponBallConfig] = [:]
        if let dict = json["ballConfigs"] as? [String: [String: Any]] {
            for (k, v) in dict {
                if let tid = Int(k) {
                    newWB[tid] = WeaponBallConfig(
                        common: v["common"] as? Int ?? 1,
                        wound: v["wound"] as? Int ?? 1,
                        multi: v["multi"] as? Int ?? 1,
                        special: v["special"] as? Int ?? 1
                    )
                }
            }
        }
        self.weaponBalls = newWB

        var newItems: [Int: ItemTemplate] = [:]
        if let rows = json["items"] as? [[Any]] {
            for r in rows where r.count >= 20 {
                let id = r[0] as? Int ?? 0
                guard id > 0 else { continue }
                let cat = r[2] as? Int ?? 0
                let canComp = r.count >= 21 ? ((r[20] as? Int ?? 0) != 0) : [1, 2, 5, 7, 8, 9, 27].contains(cat)
                let fusType = r.count >= 22 ? (r[21] as? Int ?? 0) : ([8, 9, 11, 35].contains(cat) ? 1 : 0)
                let lv = r.count >= 23 ? max(1, r[22] as? Int ?? 1) : 1
                let fusRate = r.count >= 24 ? (r[23] as? Int ?? 0) : 0
                let fusNeed = r.count >= 25 ? (r[24] as? Int ?? 0) : 0
                let maxCnt = r.count >= 26 ? max(1, r[25] as? Int ?? 999) : 999
                newItems[id] = ItemTemplate(
                    id: id,
                    name: r[1] as? String ?? "Vật phẩm #\(id)",
                    categoryId: cat,
                    pic: r[3] as? String ?? "",
                    needSex: r[4] as? Int ?? 0,
                    quality: r[5] as? Int ?? 1,
                    attack: r[6] as? Int ?? 0,
                    defence: r[7] as? Int ?? 0,
                    agility: r[8] as? Int ?? 0,
                    luck: r[9] as? Int ?? 0,
                    canStrengthen: (r[10] as? Int ?? 0) != 0,
                    canEquip: (r[11] as? Int ?? 0) != 0,
                    p1: r[12] as? Int ?? 0,
                    p2: r[13] as? Int ?? 0,
                    p3: r[14] as? Int ?? 0,
                    p4: r[15] as? Int ?? 0,
                    p5: r[16] as? Int ?? 20,
                    p6: r[17] as? Int ?? 65,
                    p7: r[18] as? Int ?? 0,
                    p8: r[19] as? Int ?? 0,
                    canCompose: canComp,
                    fusionType: fusType,
                    level: lv,
                    fusionRate: fusRate,
                    fusionNeedRate: fusNeed,
                    maxCount: maxCnt
                )
            }
        }
        self.items = newItems

        var newStr: [Int: Int] = [:]
        if let arr = json["strengthen"] as? [[String: Any]] {
            for s in arr {
                if let lv = s["lv"] as? Int, let rock = s["rock"] as? Int {
                    newStr[lv] = rock
                }
            }
        }
        self.strengthenRocks = newStr

        var newShopItems: [Int: ShopItemListing] = [:]
        if let arr = json["shopItems"] as? [[String: Any]] {
            for s in arr {
                let id = s["id"] as? Int ?? 0
                let tid = s["templateId"] as? Int ?? 0
                guard id > 0, tid > 0 else { continue }
                let buyType = s["buyType"] as? Int ?? 0
                let rawTiers: [(Int, String, String, String)] = [
                    (1, "aUnit", "aPrice1", "aValue1"),
                    (2, "bUnit", "bPrice1", "bValue1"),
                    (3, "cUnit", "cPrice1", "cValue1")
                ]
                var tiers: [ShopPriceTier] = []
                for (tIdx, uKey, pKey, vKey) in rawTiers {
                    let unit = s[uKey] as? Int ?? -1
                    let priceCode = s[pKey] as? Int ?? -1
                    let priceVal = s[vKey] as? Int ?? 0
                    if unit >= 0 && priceVal > 0 {
                        tiers.append(ShopPriceTier(
                            tierType: tIdx,
                            unit: unit,
                            currencyCode: priceCode,
                            priceValue: priceVal,
                            buyType: buyType
                        ))
                    }
                }
                guard !tiers.isEmpty else { continue }
                newShopItems[id] = ShopItemListing(
                    id: id,
                    shopId: s["shopId"] as? Int ?? 1,
                    templateId: tid,
                    buyType: buyType,
                    isBind: s["isBind"] as? Int ?? 1,
                    isVouch: s["isVouch"] as? Int ?? 0,
                    label: s["label"] as? Int ?? 0,
                    beat: s["beat"] as? Int ?? 1,
                    isCheap: s["isCheap"] as? Bool ?? false,
                    limitCount: s["limitCount"] as? Int ?? 0,
                    tiers: tiers
                )
            }
        }
        self.shopItems = newShopItems

        var newShopTabs: [Int: [Int]] = [:]
        if let dict = json["shopTabs"] as? [String: [Any]] {
            for (k, rawIds) in dict {
                if let tabId = Int(k) {
                    newShopTabs[tabId] = rawIds.compactMap { $0 as? Int }
                }
            }
        }
        self.shopTabs = newShopTabs

        var newPve: [PveDungeonMeta] = []
        if let arr = json["pveList"] as? [[String: Any]] {
            for p in arr {
                let id = p["id"] as? Int ?? 0
                guard id > 0 else { continue }
                newPve.append(PveDungeonMeta(
                    id: id,
                    name: p["name"] as? String ?? "Ải #\(id)",
                    type: p["type"] as? Int ?? 0,
                    levelLimits: p["levelLimits"] as? Int ?? 0,
                    pic: p["pic"] as? String ?? "",
                    description: p["description"] as? String ?? "",
                    ordering: p["ordering"] as? Int ?? 0,
                    adviceTips: p["adviceTips"] as? String ?? "",
                    bossFightNeedMoney: p["bossFightNeedMoney"] as? String ?? "",
                    hasSimple: p["hasSimple"] as? Bool ?? false,
                    hasNormal: p["hasNormal"] as? Bool ?? false,
                    hasHard: p["hasHard"] as? Bool ?? false,
                    hasTerror: p["hasTerror"] as? Bool ?? false,
                    simpleDrops: p["simpleDrops"] as? [Int] ?? [],
                    normalDrops: p["normalDrops"] as? [Int] ?? [],
                    hardDrops: p["hardDrops"] as? [Int] ?? [],
                    terrorDrops: p["terrorDrops"] as? [Int] ?? []
                ))
            }
        }
        self.pveDungeons = newPve.sorted {
            if $0.ordering != $1.ordering { return $0.ordering < $1.ordering }
            return $0.id < $1.id
        }

        if let sgArr = json["strengthenGoods"] as? [[String: Any]] {
            self.strengthenGoods = sgArr.map {
                StrengthenEvolutionRule(
                    level: $0["lv"] as? Int ?? 0,
                    currentEquip: $0["cur"] as? Int ?? 0,
                    gainEquip: $0["gain"] as? Int ?? 0,
                    originEquip: $0["orig"] as? Int ?? 0
                )
            }
        }

        if let fArr = json["fusions"] as? [[String: Any]] {
            self.fusionFormulas = fArr.map {
                FusionFormulaRule(
                    id: $0["id"] as? Int ?? 0,
                    items: [$0["i1"] as? Int ?? 0, $0["i2"] as? Int ?? 0, $0["i3"] as? Int ?? 0, $0["i4"] as? Int ?? 0],
                    reward: $0["reward"] as? Int ?? 0
                )
            }
        }

        if let lvArr = json["levels"] as? [[String: Any]] {
            self.levelTable = lvArr.map {
                LevelExpEntry(
                    grade: $0["grade"] as? Int ?? 1,
                    gp: $0["gp"] as? Int ?? 0,
                    blood: $0["blood"] as? Int ?? 1000
                )
            }.sorted { $0.grade < $1.grade }
        }

        if let qArr = json["quests"] as? [[String: Any]] {
            self.offlineQuests = qArr.compactMap { q in
                let qid = q["id"] as? Int ?? 0
                guard qid > 0 else { return nil }
                let conds = (q["conditions"] as? [[String: Any]] ?? []).map { c in
                    QuestConditionItem(
                        id: c["id"] as? Int ?? 0,
                        type: c["type"] as? Int ?? 0,
                        title: c["title"] as? String ?? "",
                        current: 0,
                        target: max(1, c["para2"] as? Int ?? 1),
                        isComplete: false,
                        isOptional: c["isOptional"] as? Bool ?? false
                    )
                }
                let rws = (q["itemRewards"] as? [[String: Any]] ?? []).map { r in
                    QuestRewardItem(
                        templateId: r["templateId"] as? Int ?? 0,
                        count: max(1, r["count"] as? Int ?? 1),
                        validDate: r["validDate"] as? Int ?? 0,
                        isSelect: r["isSelect"] as? Bool ?? false,
                        strengthenLevel: r["strengthenLevel"] as? Int ?? 0,
                        attackCompose: r["attackCompose"] as? Int ?? 0,
                        defendCompose: r["defendCompose"] as? Int ?? 0,
                        agilityCompose: r["agilityCompose"] as? Int ?? 0,
                        luckCompose: r["luckCompose"] as? Int ?? 0,
                        isBind: r["isBind"] as? Bool ?? true
                    )
                }
                return QuestEntry(
                    id: qid,
                    questType: q["questType"] as? Int ?? 0,
                    title: q["title"] as? String ?? "Nhiệm vụ #\(qid)",
                    detail: q["detail"] as? String ?? "",
                    objective: q["objective"] as? String ?? "",
                    needMinLevel: q["needMinLevel"] as? Int ?? 1,
                    needMaxLevel: q["needMaxLevel"] as? Int ?? 99,
                    canRepeat: q["canRepeat"] as? Bool ?? false,
                    repeatFinish: 0,
                    randDouble: 1,
                    isAccepted: true,
                    isComplete: false,
                    canClaim: conds.isEmpty,
                    gp: q["gp"] as? Int ?? 0,
                    gold: q["gold"] as? Int ?? 0,
                    money: q["money"] as? Int ?? 0,
                    giftToken: q["giftToken"] as? Int ?? 0,
                    medal: q["medal"] as? Int ?? 0,
                    offer: q["offer"] as? Int ?? 0,
                    itemRewards: rws,
                    conditions: conds
                )
            }
        }
    }

    func iconPath(for tpl: ItemTemplate) -> String {
        let sexChar = tpl.needSex == 2 ? "f" : "m"
        let pic = tpl.pic.isEmpty ? "default" : tpl.pic
        switch tpl.categoryId {
        case 1: return "/resource/v1.1/image/equip/\(sexChar)/head/\(pic)/icon_1.png"
        case 2: return "/resource/v1.1/image/equip/\(sexChar)/glass/\(pic)/icon_1.png"
        case 3: return "/resource/v1.1/image/equip/\(sexChar)/hair/\(pic)/icon_1.png"
        case 4: return "/resource/v1.1/image/equip/\(sexChar)/eff/\(pic)/icon_1.png"
        case 5: return "/resource/v1.1/image/equip/\(sexChar)/cloth/\(pic)/icon_1.png"
        case 6: return "/resource/v1.1/image/equip/\(sexChar)/face/\(pic)/icon_1.png"
        case 7, 27: return "/resource/v1.1/image/arm/\(pic)/1/icon.png"
        case 8: return "/resource/v1.1/image/equip/armlet/\(pic)/icon.png"
        case 9: return "/resource/v1.1/image/equip/ring/\(pic)/icon.png"
        case 10: return "/resource/v1.1/image/prop/\(pic)/icon.png"
        case 11, 12, 20, 40: return "/resource/v1.1/image/unfrightprop/\(pic)/icon.png"
        case 13: return "/resource/v1.1/image/equip/\(sexChar)/suits/\(pic)/icon_1.png"
        case 14: return "/resource/v1.1/image/equip/necklace/\(pic)/icon.png"
        case 15: return "/resource/v1.1/image/equip/wing/\(pic)/icon.png"
        case 17, 31: return "/resource/v1.1/image/equip/offhand/\(pic)/icon.png"
        default: return "/resource/v1.1/image/unfrightprop/\(pic)/icon.png"
        }
    }

    func loadImage(relativePath: String, fallbackPath: String? = nil, completion: @escaping (UIImage?) -> Void) {
        let key = relativePath as NSString
        if let cached = memImages.object(forKey: key) {
            completion(cached)
            return
        }

        if PakArchive.shared.isLoaded {
            if let pakImg = PakArchive.shared.image(for: relativePath) {
                memImages.setObject(pakImg, forKey: key)
                completion(pakImg)
                return
            }
            if let fb = fallbackPath, fb != relativePath, let pakFb = PakArchive.shared.image(for: fb) {
                memImages.setObject(pakFb, forKey: fb as NSString)
                completion(pakFb)
                return
            }
        }

        let safeFile = relativePath.replacingOccurrences(of: "/", with: "__")
        let diskPath = diskDir.appendingPathComponent(safeFile)
        if let data = try? Data(contentsOf: diskPath), let img = UIImage(data: data) {
            memImages.setObject(img, forKey: key)
            completion(img)
            return
        }

        guard let ep = endpoint, let url = ep.buildURL(path: relativePath) else {
            completion(nil)
            return
        }

        var req = URLRequest(url: url)
        if !ep.inviteToken.isEmpty { req.setValue(ep.inviteToken, forHTTPHeaderField: "X-Gunny-Invite") }
        if !ep.hostKey.isEmpty { req.setValue(ep.hostKey, forHTTPHeaderField: "X-Gunny-Host-Key") }

        urlSession.dataTask(with: req) { [weak self] data, resp, _ in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 200
            if code == 200, let data = data, let img = UIImage(data: data) {
                try? data.write(to: diskPath, options: .atomic)
                self.memImages.setObject(img, forKey: key)
                DispatchQueue.main.async { completion(img) }
            } else if let fb = fallbackPath, fb != relativePath {
                self.loadImage(relativePath: fb, fallbackPath: nil, completion: completion)
            } else {
                DispatchQueue.main.async { completion(nil) }
            }
        }.resume()
    }

    func loadChibiGameFrames(relativePath: String, fallbackPath: String? = nil, completion: @escaping ([SKTexture]?) -> Void) {
        cacheLock.lock()
        if let existing = frameSheetCache[relativePath] {
            cacheLock.unlock()
            completion(existing)
            return
        }
        cacheLock.unlock()

        loadImage(relativePath: relativePath, fallbackPath: fallbackPath) { [weak self] img in
            guard let self = self, let cg = img?.cgImage else {
                completion(nil)
                return
            }
            let cols = 13
            let rows = 3
            let fw = cg.width / cols
            let fh = cg.height / rows
            guard fw >= 20 && fh >= 20 else {
                completion([SKTexture(cgImage: cg)])
                return
            }
            var frames: [SKTexture] = []
            frames.reserveCapacity(cols * rows)
            for row in 0..<rows {
                for col in 0..<cols {
                    let rect = CGRect(x: col * fw, y: row * fh, width: fw, height: fh)
                    if let sub = cg.cropping(to: rect) {
                        let tex = SKTexture(cgImage: sub)
                        tex.filteringMode = .linear
                        frames.append(tex)
                    }
                }
            }
            self.cacheLock.lock()
            self.frameSheetCache[relativePath] = frames
            self.cacheLock.unlock()
            completion(frames)
        }
    }

    // MARK: - Native Bundle & Atlas Assets

    func bundledAudioURL(subDir: String, id: String) -> URL? {
        let cleanId = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanId.isEmpty, let root = nativeBundleRoot else { return nil }
        let url = root.appendingPathComponent(subDir, isDirectory: true)
            .appendingPathComponent("\(cleanId).m4a")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func loadRemoteAudioURL(subDir: String, id: String, completion: @escaping (URL?) -> Void) {
        let cleanId = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanId.isEmpty else {
            completion(nil)
            return
        }

        if let bundled = bundledAudioURL(subDir: subDir, id: cleanId) {
            completion(bundled)
            return
        }

        let cachedURL = remoteCacheDir
            .appendingPathComponent(subDir, isDirectory: true)
            .appendingPathComponent("\(cleanId).m4a")
        if FileManager.default.fileExists(atPath: cachedURL.path),
           let attrs = try? FileManager.default.attributesOfItem(atPath: cachedURL.path),
           (attrs[.size] as? Int ?? 0) > 0 {
            completion(cachedURL)
            return
        }

        let relPath = "/resource/native_v1/\(subDir)/\(cleanId).m4a"
        guard let ep = endpoint, let url = ep.buildURL(path: relPath) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }

        var req = URLRequest(url: url)
        if !ep.inviteToken.isEmpty { req.setValue(ep.inviteToken, forHTTPHeaderField: "X-Gunny-Invite") }
        if !ep.hostKey.isEmpty { req.setValue(ep.hostKey, forHTTPHeaderField: "X-Gunny-Host-Key") }

        urlSession.dataTask(with: req) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 200
            if code == 200, let data = data, !data.isEmpty {
                try? FileManager.default.createDirectory(
                    at: cachedURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                do {
                    try data.write(to: cachedURL, options: .atomic)
                    DispatchQueue.main.async { completion(cachedURL) }
                } catch {
                    DispatchQueue.main.async { completion(nil) }
                }
            } else {
                DispatchQueue.main.async { completion(nil) }
            }
        }.resume()
    }

    func swfImage(_ relKey: String) -> UIImage? {
        let clean = relKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty else { return nil }
        let path = clean.hasPrefix("native_ui/") ? clean : "native_ui/\(clean)"
        let cacheKey = ("swf:" + path) as NSString
        if let cached = memImages.object(forKey: cacheKey) {
            return cached
        }
        if let img = PakArchive.shared.image(for: path) {
            memImages.setObject(img, forKey: cacheKey)
            return img
        }
        return nil
    }

    func swfFrames(_ relKey: String) -> [UIImage]? {
        let clean = relKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty else { return nil }
        let stripKey = clean.hasPrefix("native_ui/") ? clean : "native_ui/\(clean)"
        if let meta = swfAssets[stripKey], meta.frames > 1, meta.fw > 0, meta.fh > 0,
           let stripImg = swfImage(stripKey), let cg = stripImg.cgImage {
            var res: [UIImage] = []
            for i in 0..<meta.frames {
                let rect = CGRect(x: i * meta.fw, y: 0, width: meta.fw, height: meta.fh)
                if rect.maxX <= CGFloat(cg.width), rect.maxY <= CGFloat(cg.height),
                   let sub = cg.cropping(to: rect) {
                    res.append(UIImage(cgImage: sub))
                }
            }
            if !res.isEmpty { return res }
        }
        if let single = swfImage(stripKey) {
            return [single]
        }
        return nil
    }

    func craterBitmaps(craterId: Int) -> (crater: UIImage?, brink: UIImage?) {
        let cid = craterId > 0 ? craterId : 101
        let cKey = "resource/v1.1/image/bomb/crater/\(cid)/crater.png"
        let bKey = "resource/v1.1/image/bomb/crater/\(cid)/craterbrink.png"
        let cFb = "resource/v1.1/image/bomb/crater/101/crater.png"
        let bFb = "resource/v1.1/image/bomb/crater/101/craterbrink.png"
        let cImg = PakArchive.shared.image(for: cKey) ?? PakArchive.shared.image(for: cFb)
        let bImg = PakArchive.shared.image(for: bKey) ?? PakArchive.shared.image(for: bFb)
        return (cImg, bImg)
    }

    func bundledUIImage(named key: String) -> UIImage? {
        let lower = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !lower.isEmpty else { return nil }

        let cacheKey = "native_ui:\(lower)" as NSString
        if let cached = memImages.object(forKey: cacheKey) {
            return cached
        }

        if PakArchive.shared.isLoaded {
            if let relPath = uiFiles[lower], let img = PakArchive.shared.image(for: "resource/native_v1/\(relPath)") {
                memImages.setObject(img, forKey: cacheKey)
                return img
            }
            for ext in ["png", "jpg"] {
                if let img = PakArchive.shared.image(for: "resource/native_v1/ui/\(lower).\(ext)") {
                    memImages.setObject(img, forKey: cacheKey)
                    return img
                }
            }
        }

        guard let root = nativeBundleRoot else { return nil }

        if let relPath = uiFiles[lower] {
            let url = root.appendingPathComponent(relPath)
            if FileManager.default.fileExists(atPath: url.path),
               let img = UIImage(contentsOfFile: url.path) {
                memImages.setObject(img, forKey: cacheKey)
                return img
            }
        }

        for ext in ["png", "jpg"] {
            let url = root.appendingPathComponent("ui", isDirectory: true)
                .appendingPathComponent("\(lower).\(ext)")
            if FileManager.default.fileExists(atPath: url.path),
               let img = UIImage(contentsOfFile: url.path) {
                memImages.setObject(img, forKey: cacheKey)
                return img
            }
        }
        return nil
    }

    func loadAtlasAnimation(key: String, fallbackKey: String? = nil, completion: @escaping ([SKTexture]?, Double) -> Void) {
        let lowerKey = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let resolvedKey = atlasAliases[lowerKey] ?? lowerKey

        guard let meta = atlasSprites[resolvedKey] else {
            if let fb = fallbackKey, fb.lowercased() != lowerKey {
                loadAtlasAnimation(key: fb, fallbackKey: nil, completion: completion)
            } else {
                DispatchQueue.main.async { completion(nil, 24.0) }
            }
            return
        }

        let cacheKey = "atlas:\(resolvedKey)"
        cacheLock.lock()
        if let existing = frameSheetCache[cacheKey] {
            cacheLock.unlock()
            DispatchQueue.main.async { completion(existing, meta.fps) }
            return
        }
        cacheLock.unlock()

        let finishWithImage: (UIImage) -> Void = { [weak self] img in
            guard let self = self else { return }
            let frames = self.sliceAtlasFrames(image: img, meta: meta)
            if !frames.isEmpty {
                self.cacheLock.lock()
                self.frameSheetCache[cacheKey] = frames
                self.cacheLock.unlock()
                DispatchQueue.main.async { completion(frames, meta.fps) }
            } else if let fb = fallbackKey, fb.lowercased() != lowerKey {
                self.loadAtlasAnimation(key: fb, fallbackKey: nil, completion: completion)
            } else {
                DispatchQueue.main.async { completion(nil, meta.fps) }
            }
        }

        if PakArchive.shared.isLoaded,
           let pakImg = PakArchive.shared.image(for: "resource/native_v1/\(meta.relPath)") {
            finishWithImage(pakImg)
            return
        }

        if meta.inBundle, let bundleURL = nativeBundleRoot?.appendingPathComponent(meta.relPath),
           FileManager.default.fileExists(atPath: bundleURL.path),
           let img = UIImage(contentsOfFile: bundleURL.path) {
            finishWithImage(img)
            return
        }

        let cachedURL = remoteCacheDir.appendingPathComponent(meta.relPath)
        if FileManager.default.fileExists(atPath: cachedURL.path),
           let img = UIImage(contentsOfFile: cachedURL.path) {
            finishWithImage(img)
            return
        }

        let remotePath = "/resource/native_v1/\(meta.relPath)"
        guard let ep = endpoint, let url = ep.buildURL(path: remotePath) else {
            if let fb = fallbackKey, fb.lowercased() != lowerKey {
                loadAtlasAnimation(key: fb, fallbackKey: nil, completion: completion)
            } else {
                DispatchQueue.main.async { completion(nil, meta.fps) }
            }
            return
        }

        var req = URLRequest(url: url)
        if !ep.inviteToken.isEmpty { req.setValue(ep.inviteToken, forHTTPHeaderField: "X-Gunny-Invite") }
        if !ep.hostKey.isEmpty { req.setValue(ep.hostKey, forHTTPHeaderField: "X-Gunny-Host-Key") }

        urlSession.dataTask(with: req) { [weak self] data, resp, _ in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 200
            if code == 200, let data = data, let img = UIImage(data: data) {
                try? FileManager.default.createDirectory(
                    at: cachedURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try? data.write(to: cachedURL, options: .atomic)
                finishWithImage(img)
            } else if let fb = fallbackKey, fb.lowercased() != lowerKey {
                self.loadAtlasAnimation(key: fb, fallbackKey: nil, completion: completion)
            } else {
                DispatchQueue.main.async { completion(nil, meta.fps) }
            }
        }.resume()
    }

    private func sliceAtlasFrames(image: UIImage, meta: AtlasSpriteMeta) -> [SKTexture] {
        guard let cg = image.cgImage else { return [] }
        let fw = meta.fw
        let fh = meta.fh
        guard fw > 4, fh > 4 else { return [] }

        var frames: [SKTexture] = []
        frames.reserveCapacity(meta.frames)

        outer: for row in 0..<meta.rows {
            for col in 0..<meta.cols {
                if frames.count >= meta.frames { break outer }
                let x = col * fw
                let y = row * fh
                guard x + fw <= cg.width, y + fh <= cg.height else { continue }
                let rect = CGRect(x: x, y: y, width: fw, height: fh)
                if let sub = cg.cropping(to: rect) {
                    let tex = SKTexture(cgImage: sub)
                    tex.filteringMode = .linear
                    frames.append(tex)
                }
            }
        }
        return frames
    }

    func loadBulletFrames(ballId: Int, completion: @escaping ([SKTexture]?, Double) -> Void) {
        loadAtlasAnimation(key: "bullet\(ballId)", fallbackKey: "bullet1", completion: completion)
    }

    func loadShootMuzzleFrames(ballId: Int, completion: @escaping ([SKTexture]?, Double) -> Void) {
        loadAtlasAnimation(key: "shootmovie\(ballId)", fallbackKey: "shootmovie1", completion: completion)
    }

    func loadExplosionFrames(bombPartical: String, ballId: Int, completion: @escaping ([SKTexture]?, Double) -> Void) {
        let trimmed = bombPartical.trimmingCharacters(in: .whitespacesAndNewlines)
        let secondary = "blastoutmovie\(ballId)"
        let primary: String
        if trimmed.isEmpty {
            primary = secondary
        } else if trimmed.lowercased().hasPrefix("blastoutmovie") {
            primary = trimmed
        } else {
            primary = "blastoutmovie\(trimmed)"
        }

        if primary.lowercased() != secondary.lowercased() {
            loadAtlasAnimation(key: primary, fallbackKey: nil) { [weak self] frames, fps in
                if let frames = frames, !frames.isEmpty {
                    completion(frames, fps)
                } else {
                    self?.loadAtlasAnimation(key: secondary, fallbackKey: "blastoutmovie1", completion: completion)
                }
            }
        } else {
            loadAtlasAnimation(key: primary, fallbackKey: "blastoutmovie1", completion: completion)
        }
    }

    func loadWingTextures(wingPic: String, completion: @escaping ([SKTexture]?, Double) -> Void) {
        let trimmed = wingPic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased() != "default" else {
            DispatchQueue.main.async { completion(nil, 12.0) }
            return
        }

        loadAtlasAnimation(key: "wing_\(trimmed.lowercased())") { [weak self] frames, fps in
            if let frames = frames, !frames.isEmpty {
                completion(frames, fps)
                return
            }
            self?.loadImage(relativePath: "/resource/v1.1/image/equip/wing/\(trimmed)/icon.png") { img in
                if let img = img {
                    let tex = SKTexture(image: img)
                    tex.filteringMode = .linear
                    DispatchQueue.main.async { completion([tex], 12.0) }
                } else {
                    DispatchQueue.main.async { completion(nil, 12.0) }
                }
            }
        }
    }

    func loadMonsterActionFrames(modelId: String, action: String, completion: @escaping ([SKTexture]?, Double) -> Void) {
        let livingKey = modelId.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ".")
            .last?
            .lowercased() ?? ""
        guard !livingKey.isEmpty else {
            DispatchQueue.main.async { completion(nil, 24.0) }
            return
        }

        let reqAction = action.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let actionKey = reqAction.isEmpty ? "stand" : reqAction
        let primaryKey = monsterActions[livingKey]?[actionKey] ?? "\(livingKey)_\(actionKey)"
        let fallbackKey: String? = (actionKey != "stand")
            ? (monsterActions[livingKey]?["stand"] ?? "\(livingKey)_stand")
            : nil

        loadAtlasAnimation(key: primaryKey, fallbackKey: fallbackKey, completion: completion)
    }

    static func parseStyleParts(_ style: String, sex: Bool) -> (sexFolder: String, head: String, glass: String, hair: String, eff: String, cloth: String, face: String, arm: String, wing: String) {
        let sFolder = sex ? "m" : "f"
        let parts = style.components(separatedBy: ",")
        func picAt(_ idx: Int, def: String) -> String {
            guard idx < parts.count else { return def }
            let segs = parts[idx].components(separatedBy: "|")
            if segs.count >= 2 && !segs[1].isEmpty {
                return segs[1]
            }
            if let tid = Int(segs[0]), tid > 0, let tpl = AssetManager.shared.items[tid], !tpl.pic.isEmpty {
                return tpl.pic
            }
            return def
        }
        let wingFromPlayer = picAt(8, def: "")
        let wingFromBot = parts.count > 13 ? picAt(13, def: "") : ""
        let resolvedWing = !wingFromPlayer.isEmpty ? wingFromPlayer : wingFromBot
        return (
            sFolder,
            picAt(0, def: "default"),
            picAt(1, def: ""),
            picAt(2, def: "default"),
            picAt(3, def: ""),
            picAt(4, def: "default"),
            picAt(5, def: "default"),
            picAt(6, def: "axe"),
            resolvedWing
        )
    }

    static func parseSuitsPic(_ style: String) -> String {
        let parts = style.components(separatedBy: ",")
        for idx in [7, 11] {
            guard idx < parts.count else { continue }
            let segs = parts[idx].components(separatedBy: "|")
            let tid = Int(segs[0]) ?? 0
            if tid > 0, let tpl = AssetManager.shared.items[tid], tpl.categoryId == 13 {
                return !tpl.pic.isEmpty ? tpl.pic : (segs.count >= 2 ? segs[1] : "")
            }
            if idx == 7 && segs.count >= 2 && !segs[1].isEmpty && tid == 0 {
                return segs[1]
            }
        }
        return ""
    }

    static func previewProfile(base: PlayerProfile, applying tpl: ItemTemplate) -> PlayerProfile {
        var copy = base
        var parts = base.style.components(separatedBy: ",")
        while parts.count < 16 {
            parts.append("")
        }
        let val = "\(tpl.id)|\(tpl.pic)"
        switch tpl.categoryId {
        case 1: parts[0] = val; parts[7] = "" // Hat clears Suit preview
        case 2: parts[1] = val
        case 3: parts[2] = val
        case 4: parts[3] = val
        case 5: parts[4] = val; parts[7] = "" // Cloth clears Suit preview
        case 6: parts[5] = val
        case 7, 27: parts[6] = val; copy.weaponId = tpl.id
        case 13: parts[7] = val
        case 15: parts[8] = val
        case 17, 31: parts[10] = val; copy.deputyWeaponId = tpl.id
        default: break
        }
        copy.style = parts.joined(separator: ",")
        return copy
    }
}
