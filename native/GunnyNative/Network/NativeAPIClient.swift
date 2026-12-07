import Foundation

struct AuthLoginResult {
    let username: String
    let tempPassword: String
    let versionBuild: Int32
    let rsaModulus: String
    let rsaExponent: String
    let player: PlayerProfile
}

struct QuestsAPIResponse {
    let quests: [QuestEntry]
    let pvePermission: String
    let fightLabPermission: String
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

    func fetchQuests(endpoint: ServerEndpointConfig, userId: Int, completion: @escaping (QuestsAPIResponse?) -> Void) {
        guard userId > 0,
              let req = makeRequest(endpoint: endpoint, path: "/api/nativeMeta.ashx", query: [
                "action": "quests",
                "userId": String(userId)
              ]) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        session.dataTask(with: req) { data, _, _ in
            guard let data = data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  (json["ok"] as? Bool) == true else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            let pvePerm = json["pvePermission"] as? String ?? ""
            let labPerm = json["fightLabPermission"] as? String ?? ""
            let rawQuests = json["quests"] as? [[String: Any]] ?? []

            let quests: [QuestEntry] = rawQuests.compactMap { q in
                let qid = q["id"] as? Int ?? 0
                guard qid > 0 else { return nil }
                let rawConds = q["conditions"] as? [[String: Any]] ?? []
                let conds: [QuestConditionItem] = rawConds.map { c in
                    QuestConditionItem(
                        id: c["id"] as? Int ?? 0,
                        type: c["type"] as? Int ?? 0,
                        title: c["title"] as? String ?? "",
                        current: c["current"] as? Int ?? 0,
                        target: max(1, c["target"] as? Int ?? 1),
                        isComplete: c["isComplete"] as? Bool ?? false,
                        isOptional: c["isOptional"] as? Bool ?? false
                    )
                }
                let rawRewards = q["itemRewards"] as? [[String: Any]] ?? []
                let rewards: [QuestRewardItem] = rawRewards.map { r in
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
                    repeatFinish: q["repeatFinish"] as? Int ?? 0,
                    randDouble: max(1, q["randDouble"] as? Int ?? 1),
                    isAccepted: q["isAccepted"] as? Bool ?? true,
                    isComplete: q["isComplete"] as? Bool ?? false,
                    canClaim: q["canClaim"] as? Bool ?? false,
                    gp: q["gp"] as? Int ?? 0,
                    gold: q["gold"] as? Int ?? 0,
                    money: q["money"] as? Int ?? 0,
                    giftToken: q["giftToken"] as? Int ?? 0,
                    medal: q["medal"] as? Int ?? 0,
                    offer: q["offer"] as? Int ?? 0,
                    itemRewards: rewards,
                    conditions: conds
                )
            }

            let resp = QuestsAPIResponse(quests: quests, pvePermission: pvePerm, fightLabPermission: labPerm)
            DispatchQueue.main.async { completion(resp) }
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
