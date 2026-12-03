import Foundation

struct ApiBlockedError: LocalizedError {
    let until: Int64
    let message: String
    var errorDescription: String? { message }
}

enum ChaoXingAPI {
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    private static let signURL = "https://mobilelearn.chaoxing.com/pptSign/stuSignajax"

    // MARK: - 基础

    private static func headers(_ cookie: String, form: Bool = false, referer: String = "https://mobilelearn.chaoxing.com/") -> [String: String] {
        var value = [
            "User-Agent": userAgent,
            "Accept": "*/*",
            "Accept-Language": "zh-CN,zh;q=0.9",
            "Cookie": cookie,
            "Referer": referer,
        ]
        if form {
            value["Content-Type"] = "application/x-www-form-urlencoded; charset=UTF-8"
        }
        return value
    }

    private static func text(_ data: Data) -> String {
        String(data: data, encoding: .utf8) ?? ""
    }

    private static func str(_ value: Any?) -> String {
        if let text = value as? String { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return ""
    }

    private static func intValue(_ value: Any?) -> Int {
        if let number = value as? NSNumber { return number.intValue }
        if let text = value as? String { return Int(text) ?? 0 }
        return 0
    }

    static func blockedUntil(from text: String) -> Int64 {
        let pattern = "解除时间\\s*(\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}:\\d{2})"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else { return 0 }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let date = formatter.date(from: String(text[range])) else { return 0 }
        return Int64(date.timeIntervalSince1970 * 1000)
    }

    private static func checkBlocked(_ text: String) throws {
        if text.contains("API_ACCESS_BLOCKED") || text.contains("限制访问") {
            throw ApiBlockedError(until: blockedUntil(from: text), message: messageOf(text))
        }
    }

    private static func messageOf(_ raw: String) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("{"),
           let data = text.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data),
           let json = object as? [String: Any],
           let message = json["errorMsg"] as? String,
           !message.isEmpty {
            return message
        }
        return String(text.prefix(120))
    }

    private static func isSuccess(_ raw: String) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text == "success2" { return false }
        return text.lowercased().contains("success") || text.contains("已签到") || text.contains("签到成功")
    }

    private static func result(_ data: Data) -> SignResult {
        let raw = text(data)
        let ok = isSuccess(raw)
        return SignResult(
            ok: ok,
            message: ok ? raw.trimmingCharacters(in: .whitespacesAndNewlines) : messageOf(raw)
        )
    }

    // MARK: - 课程与活动

    static func courses(cookie: String) async throws -> [CxCourse] {
        guard let url = URL(string: "https://mooc1-api.chaoxing.com/mycourse/backclazzdata?view=json&rss=1") else {
            throw HTTPError.badURL
        }
        let (data, _) = try await HTTP.data(url: url, headers: headers(cookie))
        let body = text(data)
        try checkBlocked(body)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let channels = root["channelList"] as? [[String: Any]] else { return [] }

        var list: [CxCourse] = []
        for channel in channels {
            guard let content = channel["content"] as? [String: Any] else { continue }
            let classId = str(content["id"])
            guard let course = content["course"] as? [String: Any],
                  let items = course["data"] as? [[String: Any]] else { continue }
            for item in items {
                list.append(
                    CxCourse(
                        name: str(item["name"]),
                        courseId: str(item["id"]),
                        classId: classId,
                        teacher: str(item["teacherfactor"])
                    )
                )
            }
        }
        return list
    }

    static func activities(cookie: String, fid: String, course: CxCourse) async throws -> [CxActivity] {
        var components = URLComponents(string: "https://mobilelearn.chaoxing.com/v2/apis/active/student/activelist")!
        components.queryItems = [
            URLQueryItem(name: "fid", value: fid),
            URLQueryItem(name: "courseId", value: course.courseId),
            URLQueryItem(name: "classId", value: course.classId),
        ]
        guard let url = components.url else { throw HTTPError.badURL }
        let (data, _) = try await HTTP.data(url: url, headers: headers(cookie))
        let body = text(data)
        try checkBlocked(body)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dataObject = root["data"] as? [String: Any],
              let items = dataObject["activeList"] as? [[String: Any]] else { return [] }

        return items.map { item in
            CxActivity(
                id: str(item["id"]),
                name: str(item["nameOne"]),
                otherId: str(item["otherId"]),
                status: intValue(item["status"]),
                left: str(item["nameFour"]),
                startTime: Int64(str(item["startTime"])) ?? 0,
                endTime: Int64(str(item["endTime"])) ?? 0
            )
        }
    }

    static func activeDetail(cookie: String, activeId: String) async -> ActiveDetail? {
        var components = URLComponents(string: "https://mobilelearn.chaoxing.com/v2/apis/active/getPPTActiveInfo")!
        components.queryItems = [URLQueryItem(name: "activeId", value: activeId)]
        guard let url = components.url else { return nil }
        do {
            let (data, _) = try await HTTP.data(url: url, headers: headers(cookie))
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let info = root["data"] as? [String: Any] else { return nil }
            return ActiveDetail(
                ifopenAddress: intValue(info["ifopenAddress"]) == 1,
                locationText: str(info["locationText"])
            )
        } catch {
            return nil
        }
    }

    // MARK: - 学习通资料

    static func fetchProfile(cookie: String) async -> (name: String, phone: String) {
        guard let url = URL(string: "https://passport2.chaoxing.com/mooc/accountManage") else {
            return (name: "", phone: "")
        }
        do {
            let (data, _) = try await HTTP.data(url: url, headers: headers(cookie, referer: "https://passport2.chaoxing.com/"))
            let html = text(data)
            let namePattern = "<p class=\"fr colorBlue\">\\s*([^<]+?)\\s*</p>\\s*姓名"
            let certPattern = ">\\s*([^<>（）]{2,20})（已认证）"
            var name = firstMatch(namePattern, in: html)
            if name.isEmpty { name = firstMatch(certPattern, in: html) }
            let phone = firstMatch("<i class=\"arrowRight fr\"></i>\\s*([0-9*]{5,})\\s*</p>\\s*手机号", in: html)
            return (name: name, phone: phone)
        } catch {
            return (name: "", phone: "")
        }
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else {
            return ""
        }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: text) else { return "" }
        return String(text[valueRange]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - 签到

    private static func locationJSON(_ location: SignLocation, mock: Bool) -> String {
        let latitude = (location.latitude * 1_000_000).rounded() / 1_000_000
        let longitude = (location.longitude * 1_000_000).rounded() / 1_000_000
        var dict: [String: Any] = [
            "result": 1,
            "latitude": latitude,
            "longitude": longitude,
            "address": location.address,
        ]
        if mock {
            dict["mockData"] = "{\"strategy\":0,\"probability\":-1}"
        }
        guard let data = try? JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys]) else {
            return "{}"
        }
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    private static func coordinateText(_ value: Double) -> String {
        String(format: "%.6f", value)
    }

    static func sign(
        account: CxAccount,
        activeId: String,
        enc: String?,
        courseId: String,
        location: SignLocation?
    ) async -> SignResult {
        let isQR = !(enc ?? "").isEmpty
        let hasLocation = location != nil
        var params: [String: String] = [
            "activeId": activeId,
            "uid": account.uid,
            "name": account.name,
            "fid": account.fid,
            "appType": "15",
            "clientip": "",
            "latitude": isQR ? "-1" : (location.map { coordinateText($0.latitude) } ?? "-1"),
            "longitude": isQR ? "-1" : (location.map { coordinateText($0.longitude) } ?? "-1"),
            "deviceCode": LocalStore.deviceCode(for: account.uid),
            "vpProbability": "-1",
            "vpStrategy": "",
        ]
        if !courseId.isEmpty { params["courseId"] = courseId }
        if isQR {
            params["enc"] = enc ?? ""
            params["useragent"] = ""
        }
        if let location {
            let json = locationJSON(location, mock: false)
            let resultJSON = locationJSON(location, mock: true)
            if isQR {
                params["location"] = json
            } else {
                params["address"] = location.address
                params["ifTiJiao"] = "1"
            }
            params["locationResult"] = resultJSON
            params["validate"] = ""
        }

        do {
            if hasLocation {
                guard let url = URL(string: signURL) else { throw HTTPError.badURL }
                let (data, _) = try await HTTP.data(
                    url: url,
                    method: "POST",
                    headers: headers(account.cookie, form: true),
                    body: HTTP.formBody(params)
                )
                return result(data)
            } else {
                guard let url = URL(string: signURL + "?" + HTTP.query(params)) else { throw HTTPError.badURL }
                let (data, _) = try await HTTP.data(url: url, headers: headers(account.cookie))
                return result(data)
            }
        } catch {
            return SignResult(ok: false, message: error.localizedDescription)
        }
    }

    static func checkGesture(cookie: String, activeId: String, signCode: String) async -> GestureCheck {
        var components = URLComponents(string: "https://mobilelearn.chaoxing.com/widget/sign/pcStuSignController/checkSignCode")!
        components.queryItems = [
            URLQueryItem(name: "activeId", value: activeId),
            URLQueryItem(name: "signCode", value: signCode),
        ]
        guard let url = components.url else { return GestureCheck(ok: false, message: "") }
        do {
            let (data, _) = try await HTTP.data(url: url, headers: headers(cookie))
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return GestureCheck(ok: false, message: "")
            }
            return GestureCheck(
                ok: intValue(json["result"]) == 1,
                message: str(json["errorMsg"])
            )
        } catch {
            return GestureCheck(ok: false, message: error.localizedDescription)
        }
    }

    static func signGesture(
        account: CxAccount,
        activeId: String,
        courseId: String,
        signCode: String,
        location: SignLocation?
    ) async -> SignResult {
        var params: [String: String] = [
            "activeId": activeId,
            "courseId": courseId,
            "uid": account.uid,
            "clientip": "",
            "latitude": location.map { coordinateText($0.latitude) } ?? "-1",
            "longitude": location.map { coordinateText($0.longitude) } ?? "-1",
            "appType": "15",
            "fid": account.fid,
            "name": account.name,
            "signCode": signCode,
            "deviceCode": LocalStore.deviceCode(for: account.uid),
            "vpProbability": "-1",
            "vpStrategy": "",
        ]
        if let location {
            params["location"] = locationJSON(location, mock: false)
            params["locationResult"] = locationJSON(location, mock: true)
            params["validate"] = ""
        }
        do {
            guard let url = URL(string: signURL) else { throw HTTPError.badURL }
            let (data, _) = try await HTTP.data(
                url: url,
                method: "POST",
                headers: headers(account.cookie, form: true),
                body: HTTP.formBody(params)
            )
            return result(data)
        } catch {
            return SignResult(ok: false, message: error.localizedDescription)
        }
    }
}
