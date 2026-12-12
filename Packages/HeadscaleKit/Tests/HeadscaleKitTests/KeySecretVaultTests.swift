import Foundation
import Testing
@testable import HeadscaleKit

private final class InMemoryVaultBackend: KeySecretVaultBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [UUID: (Data, Bool)] = [:]

    func loadVaultData(for serverID: UUID) throws -> Data? {
        lock.withLock { storage[serverID]?.0 }
    }

    func saveVaultData(_ data: Data, for serverID: UUID, synchronizable: Bool) throws {
        lock.withLock { storage[serverID] = (data, synchronizable) }
    }

    func deleteVaultData(for serverID: UUID) throws {
        lock.withLock { _ = storage.removeValue(forKey: serverID) }
    }

    func isSynchronizable(for serverID: UUID) -> Bool? {
        lock.withLock { storage[serverID]?.1 }
    }
}

@Suite("KeySecretVault Secondary Viewing Tests")
struct KeySecretVaultTests {

    @Test("Prefix normalization strips Headscale masks and matches full plaintexts accurately")
    func prefixMatching() {
        #expect(SavedKeySecret.normalizePrefix("hskey-auth-FkJ9BT5Qv4Ag-***") == "hskey-auth-FkJ9BT5Qv4Ag-")
        #expect(SavedKeySecret.normalizePrefix("hskey-api-abc123…") == "hskey-api-abc123")

        #expect(
            SavedKeySecret.plaintext(
                "hskey-auth-FkJ9BT5Qv4Ag-998877665544332211",
                matchesPrefix: "hskey-auth-FkJ9BT5Qv4Ag-***"
            )
        )
        #expect(
            !SavedKeySecret.plaintext(
                "hskey-auth-OTHERKEY-998877665544332211",
                matchesPrefix: "hskey-auth-FkJ9BT5Qv4Ag-***"
            )
        )
    }

    @Test("KeySecretVault saves, matches by ID or prefix, migrates sync flag, and removes selectively")
    func vaultLifecycle() throws {
        let backend = InMemoryVaultBackend()
        let vault = KeySecretVault(backend: backend)
        let serverID = UUID()

        // 1. Pre-Auth Key saved with ID
        let preAuthPlain = "hskey-auth-FkJ9BT5Qv4Ag-fullsecretvalue123456"
        _ = try vault.saveSecret(
            kind: .preAuthKey,
            serverID: serverID,
            keyID: "9",
            prefix: preAuthPlain,
            plaintext: preAuthPlain,
            synchronizable: false
        )

        // 2. API Key saved without numeric ID (just like POST /api/v1/apikey returns)
        let apiPlain = "hskey-api-abcdef012345-secretpayload987654"
        _ = try vault.saveSecret(
            kind: .apiKey,
            serverID: serverID,
            keyID: nil,
            prefix: apiPlain,
            plaintext: apiPlain,
            synchronizable: false
        )

        // 3. OAuth Client Secret saved by client ID
        _ = try vault.saveSecret(
            kind: .oauthClient,
            serverID: serverID,
            keyID: "k12345CNTRL",
            prefix: "k12345CNTRL",
            plaintext: "tskey-client-k12345CNTRL-verysecret",
            synchronizable: false
        )

        let all = vault.loadAll(for: serverID)
        #expect(all.count == 3)

        // Match Pre-Auth Key when server later returns masked key
        let matchedPreAuth = KeySecretVault.find(
            in: all,
            kind: .preAuthKey,
            keyID: "9",
            serverPrefix: "hskey-auth-FkJ9BT5Qv4Ag-***"
        )
        #expect(matchedPreAuth?.plaintext == preAuthPlain)

        // Match API Key later when server assigns numeric id "4" and prefix "hskey-api-abcdef012345"
        let matchedAPI = KeySecretVault.find(
            in: all,
            kind: .apiKey,
            keyID: "4",
            serverPrefix: "hskey-api-abcdef012345"
        )
        #expect(matchedAPI?.plaintext == apiPlain)

        // Match OAuth Client Secret
        let matchedOAuth = KeySecretVault.find(
            in: all,
            kind: .oauthClient,
            keyID: "k12345CNTRL",
            serverPrefix: "k12345CNTRL"
        )
        #expect(matchedOAuth?.plaintext == "tskey-client-k12345CNTRL-verysecret")

        // Migrate to iCloud Keychain sync
        vault.migrateAll(for: [serverID], synchronizable: true)
        #expect(backend.isSynchronizable(for: serverID) == true)

        // Remove only API key; others remain intact
        let remaining = try vault.removeSecret(
            kind: .apiKey,
            serverID: serverID,
            keyID: "4",
            serverPrefix: "hskey-api-abcdef012345",
            synchronizable: true
        )
        #expect(remaining.count == 2)
        #expect(KeySecretVault.find(in: remaining, kind: .apiKey, keyID: "4", serverPrefix: "hskey-api-abcdef012345") == nil)
        #expect(KeySecretVault.find(in: remaining, kind: .preAuthKey, keyID: "9", serverPrefix: "hskey-auth-FkJ9BT5Qv4Ag-***") != nil)
    }
}
