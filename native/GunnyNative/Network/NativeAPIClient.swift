import Foundation

struct AuthLoginResult {
    let username: String
    let tempPassword: String
    let versionBuild: Int32
    let rsaModulus: String
    let rsaExponent: String
    let player: PlayerProfile
}

final class NativeAPIClient {
    private let session: URLSession

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.httpAdditionalHeaders = ["Accept-Encoding": "gzip, deflate"]
        self.session = URLSession(configuration: cfg)
    }

    private func makeRequest(endpoint: ServerEndpointConfig, path: String, query: [String: String]) -> URLRequest? {
        guard let url = endpoint.buildURL(path: path, query: query) else { return nil }
        var req = URLRequest(url: url)
        if !endpoint.inviteToken.isEmpty {
            req.setValue(endpoint.inviteToken, forHTTPHeaderField: "X-Gunny-Invite")
        }
        if !endpoint.hostKey.isEmpty {
            req.setValue(endpoint.hostKey, forHTTPHeaderField: "X-Gunny-Host-Key")
        }
        return req
    }

    func authenticate(
        endpoint: ServerEndpointConfig,
        username: String,
        password: String,
        completion: @escaping (Result<AuthLoginResult, Error>) -> Void
    ) {
        guard let req = makeRequest(endpoint: endpoint, path: "/api/nativeMeta.ashx", query: [
            "action": "auth",
            "username": username,
            "password": password
        ]) else {
            completion(.failure(NSError(domain: "GunnyAPI", code: -1, userInfo: [NSLocalizedDescriptionKey: "URL máy chủ không hợp lệ"])))
            return
        }

        session.dataTask(with: req) { data, _, err in
            if let err = err {
                DispatchQueue.main.async { completion(.failure(err)) }
                return
            }
            guard let data = data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "GunnyAPI", code: -2, userInfo: [NSLocalizedDescriptionKey: "Phản hồi máy chủ không đúng định dạng JSON"])))
                }
                return
            }
            let ok = (json["ok"] as? Bool) ?? false
            if !ok {
                let msg = (json["error"] as? String) ?? "Đăng nhập thất bại"
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "GunnyAPI", code: -3, userInfo: [NSLocalizedDescriptionKey: msg])))
                }
                return
            }

            var p = PlayerProfile()
            if let pd = json["player"] as? [String: Any] {
                p.id = pd["id"] as? Int ?? 0
                p.userName = pd["userName"] as? String ?? username
                p.nickName = pd["nickName"] as? String ?? username
                p.sex = pd["sex"] as? Bool ?? true
                p.grade = pd["grade"] as? Int ?? 1
                p.gp = pd["gp"] as? Int ?? 0
                p.gold = pd["gold"] as? Int ?? 0
                p.money = pd["money"] as? Int ?? 0
                p.giftToken = pd["giftToken"] as? Int ?? 0
                p.fightPower = pd["fightPower"] as? Int ?? 0
                p.style = pd["style"] as? String ?? ",,,,,,,,"
                p.colors = pd["colors"] as? String ?? ",,,,,,,,"
                p.skin = pd["skin"] as? String ?? ""
                p.hide = pd["hide"] as? Int ?? 1111111111
                p.nimbus = pd["nimbus"] as? Int ?? 0
                p.winCount = pd["win"] as? Int ?? 0
                p.totalCount = pd["total"] as? Int ?? 0
            }

            let res = AuthLoginResult(
                username: json["username"] as? String ?? username,
                tempPassword: json["tempPassword"] as? String ?? "",
                versionBuild: Int32(json["versionBuild"] as? Int ?? 5498628),
                rsaModulus: json["rsaModulus"] as? String ?? "",
                rsaExponent: json["rsaExponent"] as? String ?? "AQAB",
                player: p
            )
            DispatchQueue.main.async { completion(.success(res)) }
        }.resume()
    }

    func fetchBootstrap(endpoint: ServerEndpointConfig, completion: @escaping ([String: Any]?) -> Void) {
        guard let req = makeRequest(endpoint: endpoint, path: "/api/nativeMeta.ashx", query: ["action": "bootstrap"]) else {
            completion(nil)
            return
        }
        session.dataTask(with: req) { data, _, _ in
            guard let data = data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  (json["ok"] as? Bool) == true else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            DispatchQueue.main.async { completion(json) }
        }.resume()
    }

    func fetchMails(endpoint: ServerEndpointConfig, userId: Int, completion: @escaping ([MailEntry]) -> Void) {
        guard let req = makeRequest(endpoint: endpoint, path: "/api/nativeMeta.ashx", query: [
            "action": "mails",
            "userId": String(userId)
        ]) else {
            completion([])
            return
        }
        session.dataTask(with: req) { data, _, _ in
            guard let data = data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let arr = json["mails"] as? [[String: Any]] else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            let mails = arr.map { d in
                MailEntry(
                    id: d["id"] as? Int ?? 0,
                    sender: d["sender"] as? String ?? "Hệ thống",
                    title: d["title"] as? String ?? "(Không tiêu đề)",
                    content: d["content"] as? String ?? "",
                    sendTime: d["sendTime"] as? String ?? "",
                    isRead: d["isRead"] as? Bool ?? false,
                    gold: d["gold"] as? Int ?? 0,
                    money: d["money"] as? Int ?? 0,
                    giftToken: d["giftToken"] as? Int ?? 0,
                    annexCount: d["annexCount"] as? Int ?? 0,
                    annexSummary: d["annexSummary"] as? String ?? "",
                    hasAttachments: d["hasAttachments"] as? Bool ?? false
                )
            }
            DispatchQueue.main.async { completion(mails) }
        }.resume()
    }

    func callHostCheat(endpoint: ServerEndpointConfig, query: [String: String], completion: @escaping ([String: Any]?) -> Void) {
        guard let req = makeRequest(endpoint: endpoint, path: "/api/hostCheat.ashx", query: query) else {
            completion(nil)
            return
        }
        session.dataTask(with: req) { data, _, _ in
            let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            DispatchQueue.main.async { completion(json) }
        }.resume()
    }

    func fetchAimGuide(endpoint: ServerEndpointConfig, completion: @escaping (AimGuideSolution) -> Void) {
        guard endpoint.isHostAuthorized,
              let req = makeRequest(endpoint: endpoint, path: "/api/nativeMeta.ashx", query: ["action": "guide"]) else {
            completion(AimGuideSolution())
            return
        }
        session.dataTask(with: req) { data, _, _ in
            guard let data = data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let battle = json["battle"] as? [String: Any],
                  (battle["inBattle"] as? Bool) == true,
                  let targets = battle["targets"] as? [[String: Any]],
                  !targets.isEmpty else {
                DispatchQueue.main.async { completion(AimGuideSolution()) }
                return
            }
            let cheats = (json["cheats"] as? [String: Any]) ?? [:]
            if (cheats["aim_guide"] as? Bool) == false {
                DispatchQueue.main.async { completion(AimGuideSolution()) }
                return
            }
            let enemies = targets.filter { ($0["relation"] as? String) != "ally" }
            guard let chosen = enemies.min(by: { ($0["dist"] as? Double ?? 9999) < ($1["dist"] as? Double ?? 9999) }),
                  let guide = chosen["guide"] as? [String: Any],
                  (guide["ok"] as? Bool) == true else {
                DispatchQueue.main.async { completion(AimGuideSolution()) }
                return
            }
            var sol = AimGuideSolution()
            sol.active = true
            sol.power = guide["power"] as? Double ?? 0
            sol.angle = Int((guide["angle"] as? Double ?? 0).rounded())
            sol.direction = (guide["dir"] as? Int ?? 1) < 0 ? -1 : 1
            sol.targetName = chosen["name"] as? String ?? "Mục tiêu"
            sol.targetPos = CGPoint(x: chosen["x"] as? Double ?? 0, y: chosen["y"] as? Double ?? 0)
            sol.wind = battle["wind"] as? Double ?? 0
            sol.clearPath = guide["clear"] as? Bool ?? true
            DispatchQueue.main.async { completion(sol) }
        }.resume()
    }
}
