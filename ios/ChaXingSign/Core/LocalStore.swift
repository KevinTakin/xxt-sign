import Foundation
import Security

enum KeychainStore {
    private static let service = "com.kevin.haithang.signin"

    private static func query(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
    }

    static func save(_ data: Data, for key: String) {
        let q = query(key)
        SecItemDelete(q as CFDictionary)
        var add = q
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func read(_ key: String) -> Data? {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    static func delete(_ key: String) {
        SecItemDelete(query(key) as CFDictionary)
    }

    static func string(_ key: String) -> String {
        guard let data = read(key) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func setString(_ value: String, for key: String) {
        if value.isEmpty {
            delete(key)
        } else {
            save(Data(value.utf8), for: key)
        }
    }
}

enum LocalStore {
    private static let defaults = UserDefaults.standard

    static let defaultServer = "http://211.159.178.15/xxt-sign"

    private enum Keys {
        static let appUser = "appUser"
        static let serverURL = "serverURL"
        static let autoSign = "autoSign"
        static let presetLat = "presetLat"
        static let presetLng = "presetLng"
        static let presetAddress = "presetAddress"
        static let records = "records"
        static let signed = "signedIds"
        static let blocked = "blockedUntil"
        static let currentUid = "currentUid"
        static let devicePrefix = "deviceCode_"
        static let token = "appToken"
        static let accounts = "cxAccounts"
    }

    // MARK: App session

    static var appToken: String {
        get { KeychainStore.string(Keys.token) }
        set { KeychainStore.setString(newValue, for: Keys.token) }
    }

    static var appUser: String {
        get { defaults.string(forKey: Keys.appUser) ?? "" }
        set { defaults.set(newValue, forKey: Keys.appUser) }
    }

    static var serverURL: String {
        get {
            let value = defaults.string(forKey: Keys.serverURL) ?? ""
            return value.isEmpty ? defaultServer : value
        }
        set { defaults.set(newValue, forKey: Keys.serverURL) }
    }

    static var autoSign: Bool {
        get { defaults.bool(forKey: Keys.autoSign) }
        set { defaults.set(newValue, forKey: Keys.autoSign) }
    }

    static func clearSession() {
        appToken = ""
        appUser = ""
    }

    // MARK: Chaoxing accounts

    static var accounts: [CxAccount] {
        get {
            guard let data = KeychainStore.read(Keys.accounts) else { return [] }
            return (try? JSONDecoder().decode([CxAccount].self, from: data)) ?? []
        }
        set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            KeychainStore.save(data, for: Keys.accounts)
        }
    }

    static var currentUid: String {
        get {
            let saved = defaults.string(forKey: Keys.currentUid) ?? ""
            if accounts.contains(where: { $0.uid == saved }) { return saved }
            return accounts.first?.uid ?? ""
        }
        set { defaults.set(newValue, forKey: Keys.currentUid) }
    }

    static var currentAccount: CxAccount? {
        let list = accounts
        if list.isEmpty { return nil }
        return list.first(where: { $0.uid == currentUid }) ?? list.first
    }

    static func saveAccount(_ account: CxAccount, makeCurrent: Bool = true) {
        var list = accounts
        if let index = list.firstIndex(where: { $0.uid == account.uid }) {
            list[index] = account
        } else {
            list.append(account)
        }
        accounts = list
        if makeCurrent { currentUid = account.uid }
    }

    static func replaceAccounts(_ list: [CxAccount], currentUid: String) {
        let valid = list.filter { !$0.uid.isEmpty }
        accounts = valid
        if valid.contains(where: { $0.uid == currentUid }) {
            self.currentUid = currentUid
        } else {
            self.currentUid = valid.first?.uid ?? ""
        }
    }

    static func switchAccount(_ uid: String) {
        currentUid = uid
    }

    static func removeAccount(_ uid: String) {
        var list = accounts
        list.removeAll { $0.uid == uid }
        accounts = list
        if currentUid == uid {
            currentUid = list.first?.uid ?? ""
        }
    }

    static func deviceCode(for uid: String) -> String {
        let key = Keys.devicePrefix + uid
        if let saved = defaults.string(forKey: key), !saved.isEmpty { return saved }
        let code = UUID().uuidString
        defaults.set(code, forKey: key)
        return code
    }

    // MARK: Preset location

    static var presetLocation: SignLocation? {
        get {
            let lat = defaults.double(forKey: Keys.presetLat)
            let lng = defaults.double(forKey: Keys.presetLng)
            guard lat != 0, lng != 0 else { return nil }
            return SignLocation(
                latitude: lat,
                longitude: lng,
                address: defaults.string(forKey: Keys.presetAddress) ?? ""
            )
        }
        set {
            if let value = newValue {
                defaults.set(value.latitude, forKey: Keys.presetLat)
                defaults.set(value.longitude, forKey: Keys.presetLng)
                defaults.set(value.address, forKey: Keys.presetAddress)
            } else {
                defaults.removeObject(forKey: Keys.presetLat)
                defaults.removeObject(forKey: Keys.presetLng)
                defaults.removeObject(forKey: Keys.presetAddress)
            }
        }
    }

    // MARK: Records

    static var records: [SignRecord] {
        get {
            guard let data = defaults.data(forKey: Keys.records) else { return [] }
            return (try? JSONDecoder().decode([SignRecord].self, from: data)) ?? []
        }
        set {
            let list = Array(newValue.prefix(300))
            if let data = try? JSONEncoder().encode(list) {
                defaults.set(data, forKey: Keys.records)
            }
        }
    }

    static func addRecord(_ record: SignRecord) {
        var list = records
        list.removeAll {
            $0.activeId == record.activeId && $0.ok == record.ok && $0.uid == record.uid
        }
        list.insert(record, at: 0)
        records = list
    }

    static func signedAt(uid: String, activeId: String) -> Int64 {
        records.first { $0.activeId == activeId && $0.ok && $0.uid == uid }?.at ?? 0
    }

    // MARK: Signed / blocked

    private static func signedKey(_ uid: String, _ activeId: String) -> String {
        "\(uid.isEmpty ? "-" : uid):\(activeId)"
    }

    static func isSigned(uid: String, activeId: String) -> Bool {
        let set = Set(defaults.stringArray(forKey: Keys.signed) ?? [])
        return set.contains(signedKey(uid, activeId))
    }

    static func markSigned(uid: String, activeId: String) {
        var set = Set(defaults.stringArray(forKey: Keys.signed) ?? [])
        set.insert(signedKey(uid, activeId))
        let trimmed = Array(Array(set).suffix(800))
        defaults.set(trimmed, forKey: Keys.signed)
    }

    static func blockedUntil(uid: String) -> Int64 {
        guard let data = defaults.data(forKey: Keys.blocked),
              let dict = try? JSONDecoder().decode([String: Int64].self, from: data) else {
            return 0
        }
        return dict[uid] ?? 0
    }

    static func setBlockedUntil(uid: String, until: Int64) {
        guard until > Int64(Date().timeIntervalSince1970 * 1000) else { return }
        var dict: [String: Int64] = [:]
        if let data = defaults.data(forKey: Keys.blocked),
           let old = try? JSONDecoder().decode([String: Int64].self, from: data) {
            dict = old
        }
        dict[uid] = until
        if let data = try? JSONEncoder().encode(dict) {
            defaults.set(data, forKey: Keys.blocked)
        }
    }

    static var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        return "v\(version)"
    }
}
