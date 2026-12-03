import Foundation

struct CxAccount: Codable, Identifiable, Equatable {
    var cookie: String
    var uid: String
    var fid: String
    var name: String
    var phone: String

    var id: String { uid }

    var label: String {
        if !name.isEmpty { return name }
        if !phone.isEmpty { return phone }
        return uid
    }

    var display: String {
        if !name.isEmpty && !phone.isEmpty { return "\(name) · \(phone)" }
        if !name.isEmpty { return name }
        if !phone.isEmpty { return phone }
        return "学习通用户 \(uid)"
    }
}

struct CxCourse: Codable, Identifiable, Equatable {
    var name: String
    var courseId: String
    var classId: String
    var teacher: String

    var id: String { "\(courseId)|\(classId)" }
}

struct CxActivity: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var otherId: String
    var status: Int
    var left: String
    var startTime: Int64
    var endTime: Int64

    var typeName: String {
        switch otherId {
        case "0": return "普通签到"
        case "2": return "二维码签到"
        case "3": return "手势签到"
        case "4": return "位置签到"
        default: return "签到"
        }
    }

    var startAt: Int64 {
        normalize(startTime)
    }

    var endAt: Int64 {
        normalize(endTime)
    }

    private func normalize(_ value: Int64) -> Int64 {
        guard value > 0 else { return 0 }
        return value < 10_000_000_000 ? value * 1000 : value
    }
}

enum SignState: Int, Codable {
    case pending = 0
    case done = 1
    case expired = 2
}

struct AccountState: Identifiable {
    var account: CxAccount
    var state: SignState
    var signedAt: Int64
    var id: String { account.uid }
}

struct ActivityItem: Identifiable {
    var course: CxCourse
    var activity: CxActivity
    var states: [AccountState]
    var needLocation: Bool

    var id: String { activity.id }

    var state: SignState {
        if states.isEmpty { return .pending }
        if states.allSatisfy({ $0.state == .done }) { return .done }
        if states.contains(where: { $0.state == .pending }) { return .pending }
        return .expired
    }

    var pending: Bool {
        states.contains { $0.state == .pending }
    }

    var pendingStates: [AccountState] {
        states.filter { $0.state == .pending }
    }

    var pendingAccounts: [CxAccount] {
        pendingStates.map { $0.account }
    }

    var doneAccounts: [CxAccount] {
        states.filter { $0.state == .done }.map { $0.account }
    }

    var signedAt: Int64 {
        states.map { $0.signedAt }.max() ?? 0
    }

    var typeName: String {
        if needLocation && activity.otherId == "2" { return "二维码+位置签到" }
        if needLocation && activity.otherId == "3" { return "手势+位置签到" }
        if needLocation && activity.otherId == "4" { return "位置签到" }
        return activity.typeName
    }
}

struct SignRecord: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var course: String
    var activeId: String
    var type: String
    var ok: Bool
    var message: String
    var at: Int64
    var uid: String
    var accountName: String
}

struct SignLocation: Codable, Equatable {
    var latitude: Double
    var longitude: Double
    var address: String
}

struct BatchResult {
    var total: Int
    var success: Int
    var detail: String
}

struct RemoteAccounts {
    var accounts: [CxAccount]
    var currentUid: String
}

struct ActiveDetail {
    var ifopenAddress: Bool
    var locationText: String
}

struct GestureCheck {
    var ok: Bool
    var message: String
}

struct SignResult {
    var ok: Bool
    var message: String
}
