import Foundation
import CoreGraphics

struct ServerEndpointConfig: Codable, Equatable {
    var baseOrigin: String
    var inviteToken: String
    var hostKey: String

    var isHostAuthorized: Bool {
        !hostKey.isEmpty
    }

    static func parse(rawInput: String) -> ServerEndpointConfig? {
        var trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if !trimmed.contains("://") {
            if trimmed.contains(".trycloudflare.com") {
                trimmed = "https://" + trimmed
            } else {
                if !trimmed.contains(":") {
                    trimmed += ":19082"
                }
                trimmed = "http://" + trimmed
            }
        }
        guard let comps = URLComponents(string: trimmed),
              let scheme = comps.scheme?.lowercased(),
              let host = comps.host, !host.isEmpty else {
            return nil
        }
        let portPart: String
        if let p = comps.port {
            portPart = ":\(p)"
        } else {
            portPart = ""
        }
        let origin = "\(scheme)://\(host)\(portPart)"
        var inv = ""
        var hKey = ""
        for item in comps.queryItems ?? [] {
            if item.name == "invite", let v = item.value { inv = v }
            if item.name == "host_key", let v = item.value { hKey = v }
        }
        return ServerEndpointConfig(baseOrigin: origin, inviteToken: inv, hostKey: hKey)
    }

    func buildWebSocketURL() -> URL? {
        let wsOrigin: String
        if baseOrigin.hasPrefix("https://") {
            wsOrigin = "wss://" + baseOrigin.dropFirst("https://".count)
        } else if baseOrigin.hasPrefix("http://") {
            wsOrigin = "ws://" + baseOrigin.dropFirst("http://".count)
        } else {
            wsOrigin = baseOrigin
        }
        var comps = URLComponents(string: wsOrigin + "/ws-game")
        var q: [URLQueryItem] = []
        if !inviteToken.isEmpty { q.append(URLQueryItem(name: "invite", value: inviteToken)) }
        if !hostKey.isEmpty { q.append(URLQueryItem(name: "host_key", value: hostKey)) }
        if !q.isEmpty { comps?.queryItems = q }
        return comps?.url
    }

    func buildURL(path: String, query: [String: String] = [:]) -> URL? {
        let rel = path.hasPrefix("/") ? path : ("/" + path)
        guard var comps = URLComponents(string: baseOrigin + rel) else { return nil }
        var items = comps.queryItems ?? []
        for (k, v) in query {
            items.append(URLQueryItem(name: k, value: v))
        }
        if !inviteToken.isEmpty { items.append(URLQueryItem(name: "invite", value: inviteToken)) }
        if !hostKey.isEmpty { items.append(URLQueryItem(name: "host_key", value: hostKey)) }
        comps.queryItems = items
        return comps.url
    }
}

struct ItemTemplate {
    let id: Int
    let name: String
    let categoryId: Int
    let pic: String
    let needSex: Int
    let quality: Int
    let attack: Int
    let defence: Int
    let agility: Int
    let luck: Int
    let canStrengthen: Bool
    let canEquip: Bool
    let p1: Int
    let p2: Int
    let p3: Int
    let p4: Int
    let p5: Int // Weapon minAngle
    let p6: Int // Weapon maxAngle
    let p7: Int // Weapon base damage
    let p8: Int
    var canCompose: Bool = false
    var fusionType: Int = 0
    var level: Int = 1
    var fusionRate: Int = 0
    var fusionNeedRate: Int = 0
    var maxCount: Int = 999
}

struct MapMeta {
    let id: Int
    let name: String
    let foreW: Int
    let foreH: Int
    let deadW: Int
    let deadH: Int
    let hasFore: Bool
    let hasBack: Bool
    let hasDead: Bool
    let type: Int
    var posX: String = ""
    var posX1: String = ""
    var weight: Double = 70.0
    var dragIndex: Double = 1.0
    var backMusic: String = ""

    var team1SpawnPoints: [CGPoint] {
        Self.parseSpawnPoints(posX)
    }

    var team2SpawnPoints: [CGPoint] {
        Self.parseSpawnPoints(posX1)
    }

    private static func parseSpawnPoints(_ raw: String) -> [CGPoint] {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return trimmed.split(separator: "|").compactMap { tok -> CGPoint? in
            let parts = tok.split(separator: ",")
            guard parts.count >= 2,
                  let x = Double(parts[0].trimmingCharacters(in: .whitespaces)),
                  let y = Double(parts[1].trimmingCharacters(in: .whitespaces)) else { return nil }
            return CGPoint(x: x, y: y)
        }
    }
}

struct BallMeta {
    let id: Int
    let name: String
    let power: Double
    let radii: Int
    let craterId: Int
    let spinV: Int
    let amount: Int
    var flyingPartical: String = ""
    var bombPartical: String = ""
    var shootSound: String = ""
    var bombSound: String = ""
    var isSpin: Bool = false
    var shake: Bool = false
    var mass: Double = 10.0
    var wind: Double = 240.0
    var dragIndex: Double = 1.0
    var weight: Double = 70.0
    var hasTunnel: Bool = true
}

struct WeaponBallConfig {
    let common: Int
    let wound: Int
    let multi: Int
    let special: Int
}

struct PlayerProfile {
    var id: Int = 0
    var zoneId: Int = 4
    var userName: String = ""
    var nickName: String = ""
    var sex: Bool = true
    var grade: Int = 1
    var gp: Int = 0
    var gold: Int = 0
    var money: Int = 0
    var giftToken: Int = 0
    var medal: Int = 0
    var attack: Int = 0
    var defence: Int = 0
    var agility: Int = 0
    var luck: Int = 0
    var hp: Int = 2000
    var fightPower: Int = 0
    var style: String = ",,,,,,,,"
    var colors: String = ",,,,,,,,"
    var skin: String = ""
    var hide: Int = 1111111111
    var nimbus: Int = 0
    var weaponId: Int = 7008
    var deputyWeaponId: Int = 0
    var vipLevel: Int = 0
    var consortiaName: String = ""
    var winCount: Int = 0
    var totalCount: Int = 0
}

struct InventoryItem {
    var bagType: Int
    var place: Int
    var itemId: Int
    var templateId: Int
    var count: Int
    var strengthenLevel: Int
    var strengthenExp: Int
    var attackCompose: Int
    var defendCompose: Int
    var agilityCompose: Int
    var luckCompose: Int
    var isBinds: Bool
    var pic: String
}

struct RoomSummary {
    var id: Int
    var type: Int
    var timeType: Int
    var totalPlayer: Int
    var placeCount: Int
    var isLocked: Bool
    var mapId: Int
    var isPlaying: Bool
    var name: String
    var gameMode: Int
    var hardLevel: Int
}

struct RoomPlayerSlot {
    var place: Int
    var team: Int
    var isReady: Bool
    var isHost: Bool
    var player: PlayerProfile
}

struct MailEntry {
    let id: Int
    let sender: String
    let title: String
    let content: String
    let sendTime: String
    var isRead: Bool
    let gold: Int
    let money: Int
    let giftToken: Int
    let annexCount: Int
    let annexSummary: String
    var hasAttachments: Bool
}

struct ChatMessageItem {
    let sender: String
    let message: String
    let isSystem: Bool
    let isTeam: Bool
}

struct BattleLiving {
    var livingId: Int
    var playerId: Int
    var name: String
    var isSelf: Bool
    var isPlayer: Bool
    var team: Int
    var sex: Bool
    var style: String
    var weaponId: Int
    var deputyWeaponId: Int
    var nimbus: Int
    var pos: CGPoint
    var direction: Int = 1
    var gunAngle: Int = 25
    var blood: Int = 2500
    var maxBlood: Int = 2500
    var dander: Int = 0
    var energy: Double = 240
    var maxEnergy: Double = 240
    var isLiving: Bool = true
    var isFrozen: Bool = false
    var isHidden: Bool = false
    var isNoHole: Bool = false
    var shootCount: Int = 1
    var livingType: Int = 0
    var modelId: String = ""
    var actionStr: String = ""
}

struct BombActionStep {
    let timeMs: Int
    let type: Int
    let p1: Int
    let p2: Int
    let p3: Int
    let p4: Int
}

struct BombFlight {
    let id: Int
    let ballId: Int
    let startX: CGFloat
    let startY: CGFloat
    let vx: CGFloat
    let vy: CGFloat
    let isHole: Bool
    let actions: [BombActionStep]
}

struct AimGuideSolution {
    var active: Bool = false
    var power: Double = 0
    var angle: Int = 0
    var direction: Int = 1
    var targetName: String = ""
    var targetPos: CGPoint = .zero
    var wind: Double = 0
    var clearPath: Bool = true
}

struct BotCustomizerState {
    var difficulty: String = "normal"
    var equipMode: String = "tiered_random"
    var botCount: Int = 0
    var hpMult: Double = 1.0
    var atkMult: Double = 1.0
    var instantMatch: Bool = true
    var enableChat: Bool = true
}

struct AtlasSpriteMeta {
    let key: String
    let category: String
    let inBundle: Bool
    let relPath: String
    let cols: Int
    let rows: Int
    let frames: Int
    let fw: Int
    let fh: Int
    let fps: Double
}

struct LivingHitTarget {
    let targetId: Int
    let damage: Int
    let remainingBlood: Int
    let dander: Int
    let isCrit: Bool
}

struct LivingAttackEvent {
    let attackerId: Int
    let action: String
    let hits: [LivingHitTarget]
}

struct LivingMoveEvent {
    let livingId: Int
    let fromPos: CGPoint
    let toPos: CGPoint
    let speed: Int
    let action: String
    let isJumpOrFall: Bool
    let isHeavyFall: Bool
}

struct LivingSpeechEvent {
    let livingId: Int
    let message: String
    let sayType: Int
}

struct MissionStageBanner {
    let missionId: Int
    let name: String
    let title: String
    let successTip: String
    let failureTip: String
    let sessionId: Int
    let totalSession: Int
}

struct FlippedCardItem {
    let index: Int
    let actorLivingId: Int
    let actorName: String
    let isSelf: Bool
    let templateId: Int
    let count: Int
    let isAuto: Bool
}

struct BattleSettlementState {
    let didWin: Bool
    let gainGP: Int
    let gainOffer: Int
    let totalCards: Int
    let maxPicks: Int
    let isBossStageCard: Bool
    let hasNextMissionStage: Bool
}

extension Notification.Name {
    static let gunnyPlayerUpdated = Notification.Name("gunnyPlayerUpdated")
    static let gunnyInventoryUpdated = Notification.Name("gunnyInventoryUpdated")
    static let gunnyForgeResult = Notification.Name("gunnyForgeResult")
    static let gunnyFusionPreview = Notification.Name("gunnyFusionPreview")
    static let gunnyQuestsUpdated = Notification.Name("gunnyQuestsUpdated")
    static let gunnyShopPurchased = Notification.Name("gunnyShopPurchased")
    static let gunnyOfflineModeChanged = Notification.Name("gunnyOfflineModeChanged")
}

struct StrengthenEvolutionRule {
    let level: Int
    let currentEquip: Int
    let gainEquip: Int
    let originEquip: Int
}

struct FusionFormulaRule {
    let id: Int
    let items: [Int]
    let reward: Int
}

struct LevelExpEntry {
    let grade: Int
    let gp: Int
    let blood: Int
}

enum OfflineBotDifficulty: Int, Codable, CaseIterable {
    case rookie = 0
    case normal = 1
    case master = 2
    case legend = 3

    var title: String {
        switch self {
        case .rookie: return "Tân Thủ"
        case .normal: return "Thường"
        case .master: return "Cao Thủ"
        case .legend: return "Huyền Thoại"
        }
    }

    var aimSpreadDegrees: Double {
        switch self {
        case .rookie: return 7.5
        case .normal: return 3.8
        case .master: return 1.5
        case .legend: return 0.35
        }
    }

    var powerSpreadPercent: Double {
        switch self {
        case .rookie: return 0.08
        case .normal: return 0.04
        case .master: return 0.015
        case .legend: return 0.004
        }
    }
}

struct SWFSpriteSheetMeta {
    let key: String
    let w: Int
    let h: Int
    let cols: Int
    let frames: Int
    let fw: Int
    let fh: Int
}

enum ShopCurrencyKind: Equatable {
    case money      // -1: Xu
    case offer      // -2: Công trạng
    case gold       // -3: Vàng
    case giftToken  // -4: Lễ kim
    case medal      // -6, -300, 11408: Huân chương
    case other(Int)

    static func from(code: Int) -> ShopCurrencyKind {
        switch code {
        case -1: return .money
        case -2: return .offer
        case -3: return .gold
        case -4: return .giftToken
        case -6, -300, 11408: return .medal
        default: return .other(code)
        }
    }

    var displayName: String {
        switch self {
        case .money: return "Xu"
        case .offer: return "Công trạng"
        case .gold: return "Vàng"
        case .giftToken: return "Lễ kim"
        case .medal: return "Huân chương"
        case .other(let c): return "Vé #\(c)"
        }
    }

    var iconEmoji: String {
        switch self {
        case .money: return "💎"
        case .offer: return "🎖"
        case .gold: return "🪙"
        case .giftToken: return "🎁"
        case .medal: return "🏅"
        case .other: return "🎟"
        }
    }
}

struct ShopPriceTier: Equatable {
    let tierType: Int // 1 = A, 2 = B, 3 = C
    let unit: Int     // buyType == 0 => ngày (0 = Vĩnh viễn); buyType == 1 => số lượng
    let currencyCode: Int
    let priceValue: Int
    let buyType: Int

    var currency: ShopCurrencyKind { ShopCurrencyKind.from(code: currencyCode) }

    var unitDescription: String {
        if buyType == 0 {
            return unit == 0 ? "Vĩnh viễn" : "\(unit) ngày"
        } else {
            return "x\(max(1, unit))"
        }
    }
}

struct ShopItemListing {
    let id: Int // Shop.ID (dùng cho BUY_GOODS Code = 44)
    let shopId: Int
    let templateId: Int
    let buyType: Int
    let isBind: Int
    let isVouch: Int
    let label: Int
    let beat: Int
    let isCheap: Bool
    let limitCount: Int
    let tiers: [ShopPriceTier]
}

struct PveDungeonMeta {
    let id: Int
    let name: String
    let type: Int
    let levelLimits: Int
    let pic: String
    let description: String
    let ordering: Int
    let adviceTips: String
    let bossFightNeedMoney: String
    let hasSimple: Bool
    let hasNormal: Bool
    let hasHard: Bool
    let hasTerror: Bool
    let simpleDrops: [Int]
    let normalDrops: [Int]
    let hardDrops: [Int]
    let terrorDrops: [Int]

    func hasDifficulty(_ hardLevel: Int) -> Bool {
        switch hardLevel {
        case 0: return hasSimple
        case 1: return hasNormal
        case 2: return hasHard
        case 3: return hasTerror
        default: return false
        }
    }

    var firstAvailableDifficulty: Int {
        for lv in 0...3 where hasDifficulty(lv) { return lv }
        return 0
    }

    func drops(for hardLevel: Int) -> [Int] {
        switch hardLevel {
        case 0: return simpleDrops
        case 1: return normalDrops
        case 2: return hardDrops
        case 3: return terrorDrops
        default: return simpleDrops
        }
    }
}

struct QuestConditionItem {
    let id: Int
    let type: Int
    let title: String
    var current: Int
    let target: Int
    var isComplete: Bool
    let isOptional: Bool
}

struct QuestRewardItem {
    let templateId: Int
    let count: Int
    let validDate: Int
    let isSelect: Bool
    let strengthenLevel: Int
    let attackCompose: Int
    let defendCompose: Int
    let agilityCompose: Int
    let luckCompose: Int
    let isBind: Bool
}

struct QuestEntry {
    let id: Int
    let questType: Int // 0 = Chính tuyến, 1 = Phụ tuyến, 2 = Hàng ngày, 3+ = Sự kiện
    let title: String
    let detail: String
    let objective: String
    let needMinLevel: Int
    let needMaxLevel: Int
    let canRepeat: Bool
    var repeatFinish: Int
    var randDouble: Int
    var isAccepted: Bool
    var isComplete: Bool
    var canClaim: Bool
    let gp: Int
    let gold: Int
    let money: Int
    let giftToken: Int
    let medal: Int
    let offer: Int
    let itemRewards: [QuestRewardItem]
    var conditions: [QuestConditionItem]
}

struct LiveQuestProgressSnapshot {
    let questId: Int
    let isComplete: Bool
    let conditionRemaining: [Int] // Condition1..Condition4
    let repeatFinish: Int
    let randDouble: Int
    let isExist: Bool
}

enum ForgeOperationKind: String {
    case strengthen
    case compose
    case fusion
}

struct ForgeResultEvent {
    let kind: ForgeOperationKind
    let isSuccess: Bool
    let message: String
}

struct FusionPreviewItem {
    let templateId: Int
    let validDate: Int
    let ratePercent: Int
    let isBind: Bool
}
