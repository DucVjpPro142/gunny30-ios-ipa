import UIKit
import SpriteKit

final class AssetManager {
    static let shared = AssetManager()

    private let memImages = NSCache<NSString, UIImage>()
    private var frameSheetCache: [String: [SKTexture]] = [:]
    private let cacheLock = NSLock()
    private let diskDir: URL
    private let urlSession: URLSession

    var endpoint: ServerEndpointConfig?

    private(set) var items: [Int: ItemTemplate] = [:]
    private(set) var maps: [Int: MapMeta] = [:]
    private(set) var orderedPvPMaps: [MapMeta] = []
    private(set) var balls: [Int: BallMeta] = [:]
    private(set) var weaponBalls: [Int: WeaponBallConfig] = [:]
    private(set) var strengthenRocks: [Int: Int] = [:]

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        self.diskDir = base.appendingPathComponent("GunnyNativeAssets", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)

        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        self.urlSession = URLSession(configuration: cfg)
        memImages.countLimit = 450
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
                    type: m["type"] as? Int ?? 3
                )
            }
        }
        self.maps = newMaps
        self.orderedPvPMaps = newMaps.values
            .filter { $0.id >= 1001 && $0.id <= 1400 && ($0.type == 2 || $0.type == 3 || $0.type == 1) }
            .sorted { $0.id < $1.id }

        var newBalls: [Int: BallMeta] = [:]
        if let arr = json["balls"] as? [[String: Any]] {
            for b in arr {
                let id = b["id"] as? Int ?? 0
                guard id > 0 else { continue }
                newBalls[id] = BallMeta(
                    id: id,
                    name: b["name"] as? String ?? "",
                    power: b["power"] as? Double ?? 1.0,
                    radii: b["radii"] as? Int ?? 45,
                    craterId: b["craterId"] as? Int ?? 101,
                    spinV: b["spinV"] as? Int ?? 0,
                    amount: b["amount"] as? Int ?? 1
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
                newItems[id] = ItemTemplate(
                    id: id,
                    name: r[1] as? String ?? "Vật phẩm #\(id)",
                    categoryId: r[2] as? Int ?? 0,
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
                    p8: r[19] as? Int ?? 0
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
        return (
            sFolder,
            picAt(0, def: "default"),
            picAt(1, def: ""),
            picAt(2, def: "default"),
            picAt(3, def: ""),
            picAt(4, def: "default"),
            picAt(5, def: "default"),
            picAt(6, def: "axe"),
            picAt(8, def: "")
        )
    }
}
