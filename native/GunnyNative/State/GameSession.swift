import Foundation
import CoreGraphics

enum AppScreenRoute: Equatable {
    case createCharacter
    case launcher
    case hall
    case room
    case battle
}

final class GameSession: GunnySocketDelegate {
    static let shared = GameSession()

    let api = NativeAPIClient()
    let socket = GunnySocketClient()
    let offlineServer = LocalOfflineServer()

    private(set) var isOfflineMode: Bool = true
    var endpoint: ServerEndpointConfig?
    private var pendingAuth: AuthLoginResult?

    private(set) var route: AppScreenRoute = .launcher {
        didSet { if oldValue != route { onRouteChanged?(route) } }
    }

    private(set) var selfPlayer = PlayerProfile()
    private(set) var isProcessorReady = false
    private(set) var pvePermission: String = ""
    private(set) var questEntries: [QuestEntry] = []
    private(set) var liveQuestProgress: [Int: LiveQuestProgressSnapshot] = [:]
    private(set) var latestFusionPreview: [FusionPreviewItem] = []

    var claimableQuestCount: Int {
        mergedQuestEntries().filter { $0.canClaim && !$0.isComplete }.count
    }

    // BagType 0 = EquipBag (0..30 = equipped slots, 31.. = inventory), BagType 1 = PropBag, BagType 12 = StoreBag
    private(set) var equipBag: [Int: InventoryItem] = [:]
    private(set) var propBag: [Int: InventoryItem] = [:]
    private(set) var storeBag: [Int: InventoryItem] = [:]

    private(set) var hallRooms: [RoomSummary] = []
    private(set) var chatMessages: [ChatMessageItem] = []

    // Current Room
    private(set) var currentRoom: RoomSummary?
    private(set) var roomPlayers: [Int: RoomPlayerSlot] = [:]
    private(set) var roomPlacesOpen: [Bool] = Array(repeating: true, count: 8)
    private(set) var isMatchSearching = false

    // Current Battle
    private(set) var battleMapId: Int = 1001
    private(set) var battleTurnTimeSec: Int = 15
    private(set) var battleWind: Double = 0
    private(set) var currentTurnLivingId: Int = -1
    private(set) var livings: [Int: BattleLiving] = [:]
    private(set) var lastBattleWon: Bool?
    var lastShotPower: Double = 0
    private(set) var currentMissionBanner: MissionStageBanner?
    private(set) var activeSettlement: BattleSettlementState?

    // UI Callbacks
    var onRouteChanged: ((AppScreenRoute) -> Void)?
    var onPlayerUpdated: (() -> Void)?
    var onInventoryUpdated: (() -> Void)?
    var onRoomListUpdated: (() -> Void)?
    var onRoomUpdated: (() -> Void)?
    var onChatUpdated: (() -> Void)?
    var onToastMessage: ((String) -> Void)?

    // Battle Scene Callbacks
    var onBattleStarted: (() -> Void)?
    var onBattleTurnChanged: ((Int, Double) -> Void)?
    var onBattleLivingUpdated: ((Int) -> Void)?
    var onBattleBombsFired: ((Int, [BombFlight]) -> Void)?
    var onBattleGameOver: ((Bool, Int, Int) -> Void)?
    var onBattleLivingMoved: ((LivingMoveEvent) -> Void)?
    var onBattleLivingAttack: ((LivingAttackEvent) -> Void)?
    var onBattleLivingSay: ((LivingSpeechEvent) -> Void)?
    var onBattlePowTriggered: ((Int) -> Void)?
    var onBattleMissionBanner: ((MissionStageBanner) -> Void)?
    var onBattleSettlement: ((BattleSettlementState) -> Void)?
    var onBattleCardFlipped: ((FlippedCardItem) -> Void)?
    var onBattleShowRemainingCards: (([FlippedCardItem]) -> Void)?

    private init() {
        socket.delegate = self
        offlineServer.session = self
    }

    // MARK: - Offline Mode Lifecycle & Routing

    func bootOfflineMode() {
        isOfflineMode = true
        isProcessorReady = false
        currentRoom = nil
        roomPlayers.removeAll()
        livings.removeAll()
        activeSettlement = nil
        storeBag.removeAll()
        isMatchSearching = false

        if OfflineSaveStore.shared.hasCharacter {
            syncOfflineProfileToSession()
            refreshOfflineQuests()
            pvePermission = OfflineSaveStore.shared.save?.pvePermission ?? "11111111111111111111"
            route = .hall
        } else {
            selfPlayer = PlayerProfile()
            equipBag.removeAll()
            propBag.removeAll()
            questEntries.removeAll()
            liveQuestProgress.removeAll()
            route = .createCharacter
        }
        NotificationCenter.default.post(name: .gunnyOfflineModeChanged, object: isOfflineMode)
    }

    func createOfflineCharacter(nickName: String, isMale: Bool) {
        isOfflineMode = true
        OfflineSaveStore.shared.createStarterCharacter(nickName: nickName, isMale: isMale)
        syncOfflineProfileToSession()
        refreshOfflineQuests()
        pvePermission = OfflineSaveStore.shared.save?.pvePermission ?? "11111111111111111111"
        route = .hall
        NotificationCenter.default.post(name: .gunnyOfflineModeChanged, object: isOfflineMode)
        onToastMessage?("🎉 Chào mừng \(selfPlayer.nickName) gia nhập Gunny 3.0 Offline!")
    }

    func resetOfflineCharacter() {
        offlineServer.leaveRoom()
        OfflineSaveStore.shared.resetCharacter()
        selfPlayer = PlayerProfile()
        equipBag.removeAll()
        propBag.removeAll()
        storeBag.removeAll()
        questEntries.removeAll()
        liveQuestProgress.removeAll()
        isOfflineMode = true
        route = .createCharacter
        NotificationCenter.default.post(name: .gunnyOfflineModeChanged, object: isOfflineMode)
    }

    func switchToLANMode() {
        offlineServer.leaveRoom()
        isOfflineMode = false
        currentRoom = nil
        roomPlayers.removeAll()
        livings.removeAll()
        storeBag.removeAll()
        activeSettlement = nil
        isMatchSearching = false
        route = .launcher
        NotificationCenter.default.post(name: .gunnyOfflineModeChanged, object: isOfflineMode)
    }

    func returnToOfflineMode() {
        socket.disconnect()
        bootOfflineMode()
    }

    func offlineAddBot(atPlace: Int, team: Int, difficulty: OfflineBotDifficulty) {
        guard isOfflineMode else { return }
        offlineServer.addBot(atPlace: atPlace, team: team, difficulty: difficulty)
    }

    func offlineRemoveOrToggleSlot(atPlace: Int, open: Bool) {
        guard isOfflineMode else { return }
        offlineServer.removeBotOrTogglePlace(atPlace: atPlace, open: open)
    }

    func offlineApplyGM(action: String, value: Int) {
        guard isOfflineMode, OfflineSaveStore.shared.hasCharacter else { return }
        switch action.lowercased() {
        case "money":
            OfflineSaveStore.shared.gmAddCurrency(money: value)
            onToastMessage?("💎 Đã cộng +\(GunnyTheme.formatNumber(value)) Xu!")
        case "gold":
            OfflineSaveStore.shared.gmAddCurrency(gold: value)
            onToastMessage?("🪙 Đã cộng +\(GunnyTheme.formatNumber(value)) Vàng!")
        case "gifttoken":
            OfflineSaveStore.shared.gmAddCurrency(giftToken: value)
            onToastMessage?("🎁 Đã cộng +\(GunnyTheme.formatNumber(value)) Lễ kim!")
        case "medal":
            OfflineSaveStore.shared.gmAddCurrency(medal: value)
            onToastMessage?("🏅 Đã cộng +\(GunnyTheme.formatNumber(value)) Huân chương!")
        case "level":
            OfflineSaveStore.shared.gmAddLevels(value)
            onToastMessage?("⬆️ Đã tăng +\(value) Cấp Độ!")
        case "forgepack":
            OfflineSaveStore.shared.gmGrantStarterForgePack()
            onToastMessage?("🪨 Đã gửi Bộ Đá Cường Hoá + Bùa vào Kho!")
        case "item":
            OfflineSaveStore.shared.gmGrantTemplateItem(templateId: value, count: 1)
            let name = AssetManager.shared.items[value]?.name ?? "#\(value)"
            onToastMessage?("🎒 Đã nhận \(name) vào Túi Đồ!")
        default:
            break
        }
        syncOfflineProfileToSession()
    }

    func syncOfflineProfileToSession(storeBag newStoreBag: [Int: InventoryItem]? = nil) {
        selfPlayer = OfflineSaveStore.shared.recomputeStats()
        equipBag = OfflineSaveStore.shared.save?.equipBag ?? [:]
        propBag = OfflineSaveStore.shared.save?.propBag ?? [:]
        if let sb = newStoreBag {
            storeBag = sb
        }
        notifyPlayerUpdated()
        notifyInventoryUpdated()
    }

    func refreshOfflineQuests() {
        questEntries = offlineServer.buildOfflineQuestEntries()
        liveQuestProgress.removeAll()
        NotificationCenter.default.post(name: .gunnyQuestsUpdated, object: nil)
    }

    func applyOfflineRoomState(room: RoomSummary, players: [Int: RoomPlayerSlot], placesOpen: [Bool], navigateToRoom: Bool) {
        currentRoom = room
        roomPlayers = players
        roomPlacesOpen = placesOpen
        isMatchSearching = false
        if navigateToRoom {
            route = .room
        }
        onRoomUpdated?()
    }

    func applyOfflineLeaveRoom() {
        currentRoom = nil
        roomPlayers.removeAll()
        livings.removeAll()
        isMatchSearching = false
        activeSettlement = nil
        route = .hall
        requestHallRoomList()
    }

    func applyOfflineReturnToRoom() {
        livings.removeAll()
        activeSettlement = nil
        isMatchSearching = false
        route = (currentRoom != nil) ? .room : .hall
        onRoomUpdated?()
    }

    func applyOfflineBattleStart(mapId: Int, turnTimeSec: Int, livings newLivings: [Int: BattleLiving], wind: Double) {
        isMatchSearching = false
        lastShotPower = 0
        currentMissionBanner = nil
        activeSettlement = nil
        battleMapId = mapId
        battleTurnTimeSec = max(5, turnTimeSec)
        battleWind = wind
        currentTurnLivingId = -1
        livings = newLivings
        route = .battle
        onBattleStarted?()
    }

    func applyOfflineTurn(turnLivingId: Int, wind: Double, livings newLivings: [Int: BattleLiving]) {
        currentTurnLivingId = turnLivingId
        battleWind = wind
        livings = newLivings
        onBattleTurnChanged?(turnLivingId, wind)
    }

    func applyOfflineLivingUpdate(_ living: BattleLiving) {
        livings[living.livingId] = living
        onBattleLivingUpdated?(living.livingId)
    }

    func applyOfflineLivings(_ newLivings: [Int: BattleLiving]) {
        livings = newLivings
    }

    func applyOfflineBattleOver(didWin: Bool, gainGP: Int, gainOffer: Int, settlement: BattleSettlementState) {
        lastBattleWon = didWin
        activeSettlement = settlement
        onBattleSettlement?(settlement)
        onBattleGameOver?(didWin, gainGP, gainOffer)
    }

    func applyOfflineFusionPreview(_ previews: [FusionPreviewItem]) {
        latestFusionPreview = previews
        NotificationCenter.default.post(name: .gunnyFusionPreview, object: nil)
    }

    func loginWithCredentials(endpoint: ServerEndpointConfig, username: String, password: String, completion: @escaping (Result<Void, Error>) -> Void) {
        isOfflineMode = false
        NotificationCenter.default.post(name: .gunnyOfflineModeChanged, object: false)
        self.endpoint = endpoint
        AssetManager.shared.endpoint = endpoint

        api.fetchBootstrap(endpoint: endpoint) { json in
            if let json = json {
                AssetManager.shared.applyBootstrapJSON(json)
            }
        }

        api.authenticate(endpoint: endpoint, username: username, password: password) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let err):
                completion(.failure(err))
            case .success(let auth):
                self.pendingAuth = auth
                self.selfPlayer = auth.player
                self.equipBag.removeAll()
                self.propBag.removeAll()
                self.storeBag.removeAll()
                self.isProcessorReady = false
                self.pvePermission = ""
                self.questEntries = []
                self.liveQuestProgress.removeAll()
                self.latestFusionPreview.removeAll()
                self.socket.connect(endpoint: endpoint)
                completion(.success(()))
            }
        }
    }

    func logout() {
        socket.disconnect()
        currentRoom = nil
        livings.removeAll()
        pvePermission = ""
        questEntries = []
        liveQuestProgress.removeAll()
        latestFusionPreview.removeAll()
        route = .launcher
    }

    func returnFromBattleToRoom() {
        if isOfflineMode {
            offlineServer.returnToRoomAfterBattle()
            return
        }
        livings.removeAll()
        isMatchSearching = false
        route = (currentRoom != nil) ? .room : .hall
    }

    // MARK: - Outgoing Commands

    func requestHallRoomList() {
        if isOfflineMode {
            hallRooms = [offlineServer.currentRoom]
            onRoomListUpdated?()
            return
        }
        var p1 = GSPacketOut(code: 16, clientId: Int32(selfPlayer.id))
        p1.writeInt(1)
        socket.send(p1)
    }

    func sendHallOrRoomChat(_ text: String, teamOnly: Bool = false) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if isOfflineMode {
            appendChat(ChatMessageItem(sender: selfPlayer.nickName, message: trimmed, isSystem: false, isTeam: teamOnly))
            return
        }
        var pkt = GSPacketOut(code: 19, clientId: Int32(selfPlayer.id))
        pkt.writeByte(teamOnly ? 4 : 5)
        pkt.writeBoolean(teamOnly)
        pkt.writeUTF(selfPlayer.nickName)
        pkt.writeUTF(trimmed)
        socket.send(pkt)
        appendChat(ChatMessageItem(sender: selfPlayer.nickName, message: trimmed, isSystem: false, isTeam: teamOnly))
    }

    func createRoom(name: String = "Gunny Native iOS", roomType: Int = 0, timeType: Int = 2, password: String = "") {
        if isOfflineMode {
            offlineServer.setupDefaultRoom(for: selfPlayer, name: name, roomType: roomType, timeType: timeType)
            return
        }
        let effectiveType = selfPlayer.grade < 5 ? 4 : roomType
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(0) // GAME_ROOM_CREATE
        pkt.writeByte(effectiveType)
        pkt.writeByte(timeType)
        pkt.writeUTF(name)
        pkt.writeUTF(password)
        socket.send(pkt)
    }

    func createDungeonRoom(name: String = "Ải Viễn Chinh Native") {
        if isOfflineMode {
            onToastMessage?("🌋 Ải Viễn Chinh Boss sẽ mở ở Chặng 3 — Hãy vào ⚔️ Phòng Game để đấu Bot Offline!")
            return
        }
        createRoom(name: name, roomType: 4, timeType: 3)
    }

    func isPveDifficultyUnlocked(copyId: Int, hardLevel: Int) -> Bool {
        guard copyId > 0 else { return true }
        if pvePermission.isEmpty {
            // Khi chưa nhận pvePermission, mặc định cho phép Dễ (0) và Thường (1)
            return hardLevel <= 1
        }
        let chars = Array(pvePermission)
        guard copyId <= chars.count else { return true }
        let thresholds: [Character] = ["1", "3", "7", "F"]
        let idx = max(0, min(3, hardLevel))
        return chars[copyId - 1] >= thresholds[idx]
    }

    func joinRoom(roomId: Int, password: String = "") {
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(1) // GAME_ROOM_LOGIN
        pkt.writeBoolean(false)
        pkt.writeInt(0)
        pkt.writeInt(-1)
        pkt.writeInt(Int32(roomId))
        pkt.writeUTF(password)
        socket.send(pkt)
    }

    func quickJoinRoom() {
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(1)
        pkt.writeBoolean(false)
        pkt.writeInt(0)
        pkt.writeInt(0)
        socket.send(pkt)
    }

    func updateRoomSetup(
        mapId: Int,
        roomType: Int,
        timeType: Int,
        hardLevel: Int = 0,
        levelLimits: Int = 0,
        isOpenBoss: Bool = false,
        password: String = "",
        roomName: String? = nil
    ) {
        if isOfflineMode {
            offlineServer.updateRoomSetup(
                mapId: mapId,
                roomType: roomType,
                timeType: timeType,
                hardLevel: hardLevel,
                roomName: roomName
            )
            return
        }
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(2) // GAME_ROOM_SETUP_CHANGE
        pkt.writeInt(Int32(mapId))
        pkt.writeByte(roomType)
        pkt.writeBoolean(isOpenBoss)
        pkt.writeUTF(password)
        pkt.writeUTF(roomName ?? currentRoom?.name ?? "Gunny Native")
        pkt.writeByte(timeType)
        pkt.writeByte(hardLevel)
        pkt.writeInt(Int32(levelLimits))
        pkt.writeBoolean(false) // isCrosszone
        socket.send(pkt)
    }

    func setPickupStyle(_ style: Int) {
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(12) // GAME_PICKUP_STYLE (0 = Free/Bot Match, 1 = Guild)
        pkt.writeInt(Int32(style))
        socket.send(pkt)
    }

    func toggleRoomPlace(place: Int, open: Bool) {
        if isOfflineMode {
            offlineServer.removeBotOrTogglePlace(atPlace: place, open: open)
            return
        }
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(10) // GAME_ROOM_UPDATE_PLACE
        pkt.writeByte(place)
        pkt.writeInt(open ? -1 : 0)
        pkt.writeBoolean(open)
        pkt.writeInt(open ? -1 : 0)
        socket.send(pkt)
    }

    func leaveRoom() {
        if isOfflineMode {
            offlineServer.leaveRoom()
            return
        }
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(5) // GAME_ROOM_REMOVEPLAYER
        socket.send(pkt)
        currentRoom = nil
        roomPlayers.removeAll()
        isMatchSearching = false
        route = .hall
        requestHallRoomList()
    }

    func startOrReadyRoom() {
        if isOfflineMode {
            offlineServer.startBattle()
            return
        }
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(7) // GAME_START
        socket.send(pkt)
    }

    func cancelMatchPickup() {
        if isOfflineMode {
            isMatchSearching = false
            onRoomUpdated?()
            return
        }
        var pkt = GSPacketOut(code: 94, clientId: Int32(selfPlayer.id))
        pkt.writeInt(11) // GAME_PICKUP_CANCEL
        socket.send(pkt)
        isMatchSearching = false
        onRoomUpdated?()
    }

    func moveGoods(fromBag: Int, fromPlace: Int, toBag: Int, toPlace: Int, count: Int = 1) {
        if isOfflineMode {
            offlineServer.handleMoveGoods(fromBag: fromBag, fromPlace: fromPlace, toBag: toBag, toPlace: toPlace, count: count)
            return
        }
        var pkt = GSPacketOut(code: 49, clientId: Int32(selfPlayer.id))
        pkt.writeByte(fromBag)
        pkt.writeInt(Int32(fromPlace))
        pkt.writeByte(toBag)
        pkt.writeInt(Int32(toPlace))
        pkt.writeInt(Int32(count))
        pkt.writeBoolean(false)
        socket.send(pkt)
    }

    func clearStoreBag() {
        if isOfflineMode {
            offlineServer.handleClearStoreBag()
            return
        }
        storeBag.removeAll()
        let pkt = GSPacketOut(code: 122, clientId: Int32(selfPlayer.id))
        socket.send(pkt)
    }

    func buyShopGoods(goodsId: Int, tierType: Int, dress: Bool = false, place: Int = 0, count: Int = 1) {
        if isOfflineMode {
            offlineServer.handleBuyShopGoods(goodsId: goodsId, tierType: tierType, dress: dress, place: place, count: count)
            return
        }
        let safeCount = max(1, min(99, count))
        var pkt = GSPacketOut(code: 44, clientId: Int32(selfPlayer.id))
        pkt.writeInt(Int32(safeCount))
        for i in 0..<safeCount {
            pkt.writeInt(Int32(goodsId))
            pkt.writeInt(Int32(tierType))
            pkt.writeUTF("")
            pkt.writeBoolean(dress && i == 0)
            pkt.writeUTF("")
            pkt.writeInt(Int32(i == 0 ? place : 0))
        }
        socket.send(pkt)
    }

    func strengthenEquipment(useConsortiaBonus: Bool = false) {
        if isOfflineMode {
            offlineServer.handleStrengthenEquipment()
            return
        }
        var pkt = GSPacketOut(code: 59, clientId: Int32(selfPlayer.id))
        pkt.writeBoolean(useConsortiaBonus)
        socket.send(pkt)
    }

    func composeEquipment(useConsortiaBonus: Bool = false) {
        if isOfflineMode {
            offlineServer.handleComposeEquipment()
            return
        }
        var pkt = GSPacketOut(code: 58, clientId: Int32(selfPlayer.id))
        pkt.writeBoolean(useConsortiaBonus)
        socket.send(pkt)
    }

    func requestFusionPreview() {
        if isOfflineMode {
            offlineServer.handleFusionPreview()
            return
        }
        latestFusionPreview.removeAll()
        var pkt = GSPacketOut(code: 78, clientId: Int32(selfPlayer.id))
        pkt.writeByte(0)
        socket.send(pkt)
    }

    func executeFusion() {
        if isOfflineMode {
            offlineServer.handleExecuteFusion()
            return
        }
        var pkt = GSPacketOut(code: 78, clientId: Int32(selfPlayer.id))
        pkt.writeByte(1)
        socket.send(pkt)
    }

    func acceptQuests(_ questIds: [Int]) {
        guard !isOfflineMode, !questIds.isEmpty else { return }
        var pkt = GSPacketOut(code: 176, clientId: Int32(selfPlayer.id))
        pkt.writeInt(Int32(questIds.count))
        for id in questIds {
            pkt.writeInt(Int32(id))
        }
        socket.send(pkt)
    }

    func claimQuest(questId: Int, selectedRewardItemId: Int = 0) {
        if isOfflineMode {
            offlineServer.handleClaimQuest(questId: questId, selectedRewardItemId: selectedRewardItemId)
            return
        }
        var pkt = GSPacketOut(code: 179, clientId: Int32(selfPlayer.id))
        pkt.writeInt(Int32(questId))
        pkt.writeInt(Int32(selectedRewardItemId))
        socket.send(pkt)
    }

    func refreshQuests(autoAcceptUnlocked: Bool = true, completion: (() -> Void)? = nil) {
        if isOfflineMode {
            refreshOfflineQuests()
            completion?()
            return
        }
        guard let ep = endpoint, selfPlayer.id > 0 else {
            completion?()
            return
        }
        api.fetchQuests(endpoint: ep, userId: selfPlayer.id) { [weak self] resp in
            guard let self = self else {
                completion?()
                return
            }
            guard let resp = resp else {
                completion?()
                return
            }
            self.pvePermission = resp.pvePermission
            var entries = resp.quests
            if autoAcceptUnlocked {
                let unacceptedIds = Array(entries.filter { !$0.isAccepted }.map { $0.id }.prefix(30))
                if !unacceptedIds.isEmpty {
                    self.acceptQuests(unacceptedIds)
                    let acceptedSet = Set(unacceptedIds)
                    for idx in entries.indices where acceptedSet.contains(entries[idx].id) {
                        entries[idx].isAccepted = true
                    }
                }
            }
            self.questEntries = entries
            NotificationCenter.default.post(name: .gunnyQuestsUpdated, object: nil)
            completion?()
        }
    }

    func mergedQuestEntries() -> [QuestEntry] {
        let merged: [QuestEntry] = questEntries.map { entry in
            var q = entry
            if let snap = liveQuestProgress[q.id] {
                let updatedConds: [QuestConditionItem] = q.conditions.enumerated().map { idx, cond in
                    var c = cond
                    let slot = (c.id >= 1 && c.id <= 4) ? (c.id - 1) : idx
                    let remaining = (slot >= 0 && slot < 4 && slot < snap.conditionRemaining.count)
                        ? snap.conditionRemaining[slot]
                        : 0
                    c.current = c.target > 0 ? max(0, c.target - remaining) : (remaining <= 0 ? 1 : 0)
                    c.isComplete = (remaining <= 0)
                    return c
                }
                let allMandatoryDone = updatedConds.allSatisfy { $0.isComplete || $0.isOptional }
                q.conditions = updatedConds
                q.isComplete = snap.isComplete
                q.repeatFinish = snap.repeatFinish
                q.randDouble = max(1, snap.randDouble)
                q.canClaim = !q.isComplete && allMandatoryDone && (!updatedConds.isEmpty || q.isAccepted)
            }
            return q
        }
        return merged.sorted { a, b in
            let pa = a.canClaim && !a.isComplete ? 0 : (!a.isComplete ? 1 : 2)
            let pb = b.canClaim && !b.isComplete ? 0 : (!b.isComplete ? 1 : 2)
            return pa < pb
        }
    }

    func claimMailAttachments(mailId: Int) {
        var pkt = GSPacketOut(code: 113, clientId: Int32(selfPlayer.id))
        pkt.writeInt(Int32(mailId))
        pkt.writeByte(0) // 0 = take all attachments + gold/money
        socket.send(pkt)
    }

    // MARK: - Battle Commands (GAME_CMD = 91)

    func sendBattleLoadProgress(_ progress: Int) {
        var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        pkt.writeByte(16) // LOAD
        pkt.writeInt(Int32(progress))
        socket.send(pkt)
    }

    func sendBattleDirection(_ dir: Int) {
        let cleanDir = dir < 0 ? -1 : 1
        if isOfflineMode {
            offlineServer.handleDirection(cleanDir)
            return
        }
        if var me = selfLiving {
            me.direction = cleanDir
            livings[me.livingId] = me
        }
        var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        pkt.writeByte(7) // DIRECTION
        pkt.writeInt(Int32(cleanDir))
        socket.send(pkt)
    }

    func sendBattleMove(x: Int, y: Int, dir: Int, isMoving: Bool) {
        let cleanDir = dir < 0 ? -1 : 1
        if isOfflineMode {
            offlineServer.handleMove(x: x, y: y, dir: cleanDir, isMoving: isMoving)
            return
        }
        if var me = selfLiving {
            me.pos = CGPoint(x: x, y: y)
            me.direction = cleanDir
            livings[me.livingId] = me
        }
        if isMoving {
            var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
            pkt.writeByte(9) // MOVESTART
            pkt.writeBoolean(true)
            pkt.writeByte(0) // walk
            pkt.writeInt(Int32(x))
            pkt.writeInt(Int32(y))
            pkt.writeByte(cleanDir)
            pkt.writeBoolean(true)
            pkt.writeShort(0)
            socket.send(pkt)
        } else {
            var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
            pkt.writeByte(10) // MOVESTOP
            pkt.writeInt(Int32(x))
            pkt.writeInt(Int32(y))
            pkt.writeBoolean(true)
            socket.send(pkt)
        }
    }

    func sendBattleFire(x: Int, y: Int, force: Int, angle: Int) {
        if isOfflineMode {
            offlineServer.handleFire(x: x, y: y, force: force, angle: angle)
            return
        }
        // Send FIRE_TAG first just like Flash LocalPlayer
        var tagPkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        tagPkt.writeByte(96) // FIRE_TAG
        tagPkt.writeBoolean(true)
        tagPkt.writeByte(1)
        socket.send(tagPkt)

        var firePkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        firePkt.writeByte(2) // FIRE
        firePkt.writeInt(Int32(x))
        firePkt.writeInt(Int32(y))
        firePkt.writeInt(Int32(force))
        firePkt.writeInt(Int32(angle))
        socket.send(firePkt)
    }

    func sendBattleSkipTurn() {
        if isOfflineMode {
            offlineServer.handleSkipTurn()
            return
        }
        var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        pkt.writeByte(12) // SKIPNEXT
        pkt.writeByte(1)
        socket.send(pkt)
    }

    func sendBattlePowStunt() {
        if isOfflineMode {
            offlineServer.handlePow()
            return
        }
        var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        pkt.writeByte(15) // STUNT
        pkt.writeByte(0)
        socket.send(pkt)
    }

    func sendBattleAirplane() {
        if isOfflineMode {
            offlineServer.handleAirplane()
            return
        }
        var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        pkt.writeByte(40) // AIRPLANE
        socket.send(pkt)
    }

    func sendBattleDeputyWeapon() {
        if isOfflineMode {
            offlineServer.handleDeputyWeapon()
            return
        }
        var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        pkt.writeByte(84) // USE_DEPUTY_WEAPON
        socket.send(pkt)
    }

    func sendBattleCombatProp(templateId: Int) {
        if isOfflineMode {
            offlineServer.handleCombatProp(templateId: templateId)
            return
        }
        // Buy/use system combat prop directly (bagType = -2, place = -2, templateId)
        var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        pkt.writeByte(32) // PROP
        pkt.writeByte(-2)
        pkt.writeInt(-2)
        pkt.writeInt(Int32(templateId))
        socket.send(pkt)
    }

    func sendTakeCard(index: Int = 0, isBossStageCard: Bool = false) {
        if isOfflineMode {
            offlineServer.handleTakeCard(index: index)
            return
        }
        var pkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        pkt.writeByte(isBossStageCard ? 130 : 98) // BOSS_TAKE_CARD or TAKE_CARD
        pkt.writeByte(index)
        socket.send(pkt)
    }

    func sendTakeTempItems(slot: Int = -1) {
        if isOfflineMode {
            return
        }
        var pkt = GSPacketOut(code: 108, clientId: Int32(selfPlayer.id))
        pkt.writeInt(Int32(slot))
        socket.send(pkt)
    }

    func sendMissionPrepareAndStart() {
        var prepPkt = GSPacketOut(code: 91, clientId: Int32(selfPlayer.id))
        prepPkt.writeByte(116) // GAME_MISSION_PREPARE
        prepPkt.writeBoolean(true)
        socket.send(prepPkt)

        var startPkt = GSPacketOut(code: 82, clientId: Int32(selfPlayer.id))
        startPkt.writeBoolean(true)
        socket.send(startPkt)
    }

    func advanceOrExitAfterSettlement() {
        if activeSettlement?.hasNextMissionStage == true {
            activeSettlement = nil
            sendMissionPrepareAndStart()
        } else {
            activeSettlement = nil
            returnFromBattleToRoom()
        }
    }

    func updateBattleLiving(_ living: BattleLiving) {
        livings[living.livingId] = living
    }

    var selfLiving: BattleLiving? {
        livings.values.first(where: { $0.isSelf || $0.playerId == selfPlayer.id })
    }

    var equippedWeaponTemplate: ItemTemplate? {
        if let eq = equipBag[6], let tpl = AssetManager.shared.items[eq.templateId] {
            return tpl
        }
        return AssetManager.shared.items[selfPlayer.weaponId]
    }

    // MARK: - GunnySocketDelegate

    func socketDidConnect(_ client: GunnySocketClient) {
        guard let auth = pendingAuth else { return }
        client.sendLoginPacket(
            username: auth.username,
            tempPassword: auth.tempPassword,
            versionBuild: auth.versionBuild,
            modulus: auth.rsaModulus,
            exponent: auth.rsaExponent
        )
    }

    func socket(_ client: GunnySocketClient, didDisconnectWith error: String?) {
        if !isOfflineMode && route != .launcher {
            onToastMessage?(error ?? "Mất kết nối máy chủ")
            route = .launcher
        }
    }

    func socket(_ client: GunnySocketClient, didReceive packet: GSPacketIn) {
        var pkg = packet
        switch pkg.code {
        case 1:
            handleLoginResponse(&pkg)
        case 2:
            let reason = pkg.readUTF()
            onToastMessage?(reason.isEmpty ? "Tài khoản đăng nhập từ nơi khác" : reason)
            logout()
        case 3:
            _ = pkg.readInt()
            let msg = pkg.readUTF()
            if !msg.isEmpty {
                onToastMessage?(msg)
                appendChat(ChatMessageItem(sender: "Hệ thống", message: msg, isSystem: true, isTeam: false))
            }
        case 19:
            _ = pkg.readInt() // zoneId
            _ = pkg.readByte() // channel
            let isTeam = pkg.readBoolean()
            let sender = pkg.readUTF()
            let msg = pkg.readUTF()
            if sender != selfPlayer.nickName && !msg.isEmpty {
                appendChat(ChatMessageItem(sender: sender, message: msg, isSystem: false, isTeam: isTeam))
            }
        case 38:
            handlePrivateInfo(&pkg)
        case 44:
            GunnySoundManager.shared.play(id: "008")
            NotificationCenter.default.post(name: .gunnyShopPurchased, object: nil)
            notifyInventoryUpdated()
        case 58:
            let resByte = pkg.readUInt8()
            let ok = (resByte == 0)
            GunnySoundManager.shared.play(id: ok ? "063" : "064")
            let ev = ForgeResultEvent(
                kind: .compose,
                isSuccess: ok,
                message: ok ? "✨ Hợp thành chỉ số THÀNH CÔNG!" : "💥 Hợp thành thất bại, đá đã tiêu hao."
            )
            NotificationCenter.default.post(name: .gunnyForgeResult, object: ev)
            onToastMessage?(ev.message)
            notifyInventoryUpdated()
        case 59:
            let status = pkg.readUInt8()
            let isSuccess = pkg.readBoolean()
            let ok = (status == 0 && isSuccess)
            GunnySoundManager.shared.play(id: ok ? "063" : "064")
            let ev = ForgeResultEvent(
                kind: .strengthen,
                isSuccess: ok,
                message: ok ? "🔥 Cường hoá THÀNH CÔNG RỰC RỠ!" : "💥 Cường hoá thất bại!"
            )
            NotificationCenter.default.post(name: .gunnyForgeResult, object: ev)
            onToastMessage?(ev.message)
            notifyInventoryUpdated()
        case 64:
            handleGridGoods(&pkg)
        case 67:
            handlePublicPlayerInfo(&pkg)
        case 76:
            let cnt = max(0, min(32, Int(pkg.readInt())))
            var rows: [(Int, Int, Int)] = []
            for _ in 0..<cnt {
                let tid = Int(pkg.readInt())
                let valid = Int(pkg.readInt())
                let rate = Int(pkg.readInt())
                rows.append((tid, valid, rate))
            }
            let isBind = pkg.readBoolean()
            latestFusionPreview = rows.map {
                FusionPreviewItem(templateId: $0.0, validDate: $0.1, ratePercent: $0.2, isBind: isBind)
            }
            NotificationCenter.default.post(name: .gunnyFusionPreview, object: nil)
        case 78:
            let ok = pkg.readBoolean()
            GunnySoundManager.shared.play(id: ok ? "063" : "064")
            let ev = ForgeResultEvent(
                kind: .fusion,
                isSuccess: ok,
                message: ok ? "⚗️ Dung luyện THÀNH CÔNG! Nhận đồ tại ô Kết quả!" : "💥 Dung luyện thất bại!"
            )
            NotificationCenter.default.post(name: .gunnyForgeResult, object: ev)
            onToastMessage?(ev.message)
            notifyInventoryUpdated()
        case 91:
            handleBattlePacket(&pkg)
        case 94:
            handleRoomPacket(&pkg)
        case 113:
            onToastMessage?("Đã nhận vật phẩm đính kèm vào Túi Đồ!")
            notifyInventoryUpdated()
        case 178:
            let cnt = max(0, min(500, Int(pkg.readInt())))
            for _ in 0..<cnt {
                let qid = Int(pkg.readInt())
                let isComp = pkg.readBoolean()
                let c1 = Int(pkg.readInt())
                let c2 = Int(pkg.readInt())
                let c3 = Int(pkg.readInt())
                let c4 = Int(pkg.readInt())
                pkg.skipDate()
                let rep = Int(pkg.readInt())
                let rand = Int(pkg.readInt())
                let exist = pkg.readBoolean()
                liveQuestProgress[qid] = LiveQuestProgressSnapshot(
                    questId: qid,
                    isComplete: isComp,
                    conditionRemaining: [c1, c2, c3, c4],
                    repeatFinish: rep,
                    randDouble: rand,
                    isExist: exist
                )
            }
            NotificationCenter.default.post(name: .gunnyQuestsUpdated, object: nil)
        case 179:
            let qid = Int(pkg.readInt())
            GunnySoundManager.shared.play(id: "063")
            if questEntries.contains(where: { $0.id == qid }) {
                liveQuestProgress[qid] = LiveQuestProgressSnapshot(
                    questId: qid,
                    isComplete: true,
                    conditionRemaining: [0, 0, 0, 0],
                    repeatFinish: 0,
                    randDouble: 1,
                    isExist: true
                )
            }
            NotificationCenter.default.post(name: .gunnyQuestsUpdated, object: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.refreshQuests(autoAcceptUnlocked: true)
            }
        case 227:
            isProcessorReady = true
            requestHallRoomList()
        default:
            break
        }
    }

    private func notifyPlayerUpdated() {
        onPlayerUpdated?()
        NotificationCenter.default.post(name: .gunnyPlayerUpdated, object: nil)
    }

    private func notifyInventoryUpdated() {
        onInventoryUpdated?()
        NotificationCenter.default.post(name: .gunnyInventoryUpdated, object: nil)
    }

    private func appendChat(_ item: ChatMessageItem) {
        chatMessages.append(item)
        if chatMessages.count > 80 {
            chatMessages.removeFirst(chatMessages.count - 80)
        }
        onChatUpdated?()
    }

    private func handleLoginResponse(_ pkg: inout GSPacketIn) {
        let status = pkg.readUInt8()
        guard status == 0 else {
            onToastMessage?("Đăng nhập kênh Game thất bại (mã \(status))")
            return
        }
        if pkg.clientId > 0 { selfPlayer.id = Int(pkg.clientId) }
        selfPlayer.zoneId = Int(pkg.readInt())
        selfPlayer.attack = Int(pkg.readInt())
        selfPlayer.defence = Int(pkg.readInt())
        selfPlayer.agility = Int(pkg.readInt())
        selfPlayer.luck = Int(pkg.readInt())
        selfPlayer.gp = Int(pkg.readInt())
        _ = pkg.readInt() // repute
        selfPlayer.gold = Int(pkg.readInt())
        selfPlayer.money = Int(pkg.readInt())
        selfPlayer.medal = Int(pkg.readInt())
        _ = pkg.readInt() // score
        selfPlayer.hide = Int(pkg.readInt())
        selfPlayer.fightPower = Int(pkg.readInt())

        route = .hall
        notifyPlayerUpdated()
        refreshQuests(autoAcceptUnlocked: true)
    }

    private func handlePrivateInfo(_ pkg: inout GSPacketIn) {
        selfPlayer.money = Int(pkg.readInt())
        selfPlayer.medal = Int(pkg.readInt())
        _ = pkg.readInt() // score
        selfPlayer.gold = Int(pkg.readInt())
        selfPlayer.giftToken = Int(pkg.readInt())
        notifyPlayerUpdated()
    }

    private func handlePublicPlayerInfo(_ pkg: inout GSPacketIn) {
        guard pkg.clientId == Int32(selfPlayer.id) || selfPlayer.id == 0 else { return }
        selfPlayer.gp = Int(pkg.readInt())
        _ = pkg.readInt() // offer
        _ = pkg.readInt() // richesOffer
        _ = pkg.readInt() // richesRob
        selfPlayer.winCount = Int(pkg.readInt())
        selfPlayer.totalCount = Int(pkg.readInt())
        _ = pkg.readInt() // escape
        selfPlayer.attack = Int(pkg.readInt())
        selfPlayer.defence = Int(pkg.readInt())
        selfPlayer.agility = Int(pkg.readInt())
        selfPlayer.luck = Int(pkg.readInt())
        selfPlayer.hp = Int(pkg.readInt())
        selfPlayer.hide = Int(pkg.readInt())
        let style = pkg.readUTF()
        if !style.isEmpty {
            selfPlayer.style = style
            let cols = style.components(separatedBy: ",")
            if cols.count > 6, let wid = Int(cols[6].components(separatedBy: "|")[0]), wid > 0 {
                selfPlayer.weaponId = wid
            }
            if cols.count > 10, let did = Int(cols[10].components(separatedBy: "|")[0]), did > 0 {
                selfPlayer.deputyWeaponId = did
            }
        }
        selfPlayer.colors = pkg.readUTF()
        selfPlayer.skin = pkg.readUTF()
        _ = pkg.readBoolean()
        _ = pkg.readInt()
        selfPlayer.consortiaName = pkg.readUTF()
        _ = pkg.readInt()
        _ = pkg.readInt()
        _ = pkg.readInt()
        selfPlayer.nimbus = Int(pkg.readInt())
        _ = pkg.readUTF()
        _ = pkg.readUTF()
        let fp = Int(pkg.readInt())
        if fp > 0 { selfPlayer.fightPower = fp }
        notifyPlayerUpdated()
    }

    private func handleGridGoods(_ pkg: inout GSPacketIn) {
        let bagType = Int(pkg.readInt())
        let count = Int(pkg.readInt())
        guard count >= 0 && count <= 500 else { return }

        for _ in 0..<count {
            let slot = Int(pkg.readInt())
            let isPresent = pkg.readBoolean()
            if isPresent {
                _ = pkg.readInt() // userId
                let itemId = Int(pkg.readInt())
                let itemCount = Int(pkg.readInt())
                let place = Int(pkg.readInt())
                let templateId = Int(pkg.readInt())
                let atkComp = Int(pkg.readInt())
                let defComp = Int(pkg.readInt())
                let agiComp = Int(pkg.readInt())
                let lukComp = Int(pkg.readInt())
                let strLv = Int(pkg.readInt())
                let strExp = Int(pkg.readInt())
                let isBinds = pkg.readBoolean()
                _ = pkg.readBoolean() // isJudge
                pkg.skipDate() // beginDate
                _ = pkg.readInt() // validDate
                _ = pkg.readUTF() // color
                _ = pkg.readUTF() // skin
                _ = pkg.readBoolean() // isUsed
                for _ in 0..<6 { _ = pkg.readInt() } // holes 1..6
                let pic = pkg.readUTF()
                _ = pkg.readInt() // refineryLevel
                pkg.skipDate() // discolorValidDate
                _ = pkg.readInt() // strengthenTimes
                _ = pkg.readByte() // hole5Lv
                _ = pkg.readInt() // hole5Exp
                _ = pkg.readByte() // hole6Lv
                _ = pkg.readInt() // hole6Exp
                let isGold = pkg.readBoolean()
                if isGold {
                    _ = pkg.readInt()
                    pkg.skipDate()
                }
                _ = pkg.readUTF() // latentCur
                _ = pkg.readUTF() // latentNew
                pkg.skipDate() // latentEnd

                let item = InventoryItem(
                    bagType: bagType,
                    place: place,
                    itemId: itemId,
                    templateId: templateId,
                    count: itemCount,
                    strengthenLevel: strLv,
                    strengthenExp: strExp,
                    attackCompose: atkComp,
                    defendCompose: defComp,
                    agilityCompose: agiComp,
                    luckCompose: lukComp,
                    isBinds: isBinds,
                    pic: pic
                )
                setBagSlot(bagType: bagType, slot: place, item: item)
                if bagType == 0 && place == 6 { selfPlayer.weaponId = templateId }
                if bagType == 0 && place == 15 { selfPlayer.deputyWeaponId = templateId }
            } else {
                setBagSlot(bagType: bagType, slot: slot, item: nil)
            }
        }
        notifyInventoryUpdated()
    }

    private func setBagSlot(bagType: Int, slot: Int, item: InventoryItem?) {
        switch bagType {
        case 0: equipBag[slot] = item
        case 1: propBag[slot] = item
        case 12: storeBag[slot] = item
        default: break
        }
    }

    // MARK: - Room Packets (94)

    private func handleRoomPacket(_ pkg: inout GSPacketIn) {
        let sub = Int(pkg.readUInt8())
        switch sub {
        case 0: // GAME_ROOM_CREATE
            let id = Int(pkg.readInt())
            let type = Int(pkg.readByte())
            let hard = Int(pkg.readByte())
            let timeType = Int(pkg.readByte())
            let total = Int(pkg.readByte())
            _ = pkg.readByte() // viewerCnt
            let placeCnt = Int(pkg.readByte())
            let locked = pkg.readBoolean()
            let mapId = Int(pkg.readInt())
            let started = pkg.readBoolean()
            let name = pkg.readUTF()
            let gMode = Int(pkg.readByte())

            currentRoom = RoomSummary(
                id: id, type: type, timeType: timeType, totalPlayer: total,
                placeCount: placeCnt, isLocked: locked, mapId: mapId,
                isPlaying: started, name: name, gameMode: gMode, hardLevel: hard
            )
            roomPlayers.removeAll()
            roomPlayers[selfPlayer.id] = RoomPlayerSlot(place: 0, team: 1, isReady: true, isHost: true, player: selfPlayer)
            isMatchSearching = false
            route = .room
            onRoomUpdated?()

        case 2: // GAME_ROOM_SETUP_CHANGE
            let isOpenBoss = pkg.readBoolean()
            if isOpenBoss { _ = pkg.readUTF() }
            let mapId = Int(pkg.readInt())
            let rType = Int(pkg.readByte())
            _ = pkg.readUTF() // pass
            let rName = pkg.readUTF()
            let tType = Int(pkg.readByte())
            let hLv = Int(pkg.readByte())
            currentRoom?.mapId = mapId
            currentRoom?.type = rType
            currentRoom?.name = rName
            currentRoom?.timeType = tType
            currentRoom?.hardLevel = hLv
            onRoomUpdated?()

        case 4: // GAME_ROOM_ADDPLAYER
            let pid = Int(pkg.clientId)
            _ = pkg.readBoolean() // isInGame
            let place = Int(pkg.readByte())
            let team = Int(pkg.readByte())
            _ = pkg.readBoolean() // isFirstIn
            let grade = Int(pkg.readInt())
            _ = pkg.readInt() // offer
            let hide = Int(pkg.readInt())
            _ = pkg.readInt() // repute
            _ = pkg.readInt() // delay
            _ = pkg.readInt() // zoneId

            var prof = (pid == selfPlayer.id) ? selfPlayer : PlayerProfile()
            if pid != selfPlayer.id {
                prof.id = Int(pkg.readInt())
                prof.nickName = pkg.readUTF()
                _ = pkg.readByte()
                prof.vipLevel = Int(pkg.readInt())
                prof.sex = pkg.readBoolean()
                prof.style = pkg.readUTF()
                prof.colors = pkg.readUTF()
                prof.skin = pkg.readUTF()
                prof.weaponId = Int(pkg.readInt())
                prof.deputyWeaponId = Int(pkg.readInt())
                prof.grade = grade
                prof.hide = hide
            }
            roomPlayers[pid] = RoomPlayerSlot(place: place, team: team, isReady: place == 0, isHost: place == 0, player: prof)
            if pid == selfPlayer.id && route == .hall {
                route = .room
            }
            onRoomUpdated?()

        case 5: // GAME_ROOM_REMOVEPLAYER
            let pid = Int(pkg.clientId)
            roomPlayers.removeValue(forKey: pid)
            if pid == selfPlayer.id {
                currentRoom = nil
                isMatchSearching = false
                route = .hall
            } else {
                onRoomUpdated?()
            }

        case 9: // ROOMLIST_UPDATE
            _ = pkg.readInt() // roomTotal
            let count = Int(pkg.readInt())
            var list: [RoomSummary] = []
            if count > 0 && count <= 100 {
                for _ in 0..<count {
                    let id = Int(pkg.readInt())
                    let type = Int(pkg.readByte())
                    let timeType = Int(pkg.readByte())
                    let total = Int(pkg.readByte())
                    _ = pkg.readByte() // viewer
                    _ = pkg.readByte() // maxViewer
                    let placeCnt = Int(pkg.readByte())
                    let locked = pkg.readBoolean()
                    let mapId = Int(pkg.readInt())
                    let playing = pkg.readBoolean()
                    let name = pkg.readUTF()
                    let gMode = Int(pkg.readByte())
                    let hard = Int(pkg.readByte())
                    _ = pkg.readInt() // levelLimits
                    _ = pkg.readBoolean() // isOpenBoss
                    list.append(RoomSummary(
                        id: id, type: type, timeType: timeType, totalPlayer: total,
                        placeCount: placeCnt, isLocked: locked, mapId: mapId,
                        isPlaying: playing, name: name, gameMode: gMode, hardLevel: hard
                    ))
                }
            }
            hallRooms = list
            onRoomListUpdated?()

        case 10: // GAME_ROOM_UPDATE_PLACE
            var openStates: [Bool] = []
            for _ in 0..<8 {
                let st = pkg.readInt()
                openStates.append(st != 0)
            }
            roomPlacesOpen = openStates
            onRoomUpdated?()

        case 11: // GAME_PICKUP_CANCEL
            isMatchSearching = false
            onRoomUpdated?()

        case 12: // GAME_PICKUP_STYLE
            currentRoom?.gameMode = Int(pkg.readByte())
            onRoomUpdated?()

        case 13: // GAME_PICKUP_WAIT
            isMatchSearching = true
            onRoomUpdated?()

        case 15: // GAME_PLAYER_STATE_CHANGE
            for idx in 0..<8 {
                let st = pkg.readByte()
                for (pid, slot) in roomPlayers where slot.place == idx {
                    var updated = slot
                    updated.isReady = (st == 1 || slot.place == 0)
                    roomPlayers[pid] = updated
                }
            }
            onRoomUpdated?()

        default:
            break
        }
    }

    // MARK: - Battle Packets (91)

    private func handleBattlePacket(_ pkg: inout GSPacketIn) {
        let sub = Int(pkg.readUInt8())
        switch sub {
        case 101: // GAME_CREATE
            parseGameCreate(&pkg)
        case 103: // GAME_LOAD
            battleTurnTimeSec = max(5, Int(pkg.readInt()))
            battleMapId = Int(pkg.readInt())
            // Immediately notify server we loaded 100% of native assets!
            sendBattleLoadProgress(100)
        case 99: // START_GAME
            parseGameStart(&pkg)
        case 6: // TURN
            parseTurnChange(&pkg)
        case 2: // FIRE
            parsePlayerShoot(&pkg)
        case 7: // DIRECTION
            let lid = Int(pkg.extend1)
            let dir = Int(pkg.readInt())
            if var l = livings[lid] {
                l.direction = dir < 0 ? -1 : 1
                livings[lid] = l
                onBattleLivingUpdated?(lid)
            }
        case 9: // MOVESTART
            let lid = Int(pkg.extend1)
            _ = pkg.readBoolean()
            _ = pkg.readByte()
            let tx = Int(pkg.readInt())
            let ty = Int(pkg.readInt())
            let dir = Int(pkg.readByte())
            let alive = pkg.readBoolean()
            if var l = livings[lid] {
                l.pos = CGPoint(x: tx, y: ty)
                l.direction = dir < 0 ? -1 : 1
                l.isLiving = alive
                livings[lid] = l
                onBattleLivingUpdated?(lid)
            }
        case 11: // HEALTH / PLAYER_BLOOD
            let lid = Int(pkg.extend1)
            _ = pkg.readByte()
            let hp = Int(pkg.readInt())
            _ = pkg.readInt()
            if var l = livings[lid] {
                l.blood = max(0, hp)
                if l.blood == 0 { l.isLiving = false }
                livings[lid] = l
                onBattleLivingUpdated?(lid)
            }
        case 12: // SKIPNEXT
            break
        case 14: // DANDER
            let lid = Int(pkg.extend1)
            if var l = livings[lid] {
                l.dander = Int(pkg.readInt())
                livings[lid] = l
                onBattleLivingUpdated?(lid)
            }
        case 15: // STUNT
            let lid = Int(pkg.extend1)
            onBattlePowTriggered?(lid)
        case 17, 38: // VANE / WIND
            battleWind = Double(pkg.readInt()) / 10.0
            onBattleTurnChanged?(currentTurnLivingId, battleWind)
        case 33: // FROST
            let lid = Int(pkg.extend1)
            if var l = livings[lid] {
                l.isFrozen = pkg.readBoolean()
                livings[lid] = l
                onBattleLivingUpdated?(lid)
            }
        case 35: // HIDE
            let lid = Int(pkg.extend1)
            if var l = livings[lid] {
                l.isHidden = pkg.readBoolean()
                livings[lid] = l
                onBattleLivingUpdated?(lid)
            }
        case 41: // PLAYER_PROPERTY
            break
        case 46: // ADDATTACK
            let lid = Int(pkg.extend1)
            if var l = livings[lid] {
                l.shootCount = max(1, Int(pkg.readUInt8()))
                livings[lid] = l
            }
        case 55: // LIVING_MOVETO
            let lid = Int(pkg.extend1)
            let fx = Int(pkg.readInt())
            let fy = Int(pkg.readInt())
            let tx = Int(pkg.readInt())
            let ty = Int(pkg.readInt())
            let spd = Int(pkg.readInt())
            let act = pkg.readUTF()
            _ = pkg.readUTF()
            if var l = livings[lid] {
                l.pos = CGPoint(x: tx, y: ty)
                l.direction = tx >= fx ? 1 : -1
                livings[lid] = l
            }
            onBattleLivingMoved?(LivingMoveEvent(
                livingId: lid,
                fromPos: CGPoint(x: fx, y: fy),
                toPos: CGPoint(x: tx, y: ty),
                speed: spd,
                action: act,
                isJumpOrFall: false,
                isHeavyFall: false
            ))
        case 56, 57: // LIVING_FALLING / LIVING_JUMP
            let lid = Int(pkg.extend1)
            let tx = Int(pkg.readInt())
            let ty = Int(pkg.readInt())
            let spd = Int(pkg.readInt())
            let act = pkg.readUTF()
            let fType = Int(pkg.readInt())
            let fromPt = livings[lid]?.pos ?? CGPoint(x: tx, y: ty)
            if var l = livings[lid] {
                l.pos = CGPoint(x: tx, y: ty)
                livings[lid] = l
            }
            onBattleLivingMoved?(LivingMoveEvent(
                livingId: lid,
                fromPos: fromPt,
                toPos: CGPoint(x: tx, y: ty),
                speed: spd,
                action: act,
                isJumpOrFall: true,
                isHeavyFall: sub == 56 && fType > 0
            ))
        case 58, 61: // LIVING_BEAT / LIVING_RANGEATTACKING
            let attackerId = Int(pkg.extend1)
            let act = (sub == 58) ? pkg.readUTF() : "attack"
            let cnt = Int(pkg.readInt())
            var hits: [LivingHitTarget] = []
            for _ in 0..<max(0, min(16, cnt)) {
                let targetId = Int(pkg.readInt())
                let dmg = Int(pkg.readInt())
                let remBlood = max(0, Int(pkg.readInt()))
                let dander = Int(pkg.readInt())
                let eff = Int(pkg.readInt())
                if var l = livings[targetId] {
                    l.blood = remBlood
                    l.dander = dander
                    if remBlood == 0 { l.isLiving = false }
                    livings[targetId] = l
                }
                hits.append(LivingHitTarget(
                    targetId: targetId,
                    damage: dmg,
                    remainingBlood: remBlood,
                    dander: dander,
                    isCrit: eff == 2
                ))
            }
            onBattleLivingAttack?(LivingAttackEvent(attackerId: attackerId, action: act, hits: hits))
        case 59: // LIVING_SAY
            let lid = Int(pkg.extend1)
            let msg = pkg.readUTF()
            let sType = Int(pkg.readInt())
            if !msg.isEmpty {
                onBattleLivingSay?(LivingSpeechEvent(livingId: lid, message: msg, sayType: sType))
            }
        case 63: // PLAY_SOUND
            let snd = pkg.readUTF()
            GunnySoundManager.shared.play(id: snd)
        case 71: // CONTROL_BGM
            let on = pkg.readBoolean()
            GunnySoundManager.shared.setBgmActive(on)
        case 64: // ADD_LIVING (NPC/Monster)
            let lType = Int(pkg.readUInt8())
            let lid = Int(pkg.readInt())
            let name = pkg.readUTF()
            let modelId = pkg.readUTF()
            let actionStr = pkg.readUTF()
            let lx = Int(pkg.readInt())
            let ly = Int(pkg.readInt())
            let blood = Int(pkg.readInt())
            let maxBlood = Int(pkg.readInt())
            let team = Int(pkg.readInt())
            let dir = Int(pkg.readByte())
            livings[lid] = BattleLiving(
                livingId: lid, playerId: -lType, name: name, isSelf: false, isPlayer: false,
                team: team, sex: true, style: ",,,,,,,,", weaponId: 7001, deputyWeaponId: 0,
                nimbus: 0, pos: CGPoint(x: lx, y: ly), direction: dir < 0 ? -1 : 1,
                blood: blood, maxBlood: max(1, maxBlood),
                livingType: lType, modelId: modelId, actionStr: actionStr
            )
            onBattleLivingUpdated?(lid)
        case 72: // LIVING_BOLTMOVE
            let lid = Int(pkg.extend1)
            let nx = Int(pkg.readInt())
            let ny = Int(pkg.readInt())
            if var l = livings[lid] {
                l.pos = CGPoint(x: nx, y: ny)
                livings[lid] = l
                onBattleLivingUpdated?(lid)
            }
        case 89: // SHOW_CARDS
            let cnt = Int(pkg.readInt())
            var items: [FlippedCardItem] = []
            for _ in 0..<max(0, min(30, cnt)) {
                let idx = Int(pkg.readUInt8())
                let tplId = Int(pkg.readInt())
                let itemCnt = Int(pkg.readInt())
                items.append(FlippedCardItem(
                    index: idx,
                    actorLivingId: 0,
                    actorName: "",
                    isSelf: false,
                    templateId: tplId,
                    count: itemCnt,
                    isAuto: true
                ))
            }
            onBattleShowRemainingCards?(items)
        case 98: // TAKE_CARD
            let actorLid = Int(pkg.extend1 != 0 ? pkg.extend1 : pkg.clientId)
            let isAuto = pkg.readBoolean()
            let idx = Int(pkg.readUInt8())
            let tplId = Int(pkg.readInt())
            let cnt = Int(pkg.readInt())
            _ = pkg.readBoolean()
            let actor = livings[actorLid]
            let isSelf = (actor?.isSelf == true) || (actorLid == selfPlayer.id)
            if isSelf {
                sendTakeTempItems(slot: -1)
            }
            onBattleCardFlipped?(FlippedCardItem(
                index: idx,
                actorLivingId: actorLid,
                actorName: actor?.name ?? "",
                isSelf: isSelf,
                templateId: tplId,
                count: cnt,
                isAuto: isAuto
            ))
        case 113: // GAME_MISSION_INFO
            let missionId = Int(pkg.readInt())
            let name = pkg.readUTF()
            let success = pkg.readUTF()
            let failure = pkg.readUTF()
            _ = pkg.readUTF() // desc
            let title = pkg.readUTF()
            let totalMission = Int(pkg.readInt())
            let sessionId = Int(pkg.readInt())
            let banner = MissionStageBanner(
                missionId: missionId,
                name: name,
                title: title,
                successTip: success,
                failureTip: failure,
                sessionId: sessionId,
                totalSession: totalMission
            )
            currentMissionBanner = banner
            onBattleMissionBanner?(banner)
        case 112: // GAME_MISSION_OVER
            let bossCardCount = Int(pkg.readInt())
            let hasNext = pkg.readBoolean()
            if hasNext {
                _ = pkg.readUTF()
                _ = pkg.readBoolean()
            } else {
                _ = pkg.readBoolean()
            }
            let pCnt = Int(pkg.readInt())
            var myWin = false
            var myGainGP = 0
            var myPBCnt = max(1, bossCardCount)
            for _ in 0..<max(0, min(16, pCnt)) {
                let uid = Int(pkg.readInt())
                _ = pkg.readInt() // grade
                _ = pkg.readInt() // expGP
                let gainGP = Int(pkg.readInt())
                let isWin = pkg.readBoolean()
                _ = pkg.readInt() // bCnt
                let pBCnt = Int(pkg.readInt())
                _ = pkg.readBoolean() // hasFight
                _ = pkg.readBoolean() // hasVip
                if uid == selfPlayer.id {
                    myWin = isWin
                    myGainGP = gainGP
                    myPBCnt = pBCnt
                }
            }
            if hasNext && bossCardCount > 0 {
                let settlement = BattleSettlementState(
                    didWin: myWin,
                    gainGP: myGainGP,
                    gainOffer: 0,
                    totalCards: 9,
                    maxPicks: max(1, myPBCnt),
                    isBossStageCard: true,
                    hasNextMissionStage: true
                )
                activeSettlement = settlement
                onBattleSettlement?(settlement)
            } else if hasNext && bossCardCount == 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    self.sendMissionPrepareAndStart()
                }
            }
        case 115: // GAME_ALL_MISSION_OVER
            let pCnt = Int(pkg.readInt())
            var myWin = false
            var myGainGP = 0
            for _ in 0..<max(0, min(16, pCnt)) {
                let uid = Int(pkg.readInt())
                for _ in 0..<12 { _ = pkg.readInt() }
                let gainGP = Int(pkg.readInt())
                let isWin = pkg.readBoolean()
                if uid == selfPlayer.id {
                    myWin = isWin
                    myGainGP = gainGP
                }
            }
            lastBattleWon = myWin
            let settlement = BattleSettlementState(
                didWin: myWin,
                gainGP: myGainGP,
                gainOffer: 0,
                totalCards: 21,
                maxPicks: myWin ? 2 : 0,
                isBossStageCard: false,
                hasNextMissionStage: false
            )
            activeSettlement = settlement
            onBattleSettlement?(settlement)
        case 100: // GAME_OVER
            parseGameOver(&pkg)
        default:
            break
        }
    }

    private func parseGameCreate(_ pkg: inout GSPacketIn) {
        isMatchSearching = false
        livings.removeAll()
        lastShotPower = 0
        currentMissionBanner = nil
        activeSettlement = nil
        _ = pkg.readInt() // roomType
        _ = pkg.readInt() // gameMode
        let timeType = Int(pkg.readInt())
        battleTurnTimeSec = timeType == 1 ? 7 : (timeType == 2 ? 10 : 15)

        let pCount = Int(pkg.readInt())
        guard pCount > 0 && pCount <= 16 else { return }

        for _ in 0..<pCount {
            let zoneId = Int(pkg.readInt())
            _ = pkg.readUTF() // zoneName
            let pid = Int(pkg.readInt())
            let nick = pkg.readUTF()
            _ = pkg.readBoolean() // isViewer
            _ = pkg.readByte() // typeVIP
            _ = pkg.readInt() // vipLv
            let sex = pkg.readBoolean()
            _ = pkg.readInt() // hide
            let style = pkg.readUTF()
            _ = pkg.readUTF() // colors
            _ = pkg.readUTF() // skin
            _ = pkg.readInt() // grade
            _ = pkg.readInt() // repute
            let weaponId = Int(pkg.readInt())
            if weaponId != 0 {
                _ = pkg.readInt()
                _ = pkg.readUTF()
                pkg.skipDate()
            }
            let deputyId = Int(pkg.readInt())
            let nimbus = Int(pkg.readInt())
            _ = pkg.readBoolean() // isShowConsortia
            _ = pkg.readInt() // consortiaId
            _ = pkg.readUTF() // consortiaName
            _ = pkg.readInt() // badgeId
            _ = pkg.readInt() // u1
            _ = pkg.readInt() // u2
            _ = pkg.readInt() // win
            _ = pkg.readInt() // total
            _ = pkg.readInt() // fp
            _ = pkg.readInt() // apprentice
            _ = pkg.readInt() // masterId
            _ = pkg.readUTF() // masterStr
            _ = pkg.readInt() // achieve
            _ = pkg.readUTF() // honor
            _ = pkg.readInt() // offer
            _ = pkg.readBoolean() // leagueFirst
            _ = pkg.readInt() // leagueScore
            let married = pkg.readBoolean()
            if married {
                _ = pkg.readInt()
                _ = pkg.readUTF()
            }
            for _ in 0..<6 { _ = pkg.readInt() } // 6 addition ints
            let team = Int(pkg.readInt())
            let livingId = Int(pkg.readInt())
            let maxBlood = Int(pkg.readInt())
            let petCnt = Int(pkg.readInt())
            if petCnt > 0 && petCnt <= 10 {
                for _ in 0..<petCnt {
                    _ = pkg.readInt() // place
                    _ = pkg.readInt() // tplId
                    _ = pkg.readInt() // id
                    _ = pkg.readUTF() // name
                    _ = pkg.readInt() // userId
                    _ = pkg.readInt() // level
                    let skCnt = Int(pkg.readInt())
                    if skCnt > 0 && skCnt <= 20 {
                        for _ in 0..<skCnt {
                            _ = pkg.readInt()
                            _ = pkg.readInt()
                        }
                    }
                }
            }

            let isMe = (pid == selfPlayer.id && (zoneId == selfPlayer.zoneId || selfPlayer.zoneId == 0))
            livings[livingId] = BattleLiving(
                livingId: livingId,
                playerId: pid,
                name: nick,
                isSelf: isMe,
                isPlayer: true,
                team: team,
                sex: sex,
                style: style,
                weaponId: weaponId > 0 ? weaponId : 7008,
                deputyWeaponId: deputyId,
                nimbus: nimbus,
                pos: CGPoint(x: 300, y: 200),
                direction: 1,
                blood: max(1, maxBlood),
                maxBlood: max(1, maxBlood)
            )
        }
    }

    private func parseGameStart(_ pkg: inout GSPacketIn) {
        let pCount = Int(pkg.readInt())
        if pCount > 0 && pCount <= 16 {
            for _ in 0..<pCount {
                let lid = Int(pkg.readInt())
                let px = Int(pkg.readInt())
                let py = Int(pkg.readInt())
                let dir = Int(pkg.readInt())
                let hp = Int(pkg.readInt())
                let maxHp = Int(pkg.readInt())
                let team = Int(pkg.readInt())
                _ = pkg.readInt() // refineryLv
                _ = pkg.readInt() // powerRatio
                let dander = Int(pkg.readInt())
                let bCnt = Int(pkg.readInt())
                if bCnt > 0 && bCnt <= 50 {
                    for _ in 0..<bCnt {
                        _ = pkg.readInt()
                        _ = pkg.readInt()
                    }
                }
                let obCnt = Int(pkg.readInt())
                if obCnt > 0 && obCnt <= 50 {
                    for _ in 0..<obCnt { _ = pkg.readInt() }
                }
                let frozen = pkg.readBoolean()
                let hidden = pkg.readBoolean()
                let noHole = pkg.readBoolean()
                _ = pkg.readBoolean()
                let propCnt = Int(pkg.readInt())
                if propCnt > 0 && propCnt <= 50 {
                    for _ in 0..<propCnt {
                        _ = pkg.readUTF()
                        _ = pkg.readUTF()
                    }
                }
                if var l = livings[lid] {
                    l.pos = CGPoint(x: px, y: py)
                    l.direction = dir < 0 ? -1 : 1
                    l.blood = hp
                    l.maxBlood = max(1, maxHp)
                    l.team = team
                    l.dander = dander
                    l.isFrozen = frozen
                    l.isHidden = hidden
                    l.isNoHole = noHole
                    l.isLiving = hp > 0
                    livings[lid] = l
                }
            }
        }
        route = .battle
        onBattleStarted?()
    }

    private func parseTurnChange(_ pkg: inout GSPacketIn) {
        let turnLid = Int(pkg.extend1)
        currentTurnLivingId = turnLid
        guard livings[turnLid]?.isPlayer == true else {
            onBattleTurnChanged?(turnLid, battleWind)
            return
        }
        _ = pkg.readBoolean() // wind sign
        _ = pkg.readByte()
        _ = pkg.readByte()
        _ = pkg.readByte()
        let hidden = pkg.readBoolean()
        let turnTime = Int(pkg.readInt())
        if turnTime > 0 { battleTurnTimeSec = turnTime }
        if var active = livings[turnLid] {
            active.isHidden = hidden
            livings[turnLid] = active
        }
        let boxCount = Int(pkg.readInt())
        if boxCount > 0 && boxCount <= 64 {
            for _ in 0..<boxCount {
                _ = pkg.readInt(); _ = pkg.readInt(); _ = pkg.readInt(); _ = pkg.readInt()
            }
        }
        let lCount = Int(pkg.readInt())
        if lCount > 0 && lCount <= 32 {
            for _ in 0..<lCount {
                let lid = Int(pkg.readInt())
                let alive = pkg.readBoolean()
                let lx = Int(pkg.readInt())
                let ly = Int(pkg.readInt())
                let hp = Int(pkg.readInt())
                let noHole = pkg.readBoolean()
                let maxEn = Int(pkg.readInt())
                _ = pkg.readInt() // psychic
                let dander = Int(pkg.readInt())
                _ = pkg.readInt() // petMaxMP
                _ = pkg.readInt() // petMP
                let shootCnt = Int(pkg.readInt())
                _ = pkg.readInt() // flyCount
                if var l = livings[lid] {
                    l.isLiving = alive
                    if alive { l.pos = CGPoint(x: lx, y: ly) }
                    l.blood = max(0, hp)
                    l.isNoHole = noHole
                    l.maxEnergy = Double(max(100, maxEn))
                    l.energy = l.maxEnergy
                    l.dander = dander
                    l.shootCount = max(1, shootCnt)
                    livings[lid] = l
                }
            }
        }
        onBattleTurnChanged?(turnLid, battleWind)
    }

    private func parsePlayerShoot(_ pkg: inout GSPacketIn) {
        let shooterId = Int(pkg.extend1)
        battleWind = Double(pkg.readInt()) / 10.0
        _ = pkg.readBoolean()
        _ = pkg.readByte()
        _ = pkg.readByte()
        _ = pkg.readByte()

        let bombCount = Int(pkg.readInt())
        guard bombCount > 0 && bombCount <= 24 else { return }
        var flights: [BombFlight] = []

        for _ in 0..<bombCount {
            _ = pkg.readInt() // number
            _ = pkg.readInt() // shootCount
            let isHole = pkg.readBoolean()
            let bid = Int(pkg.readInt())
            let bx = CGFloat(pkg.readInt())
            let by = CGFloat(pkg.readInt())
            let bvx = CGFloat(pkg.readInt())
            let bvy = CGFloat(pkg.readInt())
            let ballId = Int(pkg.readInt())
            _ = pkg.readUTF() // changedPartical
            _ = pkg.readInt()
            _ = pkg.readInt()
            let actCount = Int(pkg.readInt())
            var steps: [BombActionStep] = []
            if actCount > 0 && actCount <= 120 {
                for _ in 0..<actCount {
                    steps.append(BombActionStep(
                        timeMs: Int(pkg.readInt()),
                        type: Int(pkg.readInt()),
                        p1: Int(pkg.readInt()),
                        p2: Int(pkg.readInt()),
                        p3: Int(pkg.readInt()),
                        p4: Int(pkg.readInt())
                    ))
                }
            }
            flights.append(BombFlight(
                id: bid, ballId: ballId, startX: bx, startY: by,
                vx: bvx, vy: bvy, isHole: isHole, actions: steps
            ))
        }
        onBattleBombsFired?(shooterId, flights)
    }

    private func parseGameOver(_ pkg: inout GSPacketIn) {
        let count = Int(pkg.readInt())
        var didWin = false
        var gainGP = 0
        var gainOffer = 0
        var selfCanTakeOut = 1
        if count > 0 && count <= 16 {
            for _ in 0..<count {
                let lid = Int(pkg.readInt())
                let win = pkg.readBoolean()
                let lv = Int(pkg.readInt())
                let gp = Int(pkg.readInt())
                for _ in 0..<12 { _ = pkg.readInt() }
                let gGP = Int(pkg.readInt())
                for _ in 0..<7 { _ = pkg.readInt() }
                let gOffer = Int(pkg.readInt())
                let canTakeOut = Int(pkg.readInt())
                if livings[lid]?.isSelf == true {
                    didWin = win
                    gainGP = gGP
                    gainOffer = gOffer
                    selfCanTakeOut = canTakeOut
                    selfPlayer.grade = lv
                    selfPlayer.gp = gp
                }
            }
        }
        lastBattleWon = didWin
        let settlement = BattleSettlementState(
            didWin: didWin,
            gainGP: gainGP,
            gainOffer: gainOffer,
            totalCards: 9,
            maxPicks: max(1, selfCanTakeOut),
            isBossStageCard: false,
            hasNextMissionStage: false
        )
        activeSettlement = settlement
        onBattleSettlement?(settlement)
        onBattleGameOver?(didWin, gainGP, gainOffer)
    }
}
