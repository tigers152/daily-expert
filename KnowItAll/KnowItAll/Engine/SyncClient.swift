import Foundation
import Security

/// Where sync stands, for the settings card. `.off` means no server address is set.
enum SyncStatus: Equatable {
    case off, syncing, ok(Date), failed(String)
}

enum SyncError: LocalizedError {
    case badResponse(Int)
    case newerSchema(Int)

    var errorDescription: String? {
        switch self {
        case .badResponse(let code): "The Mac mini answered with status \(code)."
        case .newerSchema: "The Mac mini speaks a newer sync version. Update the app."
        }
    }
}

/// Settings for sync. The address lives in UserDefaults, the shared token in the Keychain.
enum SyncConfig {
    private static let urlKey = "sync.baseURL"
    private static let deviceKey = "sync.deviceId"
    private static let tokenAccount = "sync.token"

    static var baseURL: URL? {
        get {
            let raw = (UserDefaults.standard.string(forKey: urlKey) ?? "").trimmingCharacters(in: .whitespaces)
            return raw.isEmpty ? nil : URL(string: raw)
        }
        set { UserDefaults.standard.set(newValue?.absoluteString, forKey: urlKey) }
    }

    /// Stable per install. Receipts are `<deviceId>:<session>` so they stay unique across devices.
    static var deviceId: String {
        if let id = UserDefaults.standard.string(forKey: deviceKey) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: deviceKey)
        return id
    }

    static var token: String? {
        get { Keychain.get(tokenAccount) }
        set { Keychain.set(tokenAccount, newValue) }
    }
}

enum Keychain {
    private static let service = "com.buckbaker.knowitall"

    static func get(_ account: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: account, kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func set(_ account: String, _ value: String?) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                   kSecAttrAccount as String: account]
        SecItemDelete(base as CFDictionary)
        guard let value, !value.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(add as CFDictionary, nil)
    }
}

/// One round trip: POST this device's envelope, get the merged envelope back.
struct SyncClient {
    let baseURL: URL
    var token: String?
    var session: URLSession = .shared

    static func encoder() -> JSONEncoder { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; return e }
    static func decoder() -> JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }

    func exchange(_ envelope: SyncEnvelope) async throws -> SyncEnvelope {
        var req = URLRequest(url: baseURL.appendingPathComponent("progress"), timeoutInterval: 15)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token, !token.isEmpty { req.setValue(token, forHTTPHeaderField: "X-KIA-Token") }
        req.httpBody = try Self.encoder().encode(envelope)
        let (data, resp) = try await session.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw SyncError.badResponse(code) }
        let reply = try Self.decoder().decode(SyncEnvelope.self, from: data)
        guard reply.schema <= SyncEnvelope.currentSchema else { throw SyncError.newerSchema(reply.schema) }
        return reply
    }
}

extension AppModel {
    /// Sends local progress to the Mac mini and merges the answer in. The merge only moves forward, so a
    /// lesson finished while the request was in flight is kept. A failed sync changes nothing.
    @MainActor func syncNow() async {
        guard let url = SyncConfig.baseURL else { syncStatus = .off; return }
        if case .syncing = syncStatus { return }
        syncStatus = .syncing
        do {
            let env = SyncEnvelope(deviceId: SyncConfig.deviceId, savedAt: .now, state: state)
            let reply = try await SyncClient(baseURL: url, token: SyncConfig.token).exchange(env)
            let merged = ProgressMerge.merge(state, reply.state)
            if ProgressMerge.needsBackup(replacing: state, with: merged) { backupProgressFile() }
            state = merged
            rollDayIfNeeded()
            persist()
            syncStatus = .ok(.now)
        } catch {
            syncStatus = .failed(error.localizedDescription)
        }
    }

    /// Fire and forget, for launch, foreground and lesson completion.
    func syncSoon() {
        Task { @MainActor in await syncNow() }
    }
}
