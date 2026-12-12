import Foundation

/// High-level Headscale client that probes server API generations (`v1`, `v2`, `headscale/v0`),
/// routes CRUD calls to the best adapter, and automatically enriches nodes with v2 device metadata.
public actor HeadscaleClient: HeadscaleAPIProvider {
    private let transport: HTTPTransport
    private let v1: HeadscaleV1Adapter
    private let v2: HeadscaleV2Enricher
    private let v0: HeadscaleV0Adapter
    private var cachedCapabilities: ServerCapabilities?

    public init(
        profile: ServerProfile,
        apiKey: String,
        sessionConfiguration: URLSessionConfiguration? = nil
    ) throws {
        guard let url = profile.baseURL else {
            throw HeadscaleError.invalidURL(profile.baseURLString)
        }
        let transport = HTTPTransport(
            baseURL: url,
            apiKey: apiKey,
            allowInsecureTLS: profile.allowInsecureTLS,
            sessionConfiguration: sessionConfiguration
        )
        self.transport = transport
        self.v1 = HeadscaleV1Adapter(transport: transport)
        self.v2 = HeadscaleV2Enricher(transport: transport)
        self.v0 = HeadscaleV0Adapter(transport: transport)
    }

    public init(
        baseURL: URL,
        apiKey: String,
        allowInsecureTLS: Bool = false,
        sessionConfiguration: URLSessionConfiguration? = nil
    ) {
        let transport = HTTPTransport(
            baseURL: baseURL,
            apiKey: apiKey,
            allowInsecureTLS: allowInsecureTLS,
            sessionConfiguration: sessionConfiguration
        )
        self.transport = transport
        self.v1 = HeadscaleV1Adapter(transport: transport)
        self.v2 = HeadscaleV2Enricher(transport: transport)
        self.v0 = HeadscaleV0Adapter(transport: transport)
    }

    // MARK: - Capability Probe & Overview

    public func probeCapabilities(forceRefresh: Bool = false) async -> ServerCapabilities {
        if !forceRefresh, let cachedCapabilities {
            return cachedCapabilities
        }

        async let v0OpenAPI = transport.probeStatus(path: "/api/headscale/v0/openapi.json", authenticated: false)
        async let v2OpenAPI = transport.probeStatus(path: "/api/v2/openapi.json", authenticated: false)
        async let v1OpenAPI = transport.probeStatus(path: "/api/v1/openapi.json", authenticated: false)
        async let v1Health = transport.probeStatus(path: "/api/v1/health", authenticated: true)
        async let v0Health = transport.probeStatus(path: "/api/headscale/v0/health", authenticated: true)

        let (v0Spec, v2Spec, v1Spec, v1H, v0H) = await (v0OpenAPI, v2OpenAPI, v1OpenAPI, v1Health, v0Health)

        let hasV0 = (v0Spec == 200) || (v0H == 200)
        let hasV2 = (v2Spec == 200)
        // Older Headscale (<= 0.29) serves /api/v1/health without /api/v1/openapi.json.
        let hasV1 = (v1Spec == 200) || (v1H == 200) || (!hasV0)

        let caps = ServerCapabilities(
            supportsV1: hasV1,
            supportsV2: hasV2,
            supportsV0: hasV0,
            supportsConfigEndpoint: hasV0 || (v1Spec == 200),
            supportsRemoteClientUpdate: hasV0 || hasV2,
            supportsDeviceApproval: hasV0 || hasV2,
            supportsKeyExpiryToggle: hasV0 || hasV2 || hasV1,
            supportsOAuthClients: hasV0 || hasV2,
            supportsPolicyReload: hasV0,
            supportsUserRename: hasV0 || hasV1
        )
        self.cachedCapabilities = caps
        return caps
    }

    public func fetchOverview() async throws -> HSServerOverview {
        let caps = await probeCapabilities(forceRefresh: true)

        async let healthHTTP = transport.probeStatus(path: "/health", authenticated: false)
        async let versionResult = fetchVersionInfo()
        async let dbHealthResult = checkDatabaseHealth(caps: caps)
        async let configResult = fetchConfigSummary(caps: caps)

        let (healthCode, versionInfo, dbHealth, configSummary) = await (
            healthHTTP,
            versionResult,
            dbHealthResult,
            configResult
        )

        // Verify auth actually works if /api/v1/health or /api/headscale/v0/health failed with 401/403
        if case .failure(let err as HeadscaleError) = dbHealth {
            if case .unauthorized = err { throw err }
            if case .forbidden = err { throw err }
        }

        let dbConnected = try? dbHealth.get()
        let isHealthy = (healthCode == 200) || (dbConnected == true)

        return HSServerOverview(
            healthy: isHealthy,
            databaseConnected: dbConnected,
            version: versionInfo,
            config: configSummary,
            capabilities: caps,
            checkedAt: Date()
        )
    }

    /// Validates both connectivity and API Key authenticity before saving a server profile.
    public func testConnection() async throws -> HSServerOverview {
        let overview = try await fetchOverview()
        // Force an authenticated read to ensure the API key is accepted.
        _ = try await listUsers()
        return overview
    }

    // MARK: - Nodes

    public func listNodes() async throws -> [HSNode] {
        let caps = await probeCapabilities()

        let baseNodes: [HSNode]
        if caps.supportsV0 {
            baseNodes = try await v0.listNodes()
        } else {
            baseNodes = try await v1.listNodes()
        }

        guard caps.supportsV2 else {
            return baseNodes
        }

        // Enrich with /api/v2 device details (OS, clientVersion, updateAvailable, DERP latency).
        // Best-effort so a partial v2 failure never blocks core node management.
        guard let enrichments = try? await v2.fetchDeviceEnrichments() else {
            return baseNodes
        }

        return baseNodes.map { node in
            var copy = node
            copy.enrichment = enrichments[node.id]
            return copy
        }
    }

    public func renameNode(id: String, newName: String) async throws -> HSNode {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.renameNode(id: id, newName: newName)
        }
        return try await v1.renameNode(id: id, newName: newName)
    }

    public func setApprovedRoutes(nodeID: String, routes: [String]) async throws -> HSNode {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.setApprovedRoutes(nodeID: nodeID, routes: routes)
        }
        return try await v1.setApprovedRoutes(nodeID: nodeID, routes: routes)
    }

    public func setNodeTags(nodeID: String, tags: [String]) async throws -> HSNode {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.setNodeTags(nodeID: nodeID, tags: tags)
        }
        return try await v1.setNodeTags(nodeID: nodeID, tags: tags)
    }

    public func updateNodeExpiry(nodeID: String, action: NodeExpiryAction) async throws -> HSNode {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.updateNodeExpiry(nodeID: nodeID, action: action)
        }
        if case .disableExpiry = action, caps.supportsV2 {
            // Try v1 first; if an older v1 doesn't honor disableExpiry, also set v2 keyExpiryDisabled.
            let updated = try await v1.updateNodeExpiry(nodeID: nodeID, action: .disableExpiry)
            try? await v2.setKeyExpiryDisabled(nodeID: nodeID, disabled: true)
            return updated
        }
        return try await v1.updateNodeExpiry(nodeID: nodeID, action: action)
    }

    public func deleteNode(id: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.deleteNode(id: id)
        } else {
            try await v1.deleteNode(id: id)
        }
    }

    public func triggerClientUpdate(nodeID: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.triggerClientUpdate(nodeID: nodeID)
        } else if caps.supportsV2 {
            try await v2.triggerClientUpdate(nodeID: nodeID)
        } else {
            throw HeadscaleError.unsupportedOperation(
                String(
                    localized: "capability.remote_update_unsupported",
                    defaultValue: "Remote client updates require Headscale 0.30+ (API v2 or headscale/v0)",
                    bundle: .module
                )
            )
        }
    }

    public func setNodeAuthorized(nodeID: String, authorized: Bool) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.setNodeAuthorized(nodeID: nodeID, authorized: authorized)
        } else if caps.supportsV2 {
            try await v2.setAuthorized(nodeID: nodeID, authorized: authorized)
        } else {
            throw HeadscaleError.unsupportedOperation(
                String(
                    localized: "capability.device_approval_unsupported",
                    defaultValue: "Device authorization requires Headscale 0.30+ (API v2 or headscale/v0)",
                    bundle: .module
                )
            )
        }
    }

    // MARK: - Users

    public func listUsers() async throws -> [HSUser] {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.listUsers()
        }
        return try await v1.listUsers()
    }

    public func createUser(_ input: CreateUserInput) async throws -> HSUser {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.createUser(input)
        }
        return try await v1.createUser(input)
    }

    public func renameUser(id: String, newName: String) async throws -> HSUser {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.renameUser(id: id, newName: newName)
        }
        return try await v1.renameUser(id: id, newName: newName)
    }

    public func deleteUser(id: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.deleteUser(id: id)
        } else {
            try await v1.deleteUser(id: id)
        }
    }

    // MARK: - Pre-Auth Keys

    public func listPreAuthKeys(userID: String? = nil) async throws -> [HSPreAuthKey] {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.listPreAuthKeys(userID: userID)
        }
        return try await v1.listPreAuthKeys(userID: userID)
    }

    public func createPreAuthKey(_ input: CreatePreAuthKeyInput) async throws -> HSPreAuthKey {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.createPreAuthKey(input)
        }
        return try await v1.createPreAuthKey(input)
    }

    public func expirePreAuthKey(id: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.revokePreAuthKey(id: id)
        } else {
            try await v1.expirePreAuthKey(id: id)
        }
    }

    public func deletePreAuthKey(id: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.revokePreAuthKey(id: id)
        } else {
            try await v1.deletePreAuthKey(id: id)
        }
    }

    // MARK: - Auth Requests & Registration

    public func registerAuth(_ input: AuthRegistrationInput) async throws -> HSNode {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.registerAuth(input)
        }
        return try await v1.registerAuth(input)
    }

    public func registerLegacyNodeKey(user: String, key: String) async throws -> HSNode {
        let caps = await probeCapabilities()
        if caps.supportsV1 {
            return try await v1.registerLegacyNodeKey(user: user, key: key)
        }
        throw HeadscaleError.unsupportedOperation(
            String(
                localized: "capability.legacy_nodekey_unsupported",
                defaultValue: "Legacy nodekey registration is only supported on API v1 servers",
                bundle: .module
            )
        )
    }

    public func approveAuth(authID: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.approveAuth(authID: authID)
        } else {
            try await v1.approveAuth(authID: authID)
        }
    }

    public func rejectAuth(authID: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.rejectAuth(authID: authID)
        } else {
            try await v1.rejectAuth(authID: authID)
        }
    }

    // MARK: - API Keys

    public func listAPIKeys() async throws -> [HSAPIKey] {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.listAPIKeys()
        }
        return try await v1.listAPIKeys()
    }

    public func createAPIKey(expiration: Date?) async throws -> String {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.createAPIKey(expiration: expiration)
        }
        return try await v1.createAPIKey(expiration: expiration)
    }

    public func expireAPIKey(id: String, prefix: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.revokeAPIKey(id: id.isEmpty ? prefix : id)
        } else {
            try await v1.expireAPIKey(id: id, prefix: prefix)
        }
    }

    public func deleteAPIKey(id: String, prefix: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.revokeAPIKey(id: id.isEmpty ? prefix : id)
        } else {
            try await v1.deleteAPIKey(id: id, prefix: prefix)
        }
    }

    // MARK: - OAuth Clients

    public func listOAuthClients() async throws -> [HSOAuthClient] {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.listOAuthClients()
        }
        if caps.supportsV2 {
            return try await v2.listOAuthClients()
        }
        throw HeadscaleError.unsupportedOperation(
            String(
                localized: "capability.oauth_unsupported",
                defaultValue: "OAuth Clients require Headscale 0.30+ (API v2 or headscale/v0)",
                bundle: .module
            )
        )
    }

    public func createOAuthClient(_ input: CreateOAuthClientInput) async throws -> HSOAuthClient {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.createOAuthClient(input)
        }
        if caps.supportsV2 {
            return try await v2.createOAuthClient(input)
        }
        throw HeadscaleError.unsupportedOperation(
            String(
                localized: "capability.oauth_unsupported",
                defaultValue: "OAuth Clients require Headscale 0.30+ (API v2 or headscale/v0)",
                bundle: .module
            )
        )
    }

    public func deleteOAuthClient(id: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.revokeOAuthClient(id: id)
        } else if caps.supportsV2 {
            try await v2.deleteOAuthClient(id: id)
        } else {
            throw HeadscaleError.unsupportedOperation(
            String(
                localized: "capability.oauth_unsupported",
                defaultValue: "OAuth Clients require Headscale 0.30+ (API v2 or headscale/v0)",
                bundle: .module
            )
        )
        }
    }

    // MARK: - Policy

    public func getPolicy() async throws -> HSPolicy {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.getPolicy()
        }
        return try await v1.getPolicy()
    }

    public func checkPolicy(_ hujson: String) async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.checkPolicy(hujson)
        } else {
            try await v1.checkPolicy(hujson)
        }
    }

    public func setPolicy(_ hujson: String) async throws -> HSPolicy {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            return try await v0.setPolicy(hujson)
        }
        return try await v1.setPolicy(hujson)
    }

    public func reloadPolicy() async throws {
        let caps = await probeCapabilities()
        if caps.supportsV0 {
            try await v0.reloadPolicy()
        } else {
            throw HeadscaleError.unsupportedOperation(
                String(
                    localized: "capability.policy_reload_unsupported",
                    defaultValue: "Reloading policy files online requires the headscale/v0 API",
                    bundle: .module
                )
            )
        }
    }

    // MARK: - Private Helpers

    private func fetchVersionInfo() async -> HSVersionInfo? {
        guard let raw = try? await transport.sendRaw(method: "GET", path: "/version", authenticated: false),
              (200...299).contains(raw.statusCode) else {
            return nil
        }
        if let decoded = try? JSONDecoder().decode(VersionWirePayload.self, from: raw.data) {
            return HSVersionInfo(
                version: decoded.version ?? "unknown",
                commit: decoded.commit?.nilIfEmpty,
                buildTime: HeadscaleDateParser.parse(decoded.buildTime),
                goVersion: decoded.go?.version?.nilIfEmpty,
                os: decoded.go?.os?.nilIfEmpty,
                arch: decoded.go?.arch?.nilIfEmpty,
                dirty: decoded.dirty
            )
        }
        if let plain = String(data: raw.data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !plain.isEmpty {
            return HSVersionInfo(version: plain)
        }
        return nil
    }

    private func checkDatabaseHealth(caps: ServerCapabilities) async -> Result<Bool, Error> {
        do {
            if caps.supportsV0 {
                return .success(try await v0.checkHealth())
            } else {
                return .success(try await v1.checkHealth())
            }
        } catch {
            return .failure(error)
        }
    }

    private func fetchConfigSummary(caps: ServerCapabilities) async -> HSServerConfigSummary? {
        guard caps.supportsConfigEndpoint else { return nil }
        if caps.supportsV0 {
            return try? await v0.fetchConfigYAML()
        }
        return try? await v1.fetchConfigYAML()
    }
}

private struct VersionWirePayload: Decodable {
    struct GoInfo: Decodable {
        let version: String?
        let os: String?
        let arch: String?
    }

    let version: String?
    let commit: String?
    let buildTime: String?
    let go: GoInfo?
    let dirty: Bool?
}
