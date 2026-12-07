import Foundation
import AVFoundation

final class GunnySoundManager {
    static let shared = GunnySoundManager()

    private static let musicEnabledKey = "gunny_music_enabled"
    private static let sfxEnabledKey = "gunny_sfx_enabled"
    private static let battleTrackIds = ["1002", "1032", "1037", "1071", "1072", "1120", "1161"]
    private static let defaultBgmVolume: Float = 0.55
    private static let duckedBgmVolume: Float = 0.12

    private let audioQueue = DispatchQueue(label: "com.gunny.soundmanager.audio", qos: .userInitiated)
    private let stateLock = NSLock()

    private var bgmPlayer: AVAudioPlayer?
    private var activeBgmId: String?
    private var desiredBgmId: String?
    private var isBgmActive: Bool = true
    private var isBgmDucked: Bool = false
    private var duckGeneration: Int = 0

    private var sfxPools: [String: [AVAudioPlayer]] = [:]
    private var chargeLoopPlayer: AVAudioPlayer?
    private var isChargeLoopWanted: Bool = false

    private var lastAngleTickTime: CFAbsoluteTime = 0
    private var lastFootstepTime: CFAbsoluteTime = 0

    private init() {}

    var isMusicEnabled: Bool {
        get {
            let ud = UserDefaults.standard
            return ud.object(forKey: Self.musicEnabledKey) == nil ? true : ud.bool(forKey: Self.musicEnabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.musicEnabledKey)
            if newValue {
                resumeDesiredBgmIfNeeded()
            } else {
                audioQueue.async { [weak self] in
                    self?.stopBgmPlayerOnly()
                }
            }
        }
    }

    var isSfxEnabled: Bool {
        get {
            let ud = UserDefaults.standard
            return ud.object(forKey: Self.sfxEnabledKey) == nil ? true : ud.bool(forKey: Self.sfxEnabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.sfxEnabledKey)
            if !newValue {
                audioQueue.async { [weak self] in
                    self?.stopAllSfxPlayers()
                }
            }
        }
    }

    var isAllMuted: Bool {
        !isMusicEnabled && !isSfxEnabled
    }

    @discardableResult
    func toggleMuteAll() -> Bool {
        let newEnabled = isAllMuted
        UserDefaults.standard.set(newEnabled, forKey: Self.musicEnabledKey)
        UserDefaults.standard.set(newEnabled, forKey: Self.sfxEnabledKey)
        if newEnabled {
            resumeDesiredBgmIfNeeded()
        } else {
            audioQueue.async { [weak self] in
                self?.stopBgmPlayerOnly()
                self?.stopAllSfxPlayers()
            }
        }
        return newEnabled
    }

    func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    // MARK: - Background Music

    func playHallMusic() {
        playBgm(trackId: "062")
    }

    func playRoomMusic() {
        playBgm(trackId: "065")
    }

    func playBattleMusic(trackId: String? = nil) {
        let chosen: String
        if let raw = trackId {
            let clean = normalizeSoundId(raw)
            chosen = clean.isEmpty ? (Self.battleTrackIds.randomElement() ?? "1002") : clean
        } else {
            chosen = Self.battleTrackIds.randomElement() ?? "1002"
        }
        playBgm(trackId: chosen)
    }

    func stopMusic() {
        stateLock.lock()
        desiredBgmId = nil
        stateLock.unlock()

        audioQueue.async { [weak self] in
            self?.stopBgmPlayerOnly()
        }
    }

    func setBgmActive(_ active: Bool) {
        stateLock.lock()
        isBgmActive = active
        let pendingId = desiredBgmId
        stateLock.unlock()

        if !active {
            audioQueue.async { [weak self] in
                self?.bgmPlayer?.pause()
            }
        } else {
            audioQueue.async { [weak self] in
                guard let self = self, self.isMusicEnabled else { return }
                if let player = self.bgmPlayer, !player.isPlaying, self.activeBgmId != nil {
                    player.volume = self.currentBgmVolume()
                    player.play()
                } else if self.bgmPlayer == nil, let id = pendingId {
                    self.startBgmOnAudioQueue(trackId: id)
                }
            }
        }
    }

    private func playBgm(trackId: String) {
        let cleanId = normalizeSoundId(trackId)
        guard !cleanId.isEmpty else { return }

        stateLock.lock()
        let prevDesired = desiredBgmId
        desiredBgmId = cleanId
        let musicOn = isMusicEnabled
        let bgmActive = isBgmActive
        stateLock.unlock()

        audioQueue.async { [weak self] in
            guard let self = self else { return }
            if (self.activeBgmId == cleanId || prevDesired == cleanId), let player = self.bgmPlayer {
                if player.isPlaying {
                    return
                }
                if musicOn && bgmActive {
                    player.volume = self.currentBgmVolume()
                    player.play()
                    return
                }
            }
            guard musicOn && bgmActive else { return }
            self.startBgmOnAudioQueue(trackId: cleanId)
        }
    }

    private func resumeDesiredBgmIfNeeded() {
        stateLock.lock()
        let pendingId = desiredBgmId
        let bgmActive = isBgmActive
        stateLock.unlock()

        guard bgmActive, let id = pendingId else { return }
        audioQueue.async { [weak self] in
            guard let self = self, self.isMusicEnabled else { return }
            if let player = self.bgmPlayer, self.activeBgmId == id {
                if !player.isPlaying {
                    player.volume = self.currentBgmVolume()
                    player.play()
                }
            } else {
                self.startBgmOnAudioQueue(trackId: id)
            }
        }
    }

    private func startBgmOnAudioQueue(trackId cleanId: String) {
        if PakArchive.shared.isLoaded,
           let bgmData = PakArchive.shared.data(for: "resource/native_v1/bgm/\(cleanId).m4a") {
            startBgmPlayer(data: bgmData, trackId: cleanId)
            return
        }

        if let bundled = AssetManager.shared.bundledAudioURL(subDir: "bgm", id: cleanId) {
            startBgmPlayer(url: bundled, trackId: cleanId)
            return
        }

        var resolvedImmediately = false
        AssetManager.shared.loadRemoteAudioURL(subDir: "bgm", id: cleanId) { [weak self] remoteURL in
            guard let self = self else { return }
            resolvedImmediately = true
            guard let remoteURL = remoteURL else { return }
            self.audioQueue.async {
                self.stateLock.lock()
                let stillDesired = (self.desiredBgmId == cleanId) && self.isBgmActive
                self.stateLock.unlock()
                guard stillDesired, self.isMusicEnabled else { return }
                if self.activeBgmId == cleanId, self.bgmPlayer?.isPlaying == true {
                    return
                }
                self.startBgmPlayer(url: remoteURL, trackId: cleanId)
            }
        }

        if !resolvedImmediately {
            let fallbackId = Self.battleTrackIds.randomElement() ?? "1002"
            if let fallbackURL = AssetManager.shared.bundledAudioURL(subDir: "bgm", id: fallbackId) {
                startBgmPlayer(url: fallbackURL, trackId: fallbackId)
            }
        }
    }

    private func startBgmPlayer(data: Data, trackId: String) {
        if activeBgmId == trackId, let existing = bgmPlayer, existing.isPlaying {
            return
        }
        bgmPlayer?.stop()
        do {
            let player = try AVAudioPlayer(data: data, fileTypeHint: AVFileType.m4a.rawValue)
            player.numberOfLoops = -1
            player.volume = currentBgmVolume()
            player.prepareToPlay()
            player.play()
            bgmPlayer = player
            activeBgmId = trackId
        } catch {
            bgmPlayer = nil
            activeBgmId = nil
        }
    }

    private func startBgmPlayer(url: URL, trackId: String) {
        if activeBgmId == trackId, let existing = bgmPlayer, existing.isPlaying {
            return
        }
        bgmPlayer?.stop()
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = currentBgmVolume()
            player.prepareToPlay()
            player.play()
            bgmPlayer = player
            activeBgmId = trackId
        } catch {
            bgmPlayer = nil
            activeBgmId = nil
        }
    }

    private func stopBgmPlayerOnly() {
        bgmPlayer?.stop()
        bgmPlayer = nil
        activeBgmId = nil
    }

    private func currentBgmVolume() -> Float {
        stateLock.lock()
        let ducked = isBgmDucked
        stateLock.unlock()
        return ducked ? Self.duckedBgmVolume : Self.defaultBgmVolume
    }

    private func duckBgm(for seconds: TimeInterval) {
        stateLock.lock()
        isBgmDucked = true
        duckGeneration += 1
        let gen = duckGeneration
        stateLock.unlock()

        audioQueue.async { [weak self] in
            self?.bgmPlayer?.volume = Self.duckedBgmVolume
        }

        audioQueue.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self = self else { return }
            self.stateLock.lock()
            let stillValid = (self.duckGeneration == gen)
            if stillValid {
                self.isBgmDucked = false
            }
            self.stateLock.unlock()

            if stillValid {
                self.bgmPlayer?.volume = Self.defaultBgmVolume
            }
        }
    }

    // MARK: - Sound Effects

    func play(id: String) {
        let cleanId = normalizeSoundId(id)
        guard !cleanId.isEmpty, isSfxEnabled else { return }

        if PakArchive.shared.isLoaded,
           let sfxData = PakArchive.shared.data(for: "resource/native_v1/sfx/\(cleanId).m4a") {
            audioQueue.async { [weak self] in
                self?.playSfxData(sfxData, id: cleanId)
            }
            return
        }

        if let bundled = AssetManager.shared.bundledAudioURL(subDir: "sfx", id: cleanId) {
            audioQueue.async { [weak self] in
                self?.playSfxURL(bundled, id: cleanId)
            }
            return
        }

        AssetManager.shared.loadRemoteAudioURL(subDir: "sfx", id: cleanId) { [weak self] remoteURL in
            guard let self = self, let remoteURL = remoteURL, self.isSfxEnabled else { return }
            self.audioQueue.async {
                self.playSfxURL(remoteURL, id: cleanId)
            }
        }
    }

    private func playSfxData(_ data: Data, id: String) {
        guard isSfxEnabled else { return }
        var pool = sfxPools[id] ?? []
        if let idleIndex = pool.firstIndex(where: { !$0.isPlaying }) {
            let player = pool[idleIndex]
            player.currentTime = 0
            player.numberOfLoops = 0
            player.volume = 1.0
            player.play()
            return
        }
        if pool.count < 4 {
            if let player = try? AVAudioPlayer(data: data, fileTypeHint: AVFileType.m4a.rawValue) {
                player.numberOfLoops = 0
                player.volume = 1.0
                player.prepareToPlay()
                player.play()
                pool.append(player)
                sfxPools[id] = pool
            }
            return
        }
        let recycled = pool.removeFirst()
        recycled.stop()
        recycled.currentTime = 0
        recycled.numberOfLoops = 0
        recycled.volume = 1.0
        recycled.play()
        pool.append(recycled)
        sfxPools[id] = pool
    }

    private func playSfxURL(_ url: URL, id: String) {
        guard isSfxEnabled else { return }
        var pool = sfxPools[id] ?? []

        if let idleIndex = pool.firstIndex(where: { !$0.isPlaying }) {
            let player = pool[idleIndex]
            player.currentTime = 0
            player.numberOfLoops = 0
            player.volume = 1.0
            player.play()
            return
        }

        if pool.count < 4 {
            if let player = try? AVAudioPlayer(contentsOf: url) {
                player.numberOfLoops = 0
                player.volume = 1.0
                player.prepareToPlay()
                player.play()
                pool.append(player)
                sfxPools[id] = pool
            }
            return
        }

        // Pool full (4 active): recycle oldest player to keep up to 4 concurrent instances
        let recycled = pool.removeFirst()
        recycled.stop()
        recycled.currentTime = 0
        recycled.numberOfLoops = 0
        recycled.volume = 1.0
        recycled.play()
        pool.append(recycled)
        sfxPools[id] = pool
    }

    private func stopAllSfxPlayers() {
        stateLock.lock()
        isChargeLoopWanted = false
        stateLock.unlock()
        chargeLoopPlayer?.stop()
        chargeLoopPlayer = nil
        for (_, players) in sfxPools {
            for p in players {
                p.stop()
            }
        }
    }

    // MARK: - Semantic SFX Helpers

    func playButtonClick() {
        play(id: "008")
    }

    func playBackClick() {
        play(id: "015")
    }

    func playToolbarClick() {
        play(id: "003")
    }

    func playAngleTick() {
        guard shouldTrigger(&lastAngleTickTime, minInterval: 0.045) else { return }
        play(id: "006")
    }

    func startPowerChargeLoop() {
        guard isSfxEnabled else { return }
        stateLock.lock()
        isChargeLoopWanted = true
        stateLock.unlock()

        let startLoopWithURL: (URL) -> Void = { [weak self] url in
            guard let self = self, self.isSfxEnabled else { return }
            self.audioQueue.async {
                self.stateLock.lock()
                let wanted = self.isChargeLoopWanted
                self.stateLock.unlock()
                guard wanted else { return }
                if let existing = self.chargeLoopPlayer, existing.isPlaying {
                    return
                }
                if let player = try? AVAudioPlayer(contentsOf: url) {
                    player.numberOfLoops = -1
                    player.volume = 0.85
                    player.prepareToPlay()
                    player.play()
                    self.chargeLoopPlayer = player
                }
            }
        }

        if PakArchive.shared.isLoaded,
           let loopData = PakArchive.shared.data(for: "resource/native_v1/sfx/020.m4a") {
            audioQueue.async { [weak self] in
                guard let self = self, self.isSfxEnabled else { return }
                self.stateLock.lock()
                let wanted = self.isChargeLoopWanted
                self.stateLock.unlock()
                guard wanted else { return }
                if let existing = self.chargeLoopPlayer, existing.isPlaying { return }
                if let player = try? AVAudioPlayer(data: loopData, fileTypeHint: AVFileType.m4a.rawValue) {
                    player.numberOfLoops = -1
                    player.volume = 0.85
                    player.prepareToPlay()
                    player.play()
                    self.chargeLoopPlayer = player
                }
            }
            return
        }

        if let bundled = AssetManager.shared.bundledAudioURL(subDir: "sfx", id: "020") {
            startLoopWithURL(bundled)
        } else {
            AssetManager.shared.loadRemoteAudioURL(subDir: "sfx", id: "020") { url in
                if let url = url { startLoopWithURL(url) }
            }
        }
    }

    func stopPowerChargeLoop() {
        stateLock.lock()
        isChargeLoopWanted = false
        stateLock.unlock()
        audioQueue.async { [weak self] in
            self?.chargeLoopPlayer?.stop()
            self?.chargeLoopPlayer = nil
        }
    }

    func playFireRelease() {
        play(id: "019")
    }

    func playTurnStart(isSelf: Bool) {
        play(id: isSelf ? "016" : "038")
    }

    func playCountdownTick(urgent: Bool) {
        play(id: urgent ? "067" : "014")
    }

    func playPropUse() {
        play(id: "039")
    }

    func playPowCutIn() {
        play(id: "097")
    }

    func playFootstep() {
        guard shouldTrigger(&lastFootstepTime, minInterval: 0.18) else { return }
        play(id: "044")
    }

    func playHeavyFall() {
        play(id: "078")
    }

    func playDeath() {
        play(id: "042")
    }

    func playGameOverSlam() {
        play(id: "040")
    }

    func playVictoryFanfare() {
        duckBgm(for: 4.5)
        play(id: "063")
    }

    func playDefeatJingle() {
        duckBgm(for: 4.5)
        play(id: "064")
    }

    func playCardFlip() {
        play(id: "048")
    }

    func playBossSpeechTick() {
        play(id: "120")
    }

    // MARK: - Helpers

    private func shouldTrigger(_ lastTime: inout CFAbsoluteTime, minInterval: CFAbsoluteTime) -> Bool {
        let now = CFAbsoluteTimeGetCurrent()
        stateLock.lock()
        defer { stateLock.unlock() }
        if now - lastTime < minInterval {
            return false
        }
        lastTime = now
        return true
    }

    private func normalizeSoundId(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }
        for ext in [".m4a", ".mp3", ".wav", ".aac"] {
            if s.lowercased().hasSuffix(ext) {
                s = String(s.dropLast(ext.count))
                break
            }
        }
        if s.lowercased().hasPrefix("sound") {
            s = String(s.dropFirst(5))
        }
        return s
    }
}
