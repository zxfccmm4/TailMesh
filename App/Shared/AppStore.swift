import Foundation
import Observation
import SwiftUI
import WidgetKit
import HeadscaleKit

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case nodes
    case routes
    case keys
    case policy
    case assistant
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nodes: return String(localized: "nav.section.nodes", defaultValue: "Nodes")
        case .routes: return String(localized: "nav.section.routes", defaultValue: "Routes")
        case .keys: return String(localized: "nav.section.keys", defaultValue: "Keys & Credentials")
        case .policy: return String(localized: "nav.section.policy", defaultValue: "ACL Policy")
        case .assistant: return String(localized: "nav.section.assistant", defaultValue: "AI Assistant")
        case .system: return String(localized: "nav.section.system", defaultValue: "Users & System")
        }
    }

    var shortTitle: String {
        switch self {
        case .nodes: return String(localized: "nav.tab.nodes", defaultValue: "Nodes")
        case .routes: return String(localized: "nav.tab.routes", defaultValue: "Routes")
        case .keys: return String(localized: "nav.tab.keys", defaultValue: "Keys")
        case .policy: return String(localized: "nav.tab.policy", defaultValue: "Policy")
        case .assistant: return "AI"
        case .system: return String(localized: "nav.tab.system", defaultValue: "System")
        }
    }

    var systemImage: String {
        switch self {
        case .nodes: return "server.rack"
        case .routes: return "point.3.connected.trianglepath.dotted"
        case .keys: return "key.fill"
        case .policy: return "shield.lefthalf.filled"
        case .assistant: return "sparkles"
        case .system: return "person.2.fill"
        }
    }
}

struct ToastMessage: Identifiable, Equatable {
    enum Kind {
        case success
        case error
        case info
    }

    let id = UUID()
    let text: String
    let kind: Kind
}

@MainActor
@Observable
final class AppStore {
    // MARK: - Persistence & Services
    private let profileStore = ServerProfileStore()
    private let keychainStore = KeychainCredentialStore()
    private let snapshotCache = SnapshotCache()
    private let policyRevisionStore = PolicyRevisionStore()
    private let widgetSummaryStore = WidgetSummaryStore()
    private let nodeIconStore = NodeIconStore()
    private let secretVault = KeySecretVault()
    private let latencyProber = TailnetLatencyProber(timeoutSeconds: 1.0, maxConcurrency: 12)

    // MARK: - Server State
    var profiles: [ServerProfile] = []
    var selectedServerID: UUID?
    var activeSection: AppSection = .nodes
    var iCloudSyncEnabled: Bool = false

    // MARK: - Domain Data
    var overview: HSServerOverview?
    var nodes: [HSNode] = []
    var users: [HSUser] = []
    var preAuthKeys: [HSPreAuthKey] = []
    var apiKeys: [HSAPIKey] = []
    var oauthClients: [HSOAuthClient] = []
    var currentPolicy: HSPolicy?
    var policyRevisions: [HSPolicyRevision] = []
    var latencies: [String: LatencyProbeResult] = [:]
    var nodeIconBindings: [String: NodeIconAssignment] = [:]
    var iconPacks: [ImportedIconPack] = []
    var savedKeySecrets: [SavedKeySecret] = []
    private var activeServerAPIKeyCache: String?

    // MARK: - UI & Loading State
    var isLoading = false
    var isLoadingPolicy = false
    var isMutating = false
    var isProbingLatency = false
    var isOfflineSnapshot = false
    var lastError: String?
    var lastUpdatedAt: Date?
    var toast: ToastMessage?

    // MARK: - Global Sheet Triggers
    var presentAddServerSheet = false
    var presentServerManagerSheet = false
    var presentCreateKeySheet = false
    var presentAuthRegistrationSheet = false
    var presentIconPackManagerSheet = false
    var presentAssistantSheet = false

    private var activeClient: HeadscaleClient?
    private var autoRefreshTask: Task<Void, Never>?
    private var toastDismissTask: Task<Void, Never>?

    init() {
        self.iCloudSyncEnabled = profileStore.isICloudSyncEnabled()
        self.profiles = iCloudSyncEnabled ? profileStore.mergeProfilesFromICloudKVS() : profileStore.loadProfiles()
        self.nodeIconBindings = iCloudSyncEnabled ? nodeIconStore.mergeBindingsFromICloud() : nodeIconStore.loadBindings()
        self.iconPacks = nodeIconStore.loadPacks()
        if let saved = profileStore.loadSelectedServerID(),
           profiles.contains(where: { $0.id == saved }) {
            self.selectedServerID = saved
        } else {
            self.selectedServerID = profiles.first?.id
        }
        rebuildActiveClient()
        reloadSecretVault()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--demo-onboarding") {
            self.profiles = []
            self.selectedServerID = nil
            resetLoadedData()
        } else if ProcessInfo.processInfo.arguments.contains("--demo-preview") {
            seedDebugPreviewData()
        }
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "--section"),
           ProcessInfo.processInfo.arguments.indices.contains(idx + 1),
           let target = AppSection(rawValue: ProcessInfo.processInfo.arguments[idx + 1].lowercased()) {
            self.activeSection = target
        }
        #endif
    }

    // MARK: - Computed Properties

    var selectedProfile: ServerProfile? {
        guard let selectedServerID else { return nil }
        return profiles.first { $0.id == selectedServerID }
    }

    var capabilities: ServerCapabilities {
        overview?.capabilities ?? ServerCapabilities()
    }

    var effectiveServerURL: String {
        overview?.config?.serverURL ?? selectedProfile?.baseURLString ?? ""
    }

    var effectiveMagicDNSDomain: String? {
        if let override = selectedProfile?.magicDNSDomainOverride, !override.isEmpty {
            return override
        }
        return overview?.config?.baseDomain
    }

    var onlineNodeCount: Int {
        nodes.filter { $0.status() == .online }.count
    }

    var offlineNodeCount: Int {
        nodes.filter { $0.status() == .offline }.count
    }

    var expiredNodeCount: Int {
        nodes.filter { $0.isExpired() }.count
    }

    var exitNodeCount: Int {
        nodes.filter(\.isExitNode).count
    }

    var pendingRouteCount: Int {
        nodes.reduce(0) { $0 + $1.pendingRoutes.count }
    }

    var nodesWithPendingRoutesCount: Int {
        nodes.filter { !$0.pendingRoutes.isEmpty }.count
    }

    var routeEntries: [HSRouteEntry] {
        var entries: [HSRouteEntry] = []
        for node in nodes {
            let approvedSet = Set(node.approvedRoutes)
            let availableSet = Set(node.availableRoutes)
            for prefix in node.allKnownRoutes {
                entries.append(
                    HSRouteEntry(
                        nodeID: node.id,
                        nodeName: node.displayName,
                        nodeOnline: node.online,
                        nodeIPv4: node.ipv4,
                        userLabel: node.userLabel,
                        prefix: prefix,
                        isApproved: approvedSet.contains(prefix),
                        isAvailable: availableSet.contains(prefix)
                    )
                )
            }
        }
        return entries.sorted { lhs, rhs in
            if lhs.isPending != rhs.isPending { return lhs.isPending }
            if lhs.isExitRoute != rhs.isExitRoute { return lhs.isExitRoute }
            if lhs.nodeName != rhs.nodeName {
                return lhs.nodeName.localizedCaseInsensitiveCompare(rhs.nodeName) == .orderedAscending
            }
            return lhs.prefix < rhs.prefix
        }
    }

    // MARK: - Server Lifecycle

    func selectServer(_ id: UUID) async {
        guard selectedServerID != id else { return }
        selectedServerID = id
        profileStore.saveSelectedServerID(id)
        resetLoadedData()
        rebuildActiveClient()
        reloadSecretVault()
        await hydrateFromSnapshot()
        await refreshAll(silent: true)
    }

    func saveServer(profile: ServerProfile, apiKey: String) async throws {
        let trimmedRaw = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedRaw.isEmpty {
            let sanitized = try HeadscaleValidation.sanitizeAPIKey(trimmedRaw)
            try keychainStore.saveAPIKey(sanitized, for: profile.id, synchronizable: iCloudSyncEnabled)
        } else if (try? keychainStore.loadAPIKey(for: profile.id)) == nil {
            throw HeadscaleError.missingAPIKey
        }

        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
        } else {
            profiles.append(profile)
        }
        profileStore.saveProfiles(profiles)

        selectedServerID = profile.id
        profileStore.saveSelectedServerID(profile.id)
        rebuildActiveClient()
        reloadSecretVault()
        showToast(String(localized: "toast.server_saved", defaultValue: "Saved server “\(profile.name)”"), kind: .success)
        await refreshAll(silent: true)
    }

    func deleteServer(_ profile: ServerProfile) async {
        profiles.removeAll { $0.id == profile.id }
        profileStore.saveProfiles(profiles)
        try? keychainStore.deleteAPIKey(for: profile.id)
        secretVault.deleteAll(for: profile.id)
        await snapshotCache.delete(serverID: profile.id)

        if selectedServerID == profile.id {
            selectedServerID = profiles.first?.id
            profileStore.saveSelectedServerID(selectedServerID)
            resetLoadedData()
            rebuildActiveClient()
            reloadSecretVault()
            if selectedServerID != nil {
                await hydrateFromSnapshot()
                await refreshAll(silent: true)
            }
        }
        showToast(String(localized: "toast.server_deleted", defaultValue: "Deleted server “\(profile.name)”"), kind: .info)
    }

    func hasStoredAPIKey(for serverID: UUID) -> Bool {
        ((try? keychainStore.loadAPIKey(for: serverID)) ?? nil)?.isEmpty == false
    }

    func testConnection(
        baseURLString: String,
        apiKey: String,
        allowInsecureTLS: Bool,
        existingServerID: UUID? = nil
    ) async throws -> HSServerOverview {
        let effectiveKey: String
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            effectiveKey = try HeadscaleValidation.sanitizeAPIKey(trimmed)
        } else if let existingServerID,
                  let stored = try keychainStore.loadAPIKey(for: existingServerID),
                  !stored.isEmpty {
            effectiveKey = try HeadscaleValidation.sanitizeAPIKey(stored)
        } else {
            throw HeadscaleError.missingAPIKey
        }

        let probeProfile = ServerProfile(
            name: "probe",
            baseURLString: baseURLString,
            allowInsecureTLS: allowInsecureTLS
        )
        let client = try HeadscaleClient(profile: probeProfile, apiKey: effectiveKey)
        return try await client.testConnection()
    }

    // MARK: - Refresh & Auto Polling

    func bootstrap() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--demo-preview")
            || ProcessInfo.processInfo.arguments.contains("--demo-onboarding") {
            return
        }
        #endif
        guard selectedProfile != nil else { return }
        await hydrateFromSnapshot()
        await refreshAll(silent: true)
        startAutoRefresh()
    }

    func startAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled, let self else { break }
                if self.selectedProfile != nil && !self.isMutating {
                    await self.refreshAll(silent: true)
                }
            }
        }
    }

    func stopAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = nil
    }

    func refreshAll(silent: Bool = false) async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--demo-preview") {
            return
        }
        #endif
        guard let profile = selectedProfile else { return }
        if activeClient == nil {
            rebuildActiveClient()
        }
        guard let client = activeClient else {
            lastError = HeadscaleError.missingAPIKey.localizedDescription
            return
        }

        if !silent {
            isLoading = true
        }
        defer { isLoading = false }

        do {
            async let overviewTask = client.fetchOverview()
            async let nodesTask = client.listNodes()
            async let usersTask = client.listUsers()
            async let keysTask = client.listPreAuthKeys(userID: nil)
            async let apiKeysTask = try? client.listAPIKeys()

            let (ov, fetchedNodes, fetchedUsers, fetchedKeys, fetchedAPIKeys) = try await (
                overviewTask,
                nodesTask,
                usersTask,
                keysTask,
                apiKeysTask
            )

            self.overview = ov
            self.nodes = fetchedNodes
            self.users = fetchedUsers
            self.preAuthKeys = fetchedKeys
            if let fetchedAPIKeys {
                self.apiKeys = fetchedAPIKeys
            }
            if ov.capabilities.supportsOAuthClients,
               let fetchedOAuth = try? await client.listOAuthClients() {
                self.oauthClients = fetchedOAuth
            } else if !ov.capabilities.supportsOAuthClients {
                self.oauthClients = []
            }
            self.lastUpdatedAt = Date()
            self.lastError = nil
            self.isOfflineSnapshot = false

            let snapshot = ServerSnapshot(
                serverID: profile.id,
                capturedAt: Date(),
                overview: ov,
                nodes: fetchedNodes,
                users: fetchedUsers,
                preAuthKeys: fetchedKeys
            )
            await snapshotCache.save(snapshot)

            let widgetSummary = TailMeshWidgetSummary.build(
                profile: profile,
                overview: ov,
                nodes: fetchedNodes
            )
            widgetSummaryStore.save(widgetSummary)
            WidgetCenter.shared.reloadAllTimelines()

            if !silent {
                showToast(String(localized: "toast.refreshed_all", defaultValue: "Refreshed all data"), kind: .success)
            }

            Task { [weak self] in
                await self?.probeLatencies()
            }
        } catch {
            let msg = error.localizedDescription
            self.lastError = msg
            if !self.nodes.isEmpty || !self.users.isEmpty {
                self.isOfflineSnapshot = true
            }
            if !silent {
                showToast(String(localized: "toast.refresh_failed", defaultValue: "Refresh failed: \(msg)"), kind: .error)
            }
        }
    }

    func probeLatencies() async {
        guard !isProbingLatency else { return }
        let onlineIPs = nodes.compactMap { node -> String? in
            guard node.online else { return nil }
            return node.ipv4
        }
        guard !onlineIPs.isEmpty else { return }

        isProbingLatency = true
        defer { isProbingLatency = false }

        let measured = await latencyProber.probeAll(ipv4Addresses: onlineIPs)
        for (ip, value) in measured {
            latencies[ip] = value
        }
    }

    // MARK: - Node Actions

    func renameNode(_ node: HSNode, to newName: String) async {
        await performMutation(label: String(localized: "toast.action.rename_node", defaultValue: "Rename \(node.displayName)")) { client in
            _ = try await client.renameNode(id: node.id, newName: newName)
        }
    }

    func approveRoutes(for node: HSNode, routes: [String]) async {
        await performMutation(label: String(localized: "toast.action.update_routes", defaultValue: "Update routes for \(node.displayName)")) { client in
            _ = try await client.setApprovedRoutes(nodeID: node.id, routes: routes)
        }
    }

    func toggleRoute(_ entry: HSRouteEntry, approved: Bool) async {
        guard let node = nodes.first(where: { $0.id == entry.nodeID }) else { return }
        var updated = Set(node.approvedRoutes)
        if approved {
            updated.insert(entry.prefix)
        } else {
            updated.remove(entry.prefix)
        }
        let sortedRoutes = Array(updated).sorted()
        await approveRoutes(for: node, routes: sortedRoutes)
    }

    func approveAllPendingRoutes() async {
        let pendingNodes = nodes.filter { !$0.pendingRoutes.isEmpty }
        guard !pendingNodes.isEmpty else { return }
        await performMutation(label: String(localized: "toast.action.approve_all_routes", defaultValue: "Approve \(pendingRouteCount) pending routes")) { client in
            for node in pendingNodes {
                let merged = Array(Set(node.approvedRoutes).union(node.availableRoutes)).sorted()
                _ = try await client.setApprovedRoutes(nodeID: node.id, routes: merged)
            }
        }
    }

    func setTags(for node: HSNode, tags: [String]) async {
        await performMutation(label: String(localized: "toast.action.update_tags", defaultValue: "Update tags for \(node.displayName)")) { client in
            _ = try await client.setNodeTags(nodeID: node.id, tags: tags)
        }
    }

    func updateExpiry(for node: HSNode, action: NodeExpiryAction) async {
        let label: String
        switch action {
        case .expireNow:
            label = String(localized: "toast.action.expire_node", defaultValue: "Expire \(node.displayName)")
        case .disableExpiry:
            label = String(localized: "toast.action.disable_expiry", defaultValue: "Disable expiry for \(node.displayName)")
        case .setDate:
            label = String(localized: "toast.action.update_expiry", defaultValue: "Update expiry for \(node.displayName)")
        }
        await performMutation(label: label) { client in
            _ = try await client.updateNodeExpiry(nodeID: node.id, action: action)
        }
    }

    func deleteNode(_ node: HSNode) async {
        await performMutation(label: String(localized: "toast.action.delete_node", defaultValue: "Delete node \(node.displayName)")) { client in
            try await client.deleteNode(id: node.id)
        }
    }

    func triggerClientUpdate(for node: HSNode) async {
        await performMutation(label: String(localized: "toast.action.update_client", defaultValue: "Trigger client update for \(node.displayName)")) { client in
            try await client.triggerClientUpdate(nodeID: node.id)
        }
    }

    func setAuthorized(for node: HSNode, authorized: Bool) async {
        let label = authorized
            ? String(localized: "toast.action.authorize_node", defaultValue: "Authorize device \(node.displayName)")
            : String(localized: "toast.action.unauthorize_node", defaultValue: "Unauthorize device \(node.displayName)")
        await performMutation(label: label) { client in
            try await client.setNodeAuthorized(nodeID: node.id, authorized: authorized)
        }
    }

    // MARK: - Pre-Auth Key Actions

    func createPreAuthKey(_ input: CreatePreAuthKeyInput) async throws -> HSPreAuthKey {
        guard let client = activeClient else {
            throw HeadscaleError.missingAPIKey
        }
        isMutating = true
        defer { isMutating = false }
        let created = try await client.createPreAuthKey(input)
        if let serverID = selectedServerID, !created.key.isEmpty, !created.key.contains("***") {
            if let updated = try? secretVault.saveSecret(
                kind: .preAuthKey,
                serverID: serverID,
                keyID: created.id,
                prefix: created.key,
                plaintext: created.key,
                synchronizable: iCloudSyncEnabled
            ) {
                savedKeySecrets = updated
            }
        }
        showToast(String(localized: "toast.preauth_created_saved", defaultValue: "Pre-Auth Key created and saved securely to Keychain"), kind: .success)
        await refreshAll(silent: true)
        return created
    }

    func expirePreAuthKey(_ key: HSPreAuthKey) async {
        await performMutation(label: String(localized: "toast.action.revoke_key", defaultValue: "Revoke key #\(key.id)")) { client in
            try await client.expirePreAuthKey(id: key.id)
        }
    }

    // MARK: - Policy Actions

    func loadPolicy(silent: Bool = false) async {
        guard let profile = selectedProfile, let client = activeClient else { return }
        isLoadingPolicy = true
        defer { isLoadingPolicy = false }
        policyRevisions = await policyRevisionStore.list(serverID: profile.id)
        do {
            let fetched = try await client.getPolicy()
            currentPolicy = fetched
            if !fetched.policy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                policyRevisions = await policyRevisionStore.record(
                    serverID: profile.id,
                    policy: fetched.policy,
                    note: String(localized: "policy.revision.server_sync", defaultValue: "Server sync")
                )
            }
            if !silent {
                showToast(String(localized: "toast.policy_loaded", defaultValue: "Loaded latest ACL policy"), kind: .success)
            }
        } catch {
            if !silent {
                showToast(String(localized: "toast.policy_load_failed", defaultValue: "Failed to load policy: \(error.localizedDescription)"), kind: .error)
            }
        }
    }

    func checkPolicy(_ hujson: String) async throws {
        guard let client = activeClient else { throw HeadscaleError.missingAPIKey }
        try await client.checkPolicy(hujson)
    }

    func savePolicy(_ hujson: String, note: String? = nil) async throws {
        guard let profile = selectedProfile, let client = activeClient else {
            throw HeadscaleError.missingAPIKey
        }
        isMutating = true
        defer { isMutating = false }

        // Always dry-run check first so invalid HuJSON never breaks the tailnet.
        try await client.checkPolicy(hujson)
        let saved = try await client.setPolicy(hujson)
        currentPolicy = saved
        let resolvedNote = note ?? String(localized: "policy.revision.publish_update", defaultValue: "Published update")
        policyRevisions = await policyRevisionStore.record(
            serverID: profile.id,
            policy: saved.policy,
            note: resolvedNote
        )
        showToast(String(localized: "toast.policy_published", defaultValue: "ACL policy validated and published"), kind: .success)
    }

    func reloadPolicyFromFile() async {
        await performMutation(label: String(localized: "toast.action.reload_policy", defaultValue: "Reload policy file")) { client in
            try await client.reloadPolicy()
        }
        await loadPolicy(silent: true)
    }

    // MARK: - Auth Registration & Approval Actions

    func registerAuth(_ input: AuthRegistrationInput) async throws -> HSNode {
        guard let client = activeClient else { throw HeadscaleError.missingAPIKey }
        isMutating = true
        defer { isMutating = false }
        let node = try await client.registerAuth(input)
        showToast(String(localized: "toast.device_registered", defaultValue: "Device “\(node.displayName)” registered"), kind: .success)
        await refreshAll(silent: true)
        return node
    }

    func registerLegacyNodeKey(user: String, key: String) async throws -> HSNode {
        guard let client = activeClient else { throw HeadscaleError.missingAPIKey }
        isMutating = true
        defer { isMutating = false }
        let node = try await client.registerLegacyNodeKey(user: user, key: key)
        showToast(String(localized: "toast.device_registered", defaultValue: "Device “\(node.displayName)” registered"), kind: .success)
        await refreshAll(silent: true)
        return node
    }

    func approveAuth(authID: String) async throws {
        guard let client = activeClient else { throw HeadscaleError.missingAPIKey }
        isMutating = true
        defer { isMutating = false }
        try await client.approveAuth(authID: authID)
        showToast(String(localized: "toast.auth_approved", defaultValue: "Approved auth request"), kind: .success)
        await refreshAll(silent: true)
    }

    func rejectAuth(authID: String) async throws {
        guard let client = activeClient else { throw HeadscaleError.missingAPIKey }
        isMutating = true
        defer { isMutating = false }
        try await client.rejectAuth(authID: authID)
        showToast(String(localized: "toast.auth_rejected", defaultValue: "Rejected auth request"), kind: .info)
        await refreshAll(silent: true)
    }

    // MARK: - API Keys & OAuth Clients Actions

    func createAPIKey(expiration: Date?) async throws -> String {
        guard let client = activeClient else { throw HeadscaleError.missingAPIKey }
        isMutating = true
        defer { isMutating = false }
        let key = try await client.createAPIKey(expiration: expiration)
        if let serverID = selectedServerID, !key.isEmpty {
            if let updated = try? secretVault.saveSecret(
                kind: .apiKey,
                serverID: serverID,
                keyID: nil,
                prefix: key,
                plaintext: key,
                synchronizable: iCloudSyncEnabled
            ) {
                savedKeySecrets = updated
            }
        }
        showToast(String(localized: "toast.apikey_created_saved", defaultValue: "API Key created and saved securely to Keychain"), kind: .success)
        await refreshAll(silent: true)
        return key
    }

    func expireAPIKey(_ key: HSAPIKey) async {
        await performMutation(label: String(localized: "toast.action.expire_apikey", defaultValue: "Expire API Key #\(key.id)")) { client in
            try await client.expireAPIKey(id: key.id, prefix: key.prefix)
        }
    }

    func deleteAPIKey(_ key: HSAPIKey) async {
        await performMutation(label: String(localized: "toast.action.delete_apikey", defaultValue: "Delete API Key #\(key.id)")) { client in
            try await client.deleteAPIKey(id: key.id, prefix: key.prefix)
        }
        removeSavedSecret(kind: .apiKey, keyID: key.id, serverPrefix: key.prefix, silent: true)
    }

    func createOAuthClient(_ input: CreateOAuthClientInput) async throws -> HSOAuthClient {
        guard let client = activeClient else { throw HeadscaleError.missingAPIKey }
        isMutating = true
        defer { isMutating = false }
        let created = try await client.createOAuthClient(input)
        if let serverID = selectedServerID, let secret = created.secret, !secret.isEmpty {
            if let updated = try? secretVault.saveSecret(
                kind: .oauthClient,
                serverID: serverID,
                keyID: created.id,
                prefix: created.id,
                plaintext: secret,
                synchronizable: iCloudSyncEnabled
            ) {
                savedKeySecrets = updated
            }
        }
        showToast(String(localized: "toast.oauth_created_saved", defaultValue: "OAuth Client created and Secret saved securely"), kind: .success)
        await refreshAll(silent: true)
        return created
    }

    func deleteOAuthClient(_ oauthClient: HSOAuthClient) async {
        await performMutation(label: String(localized: "toast.action.revoke_oauth", defaultValue: "Revoke OAuth Client \(oauthClient.id)")) { client in
            try await client.deleteOAuthClient(id: oauthClient.id)
        }
        removeSavedSecret(kind: .oauthClient, keyID: oauthClient.id, serverPrefix: oauthClient.id, silent: true)
    }

    // MARK: - User Actions

    func createUser(_ input: CreateUserInput) async {
        await performMutation(label: String(localized: "toast.action.create_user", defaultValue: "Create user \(input.name)")) { client in
            _ = try await client.createUser(input)
        }
    }

    func renameUser(_ user: HSUser, newName: String) async {
        await performMutation(label: String(localized: "toast.action.rename_user", defaultValue: "Rename user \(user.name)")) { client in
            _ = try await client.renameUser(id: user.id, newName: newName)
        }
    }

    func deleteUser(_ user: HSUser) async {
        await performMutation(label: String(localized: "toast.action.delete_user", defaultValue: "Delete user \(user.name)")) { client in
            try await client.deleteUser(id: user.id)
        }
    }

    // MARK: - iCloud Keychain Sync, Widgets & Deep Links

    func setICloudSyncEnabled(_ enabled: Bool) {
        do {
            let migrated = try keychainStore.migrateKeys(
                for: profiles.map(\.id),
                synchronizable: enabled
            )
            secretVault.migrateAll(for: profiles.map(\.id), synchronizable: enabled)
            profileStore.setICloudSyncEnabled(enabled)
            iCloudSyncEnabled = enabled
            if enabled {
                profileStore.saveProfiles(profiles)
                let merged = profileStore.mergeProfilesFromICloudKVS()
                if merged.count != profiles.count {
                    profiles = merged
                }
                showToast(String(localized: "toast.icloud_sync_enabled", defaultValue: "Enabled iCloud Keychain sync (migrated \(migrated) keys)"), kind: .success)
            } else {
                showToast(String(localized: "toast.icloud_sync_disabled", defaultValue: "Switched to local Keychain only (migrated \(migrated) keys)"), kind: .info)
            }
        } catch {
            showToast(String(localized: "toast.icloud_sync_failed", defaultValue: "Failed to toggle Keychain sync: \(error.localizedDescription)"), kind: .error)
        }
    }

    func syncProfilesFromICloud(silent: Bool = false) {
        guard iCloudSyncEnabled else { return }
        let before = profiles.count
        let merged = profileStore.mergeProfilesFromICloudKVS()
        profiles = merged
        if selectedServerID == nil {
            selectedServerID = profiles.first?.id
            rebuildActiveClient()
        }
        if !silent {
            let added = max(0, merged.count - before)
            showToast(
                added > 0
                    ? String(localized: "toast.icloud_merged_servers", defaultValue: "Merged \(added) servers from iCloud")
                    : String(localized: "toast.icloud_up_to_date", defaultValue: "Cloud server list is up to date"),
                kind: .success
            )
        }
        nodeIconBindings = nodeIconStore.mergeBindingsFromICloud()
        reloadSecretVault()
    }

    // MARK: - Saved Key Secrets Vault (Secondary Viewing & Manual Backfill)

    func reloadSecretVault() {
        guard let serverID = selectedServerID else {
            savedKeySecrets = []
            return
        }
        savedKeySecrets = secretVault.loadAll(for: serverID)
    }

    func savedSecret(for key: HSPreAuthKey) -> String? {
        if let found = KeySecretVault.find(
            in: savedKeySecrets,
            kind: .preAuthKey,
            keyID: key.id,
            serverPrefix: key.key
        ) {
            return found.plaintext
        }
        // Older Headscale versions (< 0.26) may still return full unmasked key directly.
        let trimmed = key.key.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && !trimmed.contains("***") && !trimmed.hasSuffix("…") && trimmed.count >= 32 {
            return trimmed
        }
        return nil
    }

    func savedSecret(for key: HSAPIKey) -> String? {
        if let found = KeySecretVault.find(
            in: savedKeySecrets,
            kind: .apiKey,
            keyID: key.id,
            serverPrefix: key.prefix
        ) {
            return found.plaintext
        }
        // Automatically recognize the API key currently used by TailMesh for this server!
        if let current = activeServerAPIKeyCache,
           SavedKeySecret.plaintext(current, matchesPrefix: key.prefix) {
            return current
        }
        return nil
    }

    func savedSecret(for client: HSOAuthClient) -> String? {
        if let secret = client.secret, !secret.isEmpty {
            return secret
        }
        return KeySecretVault.find(
            in: savedKeySecrets,
            kind: .oauthClient,
            keyID: client.id,
            serverPrefix: client.id
        )?.plaintext
    }

    func saveManualSecret(
        kind: SavedSecretKind,
        keyID: String?,
        serverPrefix: String?,
        plaintext: String
    ) throws {
        guard let serverID = selectedServerID else { throw HeadscaleError.missingAPIKey }
        let trimmed = plaintext.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        savedKeySecrets = try secretVault.saveSecret(
            kind: kind,
            serverID: serverID,
            keyID: keyID,
            prefix: serverPrefix,
            plaintext: trimmed,
            synchronizable: iCloudSyncEnabled
        )
        showToast(String(localized: "toast.secret_saved", defaultValue: "Plaintext encrypted and saved to Keychain for later viewing"), kind: .success)
    }

    func removeSavedSecret(
        kind: SavedSecretKind,
        keyID: String?,
        serverPrefix: String?,
        silent: Bool = false
    ) {
        guard let serverID = selectedServerID else { return }
        if let updated = try? secretVault.removeSecret(
            kind: kind,
            serverID: serverID,
            keyID: keyID,
            serverPrefix: serverPrefix,
            synchronizable: iCloudSyncEnabled
        ) {
            savedKeySecrets = updated
            if !silent {
                showToast(String(localized: "toast.secret_removed", defaultValue: "Removed plaintext backup from local Keychain"), kind: .info)
            }
        }
    }

    // MARK: - Node Custom Icons & Imported Icon Packs

    func nodeIconAssignment(for node: HSNode) -> NodeIconAssignment? {
        guard let serverID = selectedServerID else { return nil }
        let key = NodeIconStore.bindingKey(serverID: serverID, nodeID: node.id)
        return nodeIconBindings[key]
    }

    func setNodeIcon(_ assignment: NodeIconAssignment?, for node: HSNode) {
        setNodeIcon(assignment, forNodes: [node])
    }

    func setNodeIcon(_ assignment: NodeIconAssignment?, forNodes targetNodes: [HSNode]) {
        guard let serverID = selectedServerID, !targetNodes.isEmpty else { return }
        var updated = nodeIconBindings
        for node in targetNodes {
            let key = NodeIconStore.bindingKey(serverID: serverID, nodeID: node.id)
            if let assignment {
                updated[key] = assignment
            } else {
                updated.removeValue(forKey: key)
            }
        }
        nodeIconBindings = updated
        nodeIconStore.saveBindings(updated, syncToICloud: iCloudSyncEnabled)
        if assignment == nil {
            showToast(
                targetNodes.count > 1
                    ? String(localized: "toast.icon_reset_batch", defaultValue: "Restored default icon for \(targetNodes.count) nodes")
                    : String(localized: "toast.icon_reset_single", defaultValue: "Restored smart default icon"),
                kind: .info
            )
        } else {
            showToast(
                targetNodes.count > 1
                    ? String(localized: "toast.icon_updated_batch", defaultValue: "Updated icons for \(targetNodes.count) nodes")
                    : String(localized: "toast.icon_updated_single", defaultValue: "Updated node icon"),
                kind: .success
            )
        }
    }

    func siblingNodes(matchingPrefixOf node: HSNode) -> [HSNode] {
        guard let prefix = SmartNodeIconResolver.siblingPrefix(for: node.displayName)?.lowercased() else {
            return [node]
        }
        return nodes.filter { candidate in
            let lower = candidate.displayName.lowercased()
            return lower == prefix || lower.hasPrefix("\(prefix)-") || lower.hasPrefix("\(prefix)_")
        }
    }

    @discardableResult
    func importIconPack(fromURL rawURL: String, existingID: UUID? = nil) async throws -> ImportedIconPack {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = IconPackParser.resolveURL(trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            throw IconPackError.invalidURL(trimmed)
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw IconPackError.networkFailure(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw IconPackError.networkFailure("HTTP \(http.statusCode)")
        }

        let targetID = existingID ?? iconPacks.first(where: { $0.sourceURL?.caseInsensitiveCompare(trimmed) == .orderedSame })?.id
        let pack = try IconPackParser.parse(data: data, sourceURL: trimmed, existingID: targetID)
        upsertIconPack(pack)
        showToast(String(localized: "toast.icon_pack_imported", defaultValue: "Imported icon pack “\(pack.name)” (\(pack.icons.count) icons)"), kind: .success)
        return pack
    }

    @discardableResult
    func importIconPack(fromJSONData data: Data, sourceURL: String? = nil, fallbackName: String? = nil) throws -> ImportedIconPack {
        let resolvedFallback = fallbackName ?? String(localized: "system.icon_packs.local_default_name", defaultValue: "Local Icon Pack")
        let pack = try IconPackParser.parse(data: data, sourceURL: sourceURL, fallbackName: resolvedFallback)
        upsertIconPack(pack)
        showToast(String(localized: "toast.icon_pack_imported", defaultValue: "Imported icon pack “\(pack.name)” (\(pack.icons.count) icons)"), kind: .success)
        return pack
    }

    @discardableResult
    func refreshIconPack(_ pack: ImportedIconPack) async throws -> ImportedIconPack {
        guard let sourceURL = pack.sourceURL, !sourceURL.isEmpty else {
            throw IconPackError.invalidURL(
                String(localized: "system.icon_packs.no_remote_url", defaultValue: "Locally imported icon packs have no remote URL")
            )
        }
        return try await importIconPack(fromURL: sourceURL, existingID: pack.id)
    }

    func deleteIconPack(_ pack: ImportedIconPack) {
        iconPacks.removeAll { $0.id == pack.id }
        nodeIconStore.savePacks(iconPacks)
        showToast(String(localized: "toast.icon_pack_removed", defaultValue: "Removed icon pack “\(pack.name)”"), kind: .info)
    }

    private func upsertIconPack(_ pack: ImportedIconPack) {
        if let idx = iconPacks.firstIndex(where: { $0.id == pack.id }) {
            iconPacks[idx] = pack
        } else {
            iconPacks.insert(pack, at: 0)
        }
        nodeIconStore.savePacks(iconPacks)
    }

    func reloadWidgetsNow() {
        if let profile = selectedProfile {
            let summary = TailMeshWidgetSummary.build(
                profile: profile,
                overview: overview,
                nodes: nodes
            )
            widgetSummaryStore.save(summary)
        }
        WidgetCenter.shared.reloadAllTimelines()
        showToast(String(localized: "toast.widgets_reloaded", defaultValue: "Requested system refresh for Home & Lock Screen widgets"), kind: .success)
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == TailMeshSharedIdentifiers.urlScheme else { return }
        switch url.host?.lowercased() {
        case "nodes":
            activeSection = .nodes
        case "routes":
            activeSection = .routes
        case "keys":
            activeSection = .keys
        case "policy":
            activeSection = .policy
        case "assistant":
            #if os(iOS)
            presentAssistantSheet = true
            #else
            activeSection = .assistant
            #endif
        case "system":
            activeSection = .system
        case "auth":
            presentAuthRegistrationSheet = true
        default:
            break
        }
    }

    // MARK: - Toast & Clipboard

    func copyToClipboard(_ value: String, label: String) {
        ClipboardHelper.copy(value)
        showToast(String(localized: "toast.copied", defaultValue: "Copied \(label)"), kind: .success)
    }

    func showToast(_ text: String, kind: ToastMessage.Kind = .info) {
        toastDismissTask?.cancel()
        withAnimation(.snappy) {
            toast = ToastMessage(text: text, kind: kind)
        }
        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut) {
                self?.toast = nil
            }
        }
    }

    // MARK: - Internal Helpers

    private func performMutation(
        label: String,
        operation: (HeadscaleClient) async throws -> Void
    ) async {
        guard let client = activeClient else {
            showToast(String(localized: "toast.connect_server_first", defaultValue: "Please connect a Headscale server first"), kind: .error)
            return
        }
        isMutating = true
        defer { isMutating = false }
        do {
            try await operation(client)
            showToast(String(localized: "toast.mutation_success", defaultValue: "\(label) · Succeeded"), kind: .success)
            await refreshAll(silent: true)
        } catch {
            showToast(String(localized: "toast.mutation_failed", defaultValue: "\(label) · Failed: \(error.localizedDescription)"), kind: .error)
        }
    }

    private func rebuildActiveClient() {
        guard let profile = selectedProfile,
              let key = (try? keychainStore.loadAPIKey(for: profile.id)) ?? nil,
              !key.isEmpty else {
            activeClient = nil
            activeServerAPIKeyCache = nil
            return
        }
        activeServerAPIKeyCache = key
        activeClient = try? HeadscaleClient(profile: profile, apiKey: key)
    }

    private func hydrateFromSnapshot() async {
        guard let id = selectedServerID,
              let snapshot = await snapshotCache.load(serverID: id) else {
            return
        }
        self.overview = snapshot.overview
        self.nodes = snapshot.nodes
        self.users = snapshot.users
        self.preAuthKeys = snapshot.preAuthKeys
        self.lastUpdatedAt = snapshot.capturedAt
    }

    private func resetLoadedData() {
        overview = nil
        nodes = []
        users = []
        preAuthKeys = []
        apiKeys = []
        oauthClients = []
        currentPolicy = nil
        policyRevisions = []
        latencies = [:]
        lastError = nil
        isOfflineSnapshot = false
        lastUpdatedAt = nil
    }

    #if DEBUG
    private func seedDebugPreviewData() {
        let now = Date()
        let serverID = UUID()
        let profile = ServerProfile(
            id: serverID,
            name: "Port Maren Mesh",
            baseURLString: "https://hs.internal.example.net",
            badgeColor: .blue
        )
        self.profiles = [profile]
        self.selectedServerID = serverID

        let opsUser = HSUser(id: "1", name: "steve", displayName: "Steve", email: "steve@example.net", createdAt: now.addingTimeInterval(-86400 * 120))
        let infraUser = HSUser(id: "2", name: "infra", displayName: "Infra", createdAt: now.addingTimeInterval(-86400 * 90))
        self.users = [opsUser, infraUser]

        self.overview = HSServerOverview(
            healthy: true,
            databaseConnected: true,
            version: HSVersionInfo(version: "v0.26.1", commit: "8a9bc75", goVersion: "go1.24.2", os: "linux", arch: "amd64"),
            config: HSServerConfigSummary(
                serverURL: "https://hs.internal.example.net",
                baseDomain: "mesh.internal",
                magicDNSEnabled: true,
                policyMode: "database",
                embeddedDERPEnabled: true
            ),
            capabilities: ServerCapabilities(
                supportsV1: true,
                supportsV2: true,
                supportsV0: true,
                supportsConfigEndpoint: true,
                supportsRemoteClientUpdate: true,
                supportsDeviceApproval: true,
                supportsKeyExpiryToggle: true,
                supportsOAuthClients: true,
                supportsPolicyReload: false,
                supportsUserRename: true
            ),
            checkedAt: now
        )

        self.nodes = [
            HSNode(
                id: "1",
                name: "tokyo-edge-01",
                givenName: "tokyo-edge-01",
                user: infraUser,
                ipAddresses: ["100.64.0.1", "fd7a:115c:a1e0::1"],
                online: true,
                lastSeen: now,
                createdAt: now.addingTimeInterval(-86400 * 80),
                registerMethod: .authKey,
                machineKey: "mkey:8a9bc75d48b97b995fb0a",
                nodeKey: "nodekey:3f21e88b09a1c442",
                discoKey: "discokey:77ab91cc0422e",
                approvedRoutes: ["0.0.0.0/0", "::/0", "10.20.0.0/16"],
                availableRoutes: ["0.0.0.0/0", "::/0", "10.20.0.0/16"],
                tags: ["tag:exit", "tag:prod"],
                enrichment: HSNodeEnrichment(
                    fqdn: "tokyo-edge-01.mesh.internal",
                    os: "linux",
                    distroName: "Debian",
                    distroVersion: "12",
                    clientVersion: "1.82.0",
                    authorized: true,
                    keyExpiryDisabled: true,
                    sshEnabled: true,
                    endpoints: ["203.0.113.14:41641"],
                    derpLatencies: [
                        HSDERPLatency(regionName: "Tokyo", latencyMs: 12.4, preferred: true),
                        HSDERPLatency(regionName: "Hong Kong", latencyMs: 38.6, preferred: false),
                        HSDERPLatency(regionName: "Singapore", latencyMs: 74.2, preferred: false)
                    ]
                )
            ),
            HSNode(
                id: "2",
                name: "home-router",
                givenName: "home-router",
                user: infraUser,
                ipAddresses: ["100.64.0.2"],
                online: true,
                lastSeen: now,
                createdAt: now.addingTimeInterval(-86400 * 64),
                registerMethod: .authKey,
                approvedRoutes: ["192.168.10.0/24"],
                availableRoutes: ["192.168.10.0/24", "192.168.20.0/24"],
                tags: ["tag:router"],
                enrichment: HSNodeEnrichment(os: "linux", distroName: "OpenWrt", distroVersion: "24.10", clientVersion: "1.80.3")
            ),
            HSNode(
                id: "3",
                name: "macbook-pro",
                givenName: "macbook-pro",
                user: opsUser,
                ipAddresses: ["100.64.0.8"],
                online: true,
                lastSeen: now,
                createdAt: now.addingTimeInterval(-86400 * 42),
                registerMethod: .cli,
                tags: ["tag:workstation"],
                enrichment: HSNodeEnrichment(os: "macos", clientVersion: "1.82.0")
            ),
            HSNode(
                id: "4",
                name: "nas-synology",
                givenName: "nas-synology",
                user: infraUser,
                ipAddresses: ["100.64.0.11"],
                online: true,
                lastSeen: now,
                createdAt: now.addingTimeInterval(-86400 * 50),
                registerMethod: .authKey,
                tags: ["tag:storage"],
                enrichment: HSNodeEnrichment(os: "linux", distroName: "Synology DSM", clientVersion: "1.80.1")
            ),
            HSNode(
                id: "5",
                name: "sg-relay-02",
                givenName: "sg-relay-02",
                user: infraUser,
                ipAddresses: ["100.64.0.14"],
                online: true,
                lastSeen: now,
                createdAt: now.addingTimeInterval(-86400 * 30),
                registerMethod: .authKey,
                approvedRoutes: [],
                availableRoutes: ["172.16.40.0/24"],
                tags: ["tag:relay"],
                enrichment: HSNodeEnrichment(os: "linux", distroName: "Ubuntu", distroVersion: "24.04", clientVersion: "1.82.0")
            ),
            HSNode(
                id: "6",
                name: "iphone-17-pro",
                givenName: "iphone-17-pro",
                user: opsUser,
                ipAddresses: ["100.64.0.19"],
                online: true,
                lastSeen: now,
                createdAt: now.addingTimeInterval(-86400 * 15),
                registerMethod: .oidc,
                enrichment: HSNodeEnrichment(os: "ios", clientVersion: "1.82.0")
            ),
            HSNode(
                id: "7",
                name: "build-runner-x86",
                givenName: "build-runner-x86",
                user: infraUser,
                ipAddresses: ["100.64.0.24"],
                online: false,
                lastSeen: now.addingTimeInterval(-3600 * 5),
                createdAt: now.addingTimeInterval(-86400 * 28),
                registerMethod: .authKey,
                enrichment: HSNodeEnrichment(os: "linux", distroName: "Debian", distroVersion: "12", clientVersion: "1.78.1")
            )
        ]

        self.latencies = [
            "100.64.0.1": .measured(21.4),
            "100.64.0.2": .measured(8.2),
            "100.64.0.8": .measured(14.6),
            "100.64.0.11": .measured(11.3),
            "100.64.0.14": .measured(68.0),
            "100.64.0.19": .measured(31.8)
        ]

        self.preAuthKeys = [
            HSPreAuthKey(id: "14", user: infraUser, key: "hskey-auth-k92a1f88b3d4e109", reusable: true, ephemeral: false, used: false, expiration: now.addingTimeInterval(86400 * 28), createdAt: now.addingTimeInterval(-86400 * 2), aclTags: ["tag:router"]),
            HSPreAuthKey(id: "13", user: opsUser, key: "hskey-auth-p44c8e21a091f72b", reusable: false, ephemeral: true, used: true, expiration: now.addingTimeInterval(86400 * 7), createdAt: now.addingTimeInterval(-86400 * 5), aclTags: ["tag:workstation"]),
            HSPreAuthKey(id: "11", user: infraUser, key: "hskey-auth-m18d4a77c502e3a1", reusable: false, ephemeral: false, used: false, expiration: now.addingTimeInterval(-86400 * 3), createdAt: now.addingTimeInterval(-86400 * 33), aclTags: ["tag:exit"])
        ]

        self.apiKeys = [
            HSAPIKey(id: "5", prefix: "hskey-api-9f81c2e4", expiration: now.addingTimeInterval(86400 * 76), createdAt: now.addingTimeInterval(-86400 * 14)),
            HSAPIKey(id: "3", prefix: "hskey-api-4b10a7d9", expiration: now.addingTimeInterval(-86400 * 5), createdAt: now.addingTimeInterval(-86400 * 95))
        ]

        self.currentPolicy = HSPolicy(
            policy: """
            // Headscale HuJSON ACL Policy
            {
              "tagOwners": {
                "tag:router": ["infra"],
                "tag:exit": ["infra"],
                "tag:workstation": ["steve"]
              },
              "acls": [
                {
                  "action": "accept",
                  "src": ["steve", "tag:workstation"],
                  "dst": ["*:*"]
                },
                {
                  "action": "accept",
                  "src": ["tag:router"],
                  "dst": ["192.168.10.0/24:*", "10.20.0.0/16:*"]
                }
              ]
            }
            """,
            updatedAt: now.addingTimeInterval(-3600 * 6)
        )
        self.lastUpdatedAt = now
    }
    #endif
}
