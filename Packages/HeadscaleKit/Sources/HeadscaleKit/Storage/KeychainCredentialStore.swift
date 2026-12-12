import Foundation
import Security

public protocol CredentialStoring: Sendable {
    func saveAPIKey(_ key: String, for serverID: UUID, synchronizable: Bool) throws
    func loadAPIKey(for serverID: UUID) throws -> String?
    func deleteAPIKey(for serverID: UUID) throws
}

public extension CredentialStoring {
    func saveAPIKey(_ key: String, for serverID: UUID) throws {
        try saveAPIKey(key, for: serverID, synchronizable: false)
    }
}

public struct KeychainCredentialStore: CredentialStoring, Sendable {
    public let service: String
    public let defaultSynchronizable: Bool

    public init(
        service: String = TailMeshSharedIdentifiers.keychainService,
        synchronizable: Bool = false
    ) {
        self.service = service
        self.defaultSynchronizable = synchronizable
    }

    public func saveAPIKey(_ key: String, for serverID: UUID) throws {
        try saveAPIKey(key, for: serverID, synchronizable: defaultSynchronizable)
    }

    public func saveAPIKey(_ key: String, for serverID: UUID, synchronizable: Bool) throws {
        let data = Data(key.utf8)
        let account = serverID.uuidString

        // Remove any prior local OR iCloud-synced copy so duplicates never shadow updates.
        var deleteQuery = baseQuery(account: account)
        deleteQuery[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        SecItemDelete(deleteQuery as CFDictionary)

        var addQuery = baseQuery(account: account)
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        addQuery[kSecAttrSynchronizable as String] = synchronizable ? kCFBooleanTrue! : kCFBooleanFalse!

        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw HeadscaleError.keychainFailure(status)
        }
    }

    /// Loads an API key whether stored locally or synchronized via iCloud Keychain.
    public func loadAPIKey(for serverID: UUID) throws -> String? {
        var query = baseQuery(account: serverID.uuidString)
        query[kSecReturnData as String] = kCFBooleanTrue
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = item as? Data else {
            throw HeadscaleError.keychainFailure(status)
        }
        return String(data: data, encoding: .utf8)
    }

    public func deleteAPIKey(for serverID: UUID) throws {
        var query = baseQuery(account: serverID.uuidString)
        query[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw HeadscaleError.keychainFailure(status)
        }
    }

    /// Re-saves every existing API key under the requested iCloud Keychain sync mode.
    /// Returns the number of credentials successfully migrated.
    @discardableResult
    public func migrateKeys(for serverIDs: [UUID], synchronizable: Bool) throws -> Int {
        var count = 0
        for id in serverIDs {
            if let existing = try loadAPIKey(for: id), !existing.isEmpty {
                try saveAPIKey(existing, for: id, synchronizable: synchronizable)
                count += 1
            }
        }
        return count
    }

    private func baseQuery(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

public struct ServerProfileStore: Sendable {
    private let suiteName: String
    private let profilesKey = "tailmesh.server.profiles.v1"
    private let selectedIDKey = "tailmesh.server.selected.v1"
    private let iCloudSyncEnabledKey = "tailmesh.security.icloud_sync.v1"

    public init(suiteName: String = TailMeshSharedIdentifiers.appGroupID) {
        self.suiteName = suiteName
    }

    private var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    public func isICloudSyncEnabled() -> Bool {
        if sharedDefaults.object(forKey: iCloudSyncEnabledKey) != nil {
            return sharedDefaults.bool(forKey: iCloudSyncEnabledKey)
        }
        return UserDefaults.standard.bool(forKey: iCloudSyncEnabledKey)
    }

    public func setICloudSyncEnabled(_ enabled: Bool) {
        sharedDefaults.set(enabled, forKey: iCloudSyncEnabledKey)
        if sharedDefaults !== UserDefaults.standard {
            UserDefaults.standard.set(enabled, forKey: iCloudSyncEnabledKey)
        }
    }

    public func loadProfiles() -> [ServerProfile] {
        // Check App Group first, then fall back and migrate from standard UserDefaults (Phase 1/2).
        if let data = sharedDefaults.data(forKey: profilesKey),
           let decoded = try? JSONDecoder().decode([ServerProfile].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        if sharedDefaults !== UserDefaults.standard,
           let legacyData = UserDefaults.standard.data(forKey: profilesKey),
           let decoded = try? JSONDecoder().decode([ServerProfile].self, from: legacyData),
           !decoded.isEmpty {
            sharedDefaults.set(legacyData, forKey: profilesKey)
            return decoded
        }
        return []
    }

    public func saveProfiles(_ profiles: [ServerProfile]) {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        sharedDefaults.set(data, forKey: profilesKey)
        if sharedDefaults !== UserDefaults.standard {
            UserDefaults.standard.set(data, forKey: profilesKey)
        }
        if isICloudSyncEnabled() {
            pushProfilesToICloudKVS(data)
        }
    }

    /// Merges remote server profile metadata (never secrets) from iCloud Key-Value Store when enabled.
    public func mergeProfilesFromICloudKVS() -> [ServerProfile] {
        let local = loadProfiles()
        guard isICloudSyncEnabled() else { return local }
        let kvStore = NSUbiquitousKeyValueStore.default
        kvStore.synchronize()
        guard let remoteData = kvStore.data(forKey: profilesKey),
              let remoteProfiles = try? JSONDecoder().decode([ServerProfile].self, from: remoteData) else {
            return local
        }

        let localByID = Dictionary(uniqueKeysWithValues: local.map { ($0.id, $0) })
        var merged = local
        for remote in remoteProfiles where localByID[remote.id] == nil {
            merged.append(remote)
        }
        if merged.count != local.count {
            saveProfiles(merged)
        }
        return merged
    }

    public func loadSelectedServerID() -> UUID? {
        if let raw = sharedDefaults.string(forKey: selectedIDKey),
           let id = UUID(uuidString: raw) {
            return id
        }
        if sharedDefaults !== UserDefaults.standard,
           let legacy = UserDefaults.standard.string(forKey: selectedIDKey),
           let id = UUID(uuidString: legacy) {
            sharedDefaults.set(legacy, forKey: selectedIDKey)
            return id
        }
        return nil
    }

    public func saveSelectedServerID(_ id: UUID?) {
        if let id {
            sharedDefaults.set(id.uuidString, forKey: selectedIDKey)
            if sharedDefaults !== UserDefaults.standard {
                UserDefaults.standard.set(id.uuidString, forKey: selectedIDKey)
            }
        } else {
            sharedDefaults.removeObject(forKey: selectedIDKey)
            if sharedDefaults !== UserDefaults.standard {
                UserDefaults.standard.removeObject(forKey: selectedIDKey)
            }
        }
    }

    private func pushProfilesToICloudKVS(_ data: Data) {
        let kvStore = NSUbiquitousKeyValueStore.default
        kvStore.set(data, forKey: profilesKey)
        kvStore.synchronize()
    }
}
