import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    private final class Builder {
        let course: CxCourse
        let activity: CxActivity
        var states: [AccountState] = []
        var needLocation: Bool

        init(course: CxCourse, activity: CxActivity) {
            self.course = course
            self.activity = activity
            self.needLocation = activity.otherId == "4"
        }
    }

    @Published var loggedIn: Bool
    @Published var appUser: String
    @Published var accounts: [CxAccount]
    @Published var items: [ActivityItem] = []
    @Published var courses: [CxCourse] = []
    @Published var records: [SignRecord]
    @Published var cloudCount: Int = 0
    @Published var cloudFailed: Bool = false
    @Published var message: String = ""
    @Published var loading: Bool = false
    @Published var autoSign: Bool
    @Published var toast: String?
    @Published var toastIsError: Bool = false

    let serverURL = LocalStore.serverURL

    init() {
        let token = LocalStore.appToken
        self.loggedIn = !token.isEmpty
        self.appUser = LocalStore.appUser
        self.accounts = LocalStore.accounts
        self.records = LocalStore.records
        self.autoSign = LocalStore.autoSign
    }

    var token: String { LocalStore.appToken }

    var currentAccount: CxAccount? {
        let list = accounts
        if list.isEmpty { return nil }
        return list.first(where: { $0.uid == LocalStore.currentUid }) ?? list.first
    }

    // MARK: - 登录

    func login(username: String, password: String, register: Bool) async -> String? {
        let result = await SyncAPI.auth(
            base: serverURL,
            username: username,
            password: password,
            register: register
        )
        guard result.ok, !result.token.isEmpty else {
            return result.message.isEmpty ? "登录失败" : result.message
        }
        LocalStore.appToken = result.token
        LocalStore.appUser = username
        appUser = username
        loggedIn = true

        if LocalStore.accounts.isEmpty {
            if let remote = await SyncAPI.fetchAccounts(base: serverURL, token: result.token),
               !remote.accounts.isEmpty {
                LocalStore.replaceAccounts(remote.accounts, currentUid: remote.currentUid)
            }
        } else {
            await syncAccounts()
        }
        accounts = LocalStore.accounts
        await pushRecords()
        return nil
    }

    func logout() {
        LocalStore.clearSession()
        loggedIn = false
        appUser = ""
        items = []
        courses = []
        message = ""
        cloudCount = 0
        cloudFailed = false
    }

    func validateSession() async {
        guard !token.isEmpty else { return }
        if await SyncAPI.isSessionInvalid(base: serverURL, token: token) {
            LocalStore.clearSession()
            loggedIn = false
            appUser = ""
            showToast("App 登录已失效，请重新登录", error: true)
        }
    }

    // MARK: - 学习通账号

    func addAccount(_ account: CxAccount) {
        LocalStore.saveAccount(account)
        accounts = LocalStore.accounts
        Task {
            let profile = await ChaoXingAPI.fetchProfile(cookie: account.cookie)
            if !profile.name.isEmpty || !profile.phone.isEmpty {
                var value = account
                if value.name.isEmpty { value.name = profile.name }
                if value.phone.isEmpty { value.phone = profile.phone }
                LocalStore.saveAccount(value, makeCurrent: false)
                accounts = LocalStore.accounts
            }
            await syncAccounts()
        }
    }

    func switchAccount(_ uid: String) {
        LocalStore.switchAccount(uid)
        accounts = LocalStore.accounts
        Task { await syncAccounts() }
    }

    func removeAccount(_ uid: String) {
        LocalStore.removeAccount(uid)
        accounts = LocalStore.accounts
        Task { await syncAccounts() }
    }

    private func syncProfiles() async {
        var list = LocalStore.accounts
        for index in list.indices {
            if !list[index].name.isEmpty && !list[index].phone.isEmpty { continue }
            let profile = await ChaoXingAPI.fetchProfile(cookie: list[index].cookie)
            guard !profile.name.isEmpty || !profile.phone.isEmpty else { continue }
            if list[index].name.isEmpty { list[index].name = profile.name }
            if list[index].phone.isEmpty { list[index].phone = profile.phone }
            LocalStore.saveAccount(list[index], makeCurrent: false)
        }
        accounts = LocalStore.accounts
    }

    func syncAccounts() async {
        let list = LocalStore.accounts
        guard !list.isEmpty, !token.isEmpty else { return }
        await SyncAPI.pushAccounts(
            base: serverURL,
            token: token,
            accounts: list,
            currentUid: LocalStore.currentUid
        )
    }

    func pushRecords() async {
        guard !token.isEmpty else { return }
        await SyncAPI.pushRecords(base: serverURL, token: token, records: LocalStore.records)
    }

    // MARK: - 刷新

    func refresh() async {
        guard !token.isEmpty else {
            message = "请先登录 App 账号"
            return
        }
        guard !loading else { return }
        loading = true
        message = "正在同步签到状态…"
        defer { loading = false }

        await syncProfiles()
        let list = LocalStore.accounts
        guard !list.isEmpty else {
            items = []
            courses = []
            message = "还没有绑定学习通账号"
            return
        }

        let now = Int64(Date().timeIntervalSince1970 * 1000)
        var builders: [String: Builder] = [:]
        var courseMap: [String: CxCourse] = [:]
        var blockedNotes: [String] = []
        var failed = 0

        for account in list {
            let until = LocalStore.blockedUntil(uid: account.uid)
            if until > now {
                blockedNotes.append(blockNote(account.label, until))
                continue
            }

            do {
                let courseList = try await ChaoXingAPI.courses(cookie: account.cookie)
                for course in courseList {
                    courseMap[course.id] = course
                    do {
                        let activities = try await ChaoXingAPI.activities(
                            cookie: account.cookie,
                            fid: account.fid,
                            course: course
                        )
                        for activity in activities {
                            let signedAt = LocalStore.signedAt(uid: account.uid, activeId: activity.id)
                            let done = signedAt > 0 || LocalStore.isSigned(uid: account.uid, activeId: activity.id)
                            let expired = !done && (activity.status == 2 || (activity.endAt > 0 && activity.endAt < now))
                            let state: SignState = done ? .done : (expired ? .expired : .pending)
                            let builder = builders[activity.id] ?? Builder(course: course, activity: activity)
                            builder.states.append(
                                AccountState(account: account, state: state, signedAt: signedAt)
                            )
                            builders[activity.id] = builder
                        }
                    } catch let error as ApiBlockedError {
                        LocalStore.setBlockedUntil(uid: account.uid, until: error.until)
                        blockedNotes.append(blockNote(account.label, error.until))
                        break
                    } catch {
                        failed += 1
                    }
                }
            } catch let error as ApiBlockedError {
                LocalStore.setBlockedUntil(uid: account.uid, until: error.until)
                blockedNotes.append(blockNote(account.label, error.until))
                continue
            } catch {
                failed += 1
            }
        }

        // 组合签到：二维码/手势活动需要查详情
        for builder in builders.values {
            guard builder.activity.otherId == "2" || builder.activity.otherId == "3" else { continue }
            guard builder.states.contains(where: { $0.state == .pending }) else { continue }
            guard let cookie = builder.states.first?.account.cookie else { continue }
            if let detail = await ChaoXingAPI.activeDetail(cookie: cookie, activeId: builder.activity.id),
               detail.ifopenAddress {
                builder.needLocation = true
            }
        }

        items = builders.values.map { builder in
            ActivityItem(
                course: builder.course,
                activity: builder.activity,
                states: builder.states,
                needLocation: builder.needLocation
            )
        }.sorted { left, right in
            if left.state.rawValue != right.state.rawValue {
                return left.state.rawValue < right.state.rawValue
            }
            return left.activity.startAt > right.activity.startAt
        }

        courses = Array(courseMap.values)
        let pending = items.filter { $0.pending }.count
        let pendingAccounts = items.reduce(0) { $0 + $1.pendingStates.count }
        let blockText = Array(Set(blockedNotes)).joined(separator: "；")

        if blockText.isEmpty {
            if items.isEmpty {
                message = "当前没有签到活动"
            } else if pending > 0 {
                message = "发现 \(pending) 个待签到 · \(pendingAccounts) 个账号待处理"
            } else if failed > 0 {
                message = "同步完成，\(failed) 次请求失败"
            } else {
                message = "当前没有待签到"
            }
        } else if items.isEmpty {
            message = "学习通限制访问：\(blockText)"
        } else if pending > 0 {
            message = "发现 \(pending) 个待签到 · \(pendingAccounts) 个账号待处理；\(blockText)"
        } else {
            message = "当前没有待签到；\(blockText)"
        }

        // 刷新时自动签到：只处理普通签到，且只对卡片上待签的账号
        if LocalStore.autoSign {
            var autoCount = 0
            for item in items where item.pending && item.activity.otherId == "0" {
                for account in accountsForSign(item) {
                    let result = await ChaoXingAPI.sign(
                        account: account,
                        activeId: item.activity.id,
                        enc: nil,
                        courseId: item.course.courseId,
                        location: nil
                    )
                    handleResult(item, account, result)
                    if result.ok { autoCount += 1 }
                }
            }
            if autoCount > 0 {
                await pushRecords()
                showToast("已自动签到 \(autoCount) 个普通签到")
            }
        }

        await syncAccounts()
        await pushRecords()
    }

    private func blockNote(_ label: String, _ until: Int64) -> String {
        guard until > 0 else { return "\(label) 被限制访问" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return "\(label) 限制至 \(formatter.string(from: Date(timeIntervalSince1970: Double(until) / 1000)))"
    }

    // MARK: - 签到

    func accountsForSign(_ item: ActivityItem) -> [CxAccount] {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        return item.pendingAccounts.filter { LocalStore.blockedUntil(uid: $0.uid) <= now }
    }

    func signNormal(_ item: ActivityItem) async {
        let targets = accountsForSign(item)
        guard !targets.isEmpty else {
            showToast(emptyTargetMessage(item), error: true)
            return
        }
        var success = 0
        var fails: [String] = []
        for account in targets {
            let result = await ChaoXingAPI.sign(
                account: account,
                activeId: item.activity.id,
                enc: nil,
                courseId: item.course.courseId,
                location: nil
            )
            handleResult(item, account, result)
            if result.ok { success += 1 } else { fails.append(failText(account, result)) }
        }
        await pushRecords()
        showToast(summary(total: targets.count, success: success, fails: fails), error: !fails.isEmpty)
    }

    func signLocation(_ item: ActivityItem, location: SignLocation) async {
        let targets = accountsForSign(item)
        guard !targets.isEmpty else {
            showToast(emptyTargetMessage(item), error: true)
            return
        }
        var success = 0
        var fails: [String] = []
        for account in targets {
            let result = await ChaoXingAPI.sign(
                account: account,
                activeId: item.activity.id,
                enc: nil,
                courseId: item.course.courseId,
                location: location
            )
            handleResult(item, account, result)
            if result.ok { success += 1 } else { fails.append(failText(account, result)) }
        }
        await pushRecords()
        showToast(summary(total: targets.count, success: success, fails: fails), error: !fails.isEmpty)
    }

    func signQRCodes(activeId: String, enc: String) async {
        guard !activeId.isEmpty else {
            showToast("没有识别出活动 ID", error: true)
            return
        }
        let item = items.first(where: { $0.activity.id == activeId })
        var targets = item.map { accountsForSign($0) } ?? []
        let courseId = item?.course.courseId ?? ""
        var needLocation = item?.needLocation ?? false

        if item == nil {
            let now = Int64(Date().timeIntervalSince1970 * 1000)
            targets = LocalStore.accounts.filter { LocalStore.blockedUntil(uid: $0.uid) <= now }
            if let cookie = targets.first?.cookie,
               let detail = await ChaoXingAPI.activeDetail(cookie: cookie, activeId: activeId) {
                needLocation = detail.ifopenAddress
            }
        }

        guard !targets.isEmpty else {
            showToast(item == nil ? "没有可用账号" : "该活动所有账号都已签到", error: true)
            return
        }

        var location: SignLocation?
        if needLocation {
            location = await resolveLocation()
            guard location != nil else {
                showToast("这是二维码+位置签到，请允许定位或先设置签到位置", error: true)
                return
            }
        }

        var success = 0
        var fails: [String] = []
        for account in targets {
            let result = await ChaoXingAPI.sign(
                account: account,
                activeId: activeId,
                enc: enc,
                courseId: courseId,
                location: needLocation ? location : nil
            )
            if let item {
                handleResult(item, account, result)
            } else {
                saveStandaloneResult(
                    courseName: "扫码签到",
                    activeId: activeId,
                    type: "二维码签到",
                    account: account,
                    result: result
                )
            }
            if result.ok { success += 1 } else { fails.append(failText(account, result)) }
        }
        await pushRecords()
        showToast(summary(total: targets.count, success: success, fails: fails), error: !fails.isEmpty)
    }

    @discardableResult
    func signGesture(_ item: ActivityItem, signCode: String) async -> Bool {
        let targets = accountsForSign(item)
        guard !targets.isEmpty else {
            showToast(emptyTargetMessage(item), error: true)
            return false
        }
        var location: SignLocation?
        if item.needLocation {
            location = await resolveLocation()
            guard location != nil else {
                showToast("这是手势+位置签到，请允许定位或先设置签到位置", error: true)
                return false
            }
        }

        var success = 0
        var fails: [String] = []
        for account in targets {
            let result = await ChaoXingAPI.signGesture(
                account: account,
                activeId: item.activity.id,
                courseId: item.course.courseId,
                signCode: signCode,
                location: item.needLocation ? location : nil
            )
            handleResult(item, account, result)
            if result.ok { success += 1 } else { fails.append(failText(account, result)) }
        }
        await pushRecords()
        showToast(summary(total: targets.count, success: success, fails: fails), error: !fails.isEmpty)
        return success > 0
    }

    private func emptyTargetMessage(_ item: ActivityItem) -> String {
        if !item.pendingAccounts.isEmpty {
            return "待签账号均被学习通限制访问"
        }
        return "没有待签到账号"
    }

    private func failText(_ account: CxAccount, _ result: SignResult) -> String {
        "\(account.label)：\(String(result.message.prefix(30)))"
    }

    private func summary(total: Int, success: Int, fails: [String]) -> String {
        if fails.isEmpty {
            return "全部 \(total) 个账号签到成功"
        }
        return "成功 \(success)/\(total) · 失败：\(fails.joined(separator: "；"))"
    }

    private func handleResult(_ item: ActivityItem, _ account: CxAccount, _ result: SignResult) {
        let record = SignRecord(
            course: item.course.name,
            activeId: item.activity.id,
            type: item.typeName,
            ok: result.ok,
            message: result.message,
            at: Int64(Date().timeIntervalSince1970 * 1000),
            uid: account.uid,
            accountName: account.display
        )
        LocalStore.addRecord(record)
        records = LocalStore.records
        if result.ok {
            LocalStore.markSigned(uid: account.uid, activeId: item.activity.id)
            promote(item.activity.id, uid: account.uid)
        } else {
            let until = ChaoXingAPI.blockedUntil(from: result.message)
            if until > 0 { LocalStore.setBlockedUntil(uid: account.uid, until: until) }
        }
    }

    private func saveStandaloneResult(
        courseName: String,
        activeId: String,
        type: String,
        account: CxAccount,
        result: SignResult
    ) {
        let record = SignRecord(
            course: courseName,
            activeId: activeId,
            type: type,
            ok: result.ok,
            message: result.message,
            at: Int64(Date().timeIntervalSince1970 * 1000),
            uid: account.uid,
            accountName: account.display
        )
        LocalStore.addRecord(record)
        records = LocalStore.records
        if result.ok {
            LocalStore.markSigned(uid: account.uid, activeId: activeId)
        } else {
            let until = ChaoXingAPI.blockedUntil(from: result.message)
            if until > 0 { LocalStore.setBlockedUntil(uid: account.uid, until: until) }
        }
    }

    private func promote(_ activeId: String, uid: String) {
        items = items.map { item in
            guard item.activity.id == activeId else { return item }
            var value = item
            value.states = item.states.map { state in
                if state.account.uid == uid && state.state != .done {
                    return AccountState(account: state.account, state: .done, signedAt: Int64(Date().timeIntervalSince1970 * 1000))
                }
                return state
            }
            return value
        }
    }

    // MARK: - 记录

    func loadCloudRecords() async {
        records = LocalStore.records
        guard !token.isEmpty else {
            cloudCount = 0
            cloudFailed = false
            return
        }
        if let cloud = await SyncAPI.fetchRecords(base: serverURL, token: token, limit: 300) {
            cloudCount = cloud.count
            cloudFailed = false
            let seen = Set(cloud.map { recordKey($0) })
            let extra = LocalStore.records.filter { !seen.contains(recordKey($0)) }
            records = (cloud + extra).sorted { $0.at > $1.at }
        } else {
            cloudFailed = true
            cloudCount = 0
        }
    }

    private func recordKey(_ record: SignRecord) -> String {
        "\(record.activeId)|\(record.type)|\(record.ok)|\(record.at)|\(record.course)"
    }

    // MARK: - 位置

    func resolveLocation() async -> SignLocation? {
        if let preset = LocalStore.presetLocation { return preset }
        return await LocationProvider.shared.requestLocation()
    }

    // MARK: - Toast

    func showToast(_ text: String, error: Bool = false) {
        toast = text
        toastIsError = error
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if toast == text { toast = nil }
        }
    }
}
