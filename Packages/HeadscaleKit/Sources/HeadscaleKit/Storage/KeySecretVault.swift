import Foundation
import Security

// MARK: - Saved Credential Secret Models

public enum SavedSecretKind: String, Codable, Sendable, Hashable {
    case preAuthKey
    case apiKey
    case oauthClient
}

public struct SavedKeySecret: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let kind: SavedSecretKind
    public let serverID: UUID
    public let keyID: String?
    public let prefix: String
    public let plaintext: String
    public let savedAt: Date

    public init(
        id: String? = nil,
        kind: SavedSecretKind,
        serverID: UUID,
        keyID: String? = nil,
        prefix: String,
        plaintext: String,
        savedAt: Date = Date()
    ) {
        self.kind = kind
        self.serverID = serverID
        self.keyID = keyID
        self.prefix = prefix
        self.plaintext = plaintext
        self.savedAt = savedAt
        self.id = id ?? Self.makeID(kind: kind, keyID: keyID, prefix: prefix)
    }

    public static func makeID(kind: SavedSecretKind, keyID: String?, prefix: String) -> String {
        if let keyID, !keyID.isEmpty {
            return "\(kind.rawValue):id:\(keyID)"
        }
        let clean = normalizePrefix(prefix)
        return "\(kind.rawValue):prefix:\(clean)"
    }

    /// Strips Headscale's trailing mask tokens (`***`, `...`, `…`) so prefixes can be matched against full plaintexts.
    public static func normalizePrefix(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("*") || s.hasSuffix(".") || s.hasSuffix("…") {
            s.removeLast()
        }
        return s
    }

    /// Checks whether a candidate plaintext is consistent with a server-reported masked prefix.
    public static func plaintext(_ candidate: String, matchesPrefix serverPrefix: String) -> Bool {
        let cleanCandidate = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPrefix = normalizePrefix(serverPrefix)
        guard !cleanCandidate.isEmpty else { return false }
        guard cleanPrefix.count >= 4 else { return true }
        return cleanCandidate.hasPrefix(cleanPrefix)
    }

    /// Returns true if this saved secret corresponds to a listed Headscale credential.
    public func matches(kind: SavedSecretKind, keyID: String?, serverPrefix: String?) -> Bool {
        guard self.kind == kind else { return false }
        if let keyID, !keyID.isEmpty, let storedID = self.keyID, !storedID.isEmpty, storedID == keyID {
            return true
        }
        if let serverPrefix {
            let cleanServer = Self.normalizePrefix(serverPrefix)
            if cleanServer.count >= 4 {
                if plaintext.hasPrefix(cleanServer) {
                    return true
                }
                let cleanStored = Self.normalizePrefix(prefix)
                if !cleanStored.isEmpty && (cleanStored == cleanServer || cleanStored.hasPrefix(cleanServer) || cleanServer.hasPrefix(cleanStored)) {
                    return true
                }
            }
        }
        return false
    }
}

// MARK: - Storage Protocol (Allows Deterministic Unit Testing)

public protocol KeySecretVaultBackend: Sendable {
    func loadVaultData(for serverID: UUID) throws -> Data?
    func saveVaultData(_ data: Data, for serverID: UUID, synchronizable: Bool) throws
    func deleteVaultData(for serverID: UUID) throws
}

public struct KeychainVaultBackend: KeySecretVaultBackend, Sendable {
    public let service: String

    public init(service: String = "\(TailMeshSharedIdentifiers.keychainService).secret-vault") {
        self.service = service
    }

    public func loadVaultData(for serverID: UUID) throws -> Data? {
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
        return data
    }

    public func saveVaultData(_ data: Data, for serverID: UUID, synchronizable: Bool) throws {
        var deleteQuery = baseQuery(account: serverID.uuidString)
        deleteQuery[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        SecItemDelete(deleteQuery as CFDictionary)

        var addQuery = baseQuery(account: serverID.uuidString)
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        addQuery[kSecAttrSynchronizable as String] = synchronizable ? kCFBooleanTrue! : kCFBooleanFalse!

        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw HeadscaleError.keychainFailure(status)
        }
    }

    public func deleteVaultData(for serverID: UUID) throws {
        var query = baseQuery(account: serverID.uuidString)
        query[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw HeadscaleError.keychainFailure(status)
        }
    }

    private func baseQuery(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

// MARK: - KeySecretVault

public struct KeySecretVault: Sendable {
    private let backend: any KeySecretVaultBackend

    public init(backend: any KeySecretVaultBackend = KeychainVaultBackend()) {
        self.backend = backend
    }

    public func loadAll(for serverID: UUID) -> [SavedKeySecret] {
        guard let data = try? backend.loadVaultData(for: serverID),
              let decoded = try? JSONDecoder().decode([SavedKeySecret].self, from: data) else {
            return []
        }
        return decoded
    }

    @discardableResult
    public func saveSecret(
        kind: SavedSecretKind,
        serverID: UUID,
        keyID: String?,
        prefix: String?,
        plaintext: String,
        synchronizable: Bool
    ) throws -> [SavedKeySecret] {
        let trimmedSecret = plaintext.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSecret.isEmpty else { return loadAll(for: serverID) }

        let resolvedPrefix: String = {
            if let prefix {
                let clean = SavedKeySecret.normalizePrefix(prefix)
                if !clean.isEmpty { return clean }
            }
            return String(trimmedSecret.prefix(24))
        }()

        var entries = loadAll(for: serverID)
        entries.removeAll { existing in
            existing.matches(kind: kind, keyID: keyID, serverPrefix: resolvedPrefix)
        }

        let record = SavedKeySecret(
            kind: kind,
            serverID: serverID,
            keyID: keyID,
            prefix: resolvedPrefix,
            plaintext: trimmedSecret,
            savedAt: Date()
        )
        entries.insert(record, at: 0)

        let encoded = try JSONEncoder().encode(entries)
        try backend.saveVaultData(encoded, for: serverID, synchronizable: synchronizable)
        return entries
    }

    @discardableResult
    public func removeSecret(
        kind: SavedSecretKind,
        serverID: UUID,
        keyID: String?,
        serverPrefix: String?,
        synchronizable: Bool
    ) throws -> [SavedKeySecret] {
        var entries = loadAll(for: serverID)
        let before = entries.count
        entries.removeAll { $0.matches(kind: kind, keyID: keyID, serverPrefix: serverPrefix) }
        guard entries.count != before else { return entries }

        if entries.isEmpty {
            try backend.deleteVaultData(for: serverID)
        } else {
            let encoded = try JSONEncoder().encode(entries)
            try backend.saveVaultData(encoded, for: serverID, synchronizable: synchronizable)
        }
        return entries
    }

    public func deleteAll(for serverID: UUID) {
        try? backend.deleteVaultData(for: serverID)
    }

    public func migrateAll(for serverIDs: [UUID], synchronizable: Bool) {
        for id in serverIDs {
            let entries = loadAll(for: id)
            guard !entries.isEmpty, let encoded = try? JSONEncoder().encode(entries) else { continue }
            try? backend.saveVaultData(encoded, for: id, synchronizable: synchronizable)
        }
    }

    public static func find(
        in entries: [SavedKeySecret],
        kind: SavedSecretKind,
        keyID: String?,
        serverPrefix: String?
    ) -> SavedKeySecret? {
        entries.first { $0.matches(kind: kind, keyID: keyID, serverPrefix: serverPrefix) }
    }
}
