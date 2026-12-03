import Foundation

struct AuthResult {
    var ok: Bool
    var token: String
    var message: String
}

enum SyncAPI {
    private static func normalize(_ base: String) -> String {
        var value = base.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix("/") { value.removeLast() }
        return value
    }

    private static func str(_ value: Any?) -> String {
        if let text = value as? String { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return ""
    }

    private static func bool(_ value: Any?) -> Bool {
        if let value = value as? Bool { return value }
        if let number = value as? NSNumber { return number.boolValue }
        if let text = value as? String { return text == "true" || text == "1" }
        return false
    }

    private static func postJSON(_ url: URL, body: [String: Any]) async throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: body)
        let (responseData, http) = try await HTTP.data(
            url: url,
            method: "POST",
            headers: ["Content-Type": "application/json; charset=utf-8"],
            body: data
        )
        guard http.statusCode < 500 else { throw HTTPError.status(http.statusCode) }
        if let object = try? JSONSerialization.jsonObject(with: responseData),
           let json = object as? [String: Any] {
            return json
        }
        return [:]
    }

    private static func getJSON(_ url: URL, token: String) async throws -> [String: Any] {
        let (data, http) = try await HTTP.data(
            url: url,
            headers: ["x-app-token": token, "Accept": "application/json"]
        )
        if http.statusCode == 401 { return ["ok": false, "status": 401] }
        if let object = try? JSONSerialization.jsonObject(with: data),
           let json = object as? [String: Any] {
            return json
        }
        return [:]
    }

    // MARK: - App 账号

    static func auth(base: String, username: String, password: String, register: Bool) async -> AuthResult {
        let path = register ? "/api/app/register" : "/api/app/login"
        guard let url = URL(string: normalize(base) + path) else {
            return AuthResult(ok: false, token: "", message: "服务器地址不正确")
        }
        do {
            let json = try await postJSON(url, body: ["username": username, "password": password])
            return AuthResult(
                ok: bool(json["ok"]),
                token: str(json["token"]),
                message: str(json["message"])
            )
        } catch {
            return AuthResult(ok: false, token: "", message: error.localizedDescription)
        }
    }

    static func isSessionInvalid(base: String, token: String) async -> Bool {
        guard !token.isEmpty, let url = URL(string: normalize(base) + "/api/app/me") else { return false }
        do {
            let (_, http) = try await HTTP.data(
                url: url,
                headers: ["x-app-token": token, "Accept": "application/json"]
            )
            return http.statusCode == 401
        } catch {
            return false
        }
    }

    // MARK: - 学习通账号同步

    static func fetchAccounts(base: String, token: String) async -> RemoteAccounts? {
        guard !token.isEmpty, let url = URL(string: normalize(base) + "/api/app/accounts") else { return nil }
        do {
            let json = try await getJSON(url, token: token)
            guard bool(json["ok"]) else { return nil }
            let items = json["accounts"] as? [[String: Any]] ?? []
            let accounts = items.compactMap { item -> CxAccount? in
                let uid = str(item["uid"])
                if uid.isEmpty { return nil }
                return CxAccount(
                    cookie: str(item["cookie"]),
                    uid: uid,
                    fid: str(item["fid"]),
                    name: str(item["name"]),
                    phone: str(item["phone"])
                )
            }
            return RemoteAccounts(accounts: accounts, currentUid: str(json["currentUid"]))
        } catch {
            return nil
        }
    }

    static func pushAccounts(base: String, token: String, accounts: [CxAccount], currentUid: String) async {
        guard !token.isEmpty, !accounts.isEmpty,
              let url = URL(string: normalize(base) + "/api/app/accounts") else { return }
        let items = accounts.map { account -> [String: Any] in
            [
                "uid": account.uid,
                "fid": account.fid,
                "name": account.name,
                "phone": account.phone,
                "cookie": account.cookie,
                "current": account.uid == currentUid,
            ]
        }
        _ = try? await postJSON(url, body: ["token": token, "accounts": items])
    }

    // MARK: - 记录同步

    static func pushRecords(base: String, token: String, records: [SignRecord]) async {
        guard !token.isEmpty, !records.isEmpty,
              let url = URL(string: normalize(base) + "/api/app/records/batch") else { return }
        let items = records.prefix(800).map { record -> [String: Any] in
            [
                "courseName": record.course,
                "activeId": record.activeId,
                "type": record.type,
                "ok": record.ok,
                "message": record.message,
                "signAt": record.at,
            ]
        }
        _ = try? await postJSON(url, body: ["token": token, "records": items])
    }

    static func fetchRecords(base: String, token: String, limit: Int = 300) async -> [SignRecord]? {
        guard !token.isEmpty,
              let url = URL(string: normalize(base) + "/api/app/records?limit=\(limit)") else { return nil }
        do {
            let json = try await getJSON(url, token: token)
            guard bool(json["ok"]) else { return nil }
            let items = json["list"] as? [[String: Any]] ?? []
            return items.map { item in
                var at = parseTime(item["signAt"])
                if at == 0 { at = parseTime(item["receivedAt"]) }
                return SignRecord(
                    course: str(item["courseName"]),
                    activeId: str(item["activeId"]),
                    type: str(item["type"]),
                    ok: bool(item["ok"]),
                    message: str(item["message"]),
                    at: at,
                    uid: "",
                    accountName: {
                        let name = str(item["cxName"])
                        return name.isEmpty ? str(item["username"]) : name
                    }()
                )
            }
        } catch {
            return nil
        }
    }

    private static func parseTime(_ value: Any?) -> Int64 {
        if let number = value as? NSNumber { return number.int64Value }
        if let text = value as? String {
            if let value = Int64(text) { return value }
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: text) {
                return Int64(date.timeIntervalSince1970 * 1000)
            }
            let basic = ISO8601DateFormatter()
            basic.formatOptions = [.withInternetDateTime]
            if let date = basic.date(from: text) {
                return Int64(date.timeIntervalSince1970 * 1000)
            }
        }
        return 0
    }
}
