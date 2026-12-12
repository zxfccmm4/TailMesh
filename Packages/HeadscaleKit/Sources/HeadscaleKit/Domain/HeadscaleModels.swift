import Foundation

// MARK: - API Generation & Capabilities

public enum HeadscaleAPIGeneration: String, Sendable, Hashable, Codable {
    case v1Only = "v1"
    case v1WithV2 = "v1+v2"
    case v0Native = "headscale/v0"
    case v0WithV2 = "headscale/v0+v2"
}

public struct ServerCapabilities: Sendable, Hashable, Codable {
    public var supportsV1: Bool
    public var supportsV2: Bool
    public var supportsV0: Bool
    public var supportsConfigEndpoint: Bool
    public var supportsRemoteClientUpdate: Bool
    public var supportsDeviceApproval: Bool
    public var supportsKeyExpiryToggle: Bool
    public var supportsOAuthClients: Bool
    public var supportsPolicyReload: Bool
    public var supportsUserRename: Bool

    public init(
        supportsV1: Bool = false,
        supportsV2: Bool = false,
        supportsV0: Bool = false,
        supportsConfigEndpoint: Bool = false,
        supportsRemoteClientUpdate: Bool = false,
        supportsDeviceApproval: Bool = false,
        supportsKeyExpiryToggle: Bool = false,
        supportsOAuthClients: Bool = false,
        supportsPolicyReload: Bool = false,
        supportsUserRename: Bool = true
    ) {
        self.supportsV1 = supportsV1
        self.supportsV2 = supportsV2
        self.supportsV0 = supportsV0
        self.supportsConfigEndpoint = supportsConfigEndpoint
        self.supportsRemoteClientUpdate = supportsRemoteClientUpdate
        self.supportsDeviceApproval = supportsDeviceApproval
        self.supportsKeyExpiryToggle = supportsKeyExpiryToggle
        self.supportsOAuthClients = supportsOAuthClients
        self.supportsPolicyReload = supportsPolicyReload
        self.supportsUserRename = supportsUserRename
    }

    public var generation: HeadscaleAPIGeneration {
        switch (supportsV0, supportsV2) {
        case (true, true): return .v0WithV2
        case (true, false): return .v0Native
        case (false, true): return .v1WithV2
        case (false, false): return .v1Only
        }
    }

    public var preferredPrimaryAPI: String {
        supportsV0 ? "headscale/v0" : "v1"
    }
}

// MARK: - Server Info & Runtime Config

public struct HSVersionInfo: Sendable, Hashable, Codable {
    public let version: String
    public let commit: String?
    public let buildTime: Date?
    public let goVersion: String?
    public let os: String?
    public let arch: String?
    public let dirty: Bool?

    public init(
        version: String,
        commit: String? = nil,
        buildTime: Date? = nil,
        goVersion: String? = nil,
        os: String? = nil,
        arch: String? = nil,
        dirty: Bool? = nil
    ) {
        self.version = version
        self.commit = commit
        self.buildTime = buildTime
        self.goVersion = goVersion
        self.os = os
        self.arch = arch
        self.dirty = dirty
    }

    public var shortCommit: String? {
        guard let commit, !commit.isEmpty else { return nil }
        return String(commit.prefix(7))
    }

    public var displayVersion: String {
        if version.hasPrefix("v0.0.0-"), let shortCommit {
            return "dev-\(shortCommit)"
        }
        return version
    }
}

public struct HSServerConfigSummary: Sendable, Hashable, Codable {
    public var serverURL: String?
    public var baseDomain: String?
    public var magicDNSEnabled: Bool?
    public var policyMode: String?
    public var embeddedDERPEnabled: Bool?

    public init(
        serverURL: String? = nil,
        baseDomain: String? = nil,
        magicDNSEnabled: Bool? = nil,
        policyMode: String? = nil,
        embeddedDERPEnabled: Bool? = nil
    ) {
        self.serverURL = serverURL
        self.baseDomain = baseDomain
        self.magicDNSEnabled = magicDNSEnabled
        self.policyMode = policyMode
        self.embeddedDERPEnabled = embeddedDERPEnabled
    }
}

public struct HSServerOverview: Sendable, Hashable, Codable {
    public let healthy: Bool
    public let databaseConnected: Bool?
    public let version: HSVersionInfo?
    public let config: HSServerConfigSummary?
    public let capabilities: ServerCapabilities
    public let checkedAt: Date

    public init(
        healthy: Bool,
        databaseConnected: Bool? = nil,
        version: HSVersionInfo? = nil,
        config: HSServerConfigSummary? = nil,
        capabilities: ServerCapabilities,
        checkedAt: Date = Date()
    ) {
        self.healthy = healthy
        self.databaseConnected = databaseConnected
        self.version = version
        self.config = config
        self.capabilities = capabilities
        self.checkedAt = checkedAt
    }
}

// MARK: - User

public struct HSUser: Sendable, Hashable, Identifiable, Codable {
    public let id: String
    public let name: String
    public let displayName: String?
    public let email: String?
    public let profilePicURL: String?
    public let provider: String?
    public let providerID: String?
    public let createdAt: Date?

    public init(
        id: String,
        name: String,
        displayName: String? = nil,
        email: String? = nil,
        profilePicURL: String? = nil,
        provider: String? = nil,
        providerID: String? = nil,
        createdAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.displayName = displayName
        self.email = email
        self.profilePicURL = profilePicURL
        self.provider = provider
        self.providerID = providerID
        self.createdAt = createdAt
    }

    public var primaryLabel: String {
        if !name.isEmpty { return name }
        if let displayName, !displayName.isEmpty { return displayName }
        return "#\(id)"
    }
}

// MARK: - Pre-Auth Key

public enum HSKeyStatus: String, Sendable, Hashable, Codable {
    case active
    case used
    case expired
}

public struct HSPreAuthKey: Sendable, Hashable, Identifiable, Codable {
    public let id: String
    public let user: HSUser?
    public let key: String
    public let reusable: Bool
    public let ephemeral: Bool
    public let used: Bool
    public let expiration: Date?
    public let createdAt: Date?
    public let aclTags: [String]

    public init(
        id: String,
        user: HSUser? = nil,
        key: String,
        reusable: Bool,
        ephemeral: Bool,
        used: Bool,
        expiration: Date? = nil,
        createdAt: Date? = nil,
        aclTags: [String] = []
    ) {
        self.id = id
        self.user = user
        self.key = key
        self.reusable = reusable
        self.ephemeral = ephemeral
        self.used = used
        self.expiration = expiration
        self.createdAt = createdAt
        self.aclTags = aclTags
    }

    public func status(now: Date = Date()) -> HSKeyStatus {
        if let expiration, expiration < now {
            return .expired
        }
        if used && !reusable {
            return .used
        }
        return .active
    }

    public var displayPrefix: String {
        if key.count <= 24 { return key }
        return String(key.prefix(24)) + "…"
    }
}

// MARK: - Node & Enrichment

public enum HSNodeStatus: String, Sendable, Hashable, Codable {
    case online
    case offline
    case expired
}

public enum HSRegisterMethod: String, Sendable, Hashable, Codable {
    case authKey = "REGISTER_METHOD_AUTH_KEY"
    case cli = "REGISTER_METHOD_CLI"
    case oidc = "REGISTER_METHOD_OIDC"
    case unspecified = "REGISTER_METHOD_UNSPECIFIED"

    public init(rawString: String?) {
        switch rawString?.uppercased() {
        case "REGISTER_METHOD_AUTH_KEY", "AUTH_KEY", "AUTHKEY":
            self = .authKey
        case "REGISTER_METHOD_CLI", "CLI":
            self = .cli
        case "REGISTER_METHOD_OIDC", "OIDC":
            self = .oidc
        default:
            self = .unspecified
        }
    }

    public var localizedLabel: String {
        switch self {
        case .authKey:
            return String(localized: "register_method.auth_key", defaultValue: "Auth Key", bundle: .module)
        case .cli:
            return "CLI"
        case .oidc:
            return "OIDC"
        case .unspecified:
            return String(localized: "register_method.unknown", defaultValue: "Unknown", bundle: .module)
        }
    }
}

public struct HSDERPLatency: Sendable, Hashable, Codable {
    public let regionName: String
    public let latencyMs: Double
    public let preferred: Bool

    public init(regionName: String, latencyMs: Double, preferred: Bool) {
        self.regionName = regionName
        self.latencyMs = latencyMs
        self.preferred = preferred
    }
}

public struct HSNodeEnrichment: Sendable, Hashable, Codable {
    public let fqdn: String?
    public let os: String?
    public let distroName: String?
    public let distroVersion: String?
    public let clientVersion: String?
    public let updateAvailable: Bool
    public let authorized: Bool
    public let keyExpiryDisabled: Bool
    public let sshEnabled: Bool
    public let endpoints: [String]
    public let derpLatencies: [HSDERPLatency]

    public init(
        fqdn: String? = nil,
        os: String? = nil,
        distroName: String? = nil,
        distroVersion: String? = nil,
        clientVersion: String? = nil,
        updateAvailable: Bool = false,
        authorized: Bool = true,
        keyExpiryDisabled: Bool = false,
        sshEnabled: Bool = false,
        endpoints: [String] = [],
        derpLatencies: [HSDERPLatency] = []
    ) {
        self.fqdn = fqdn
        self.os = os
        self.distroName = distroName
        self.distroVersion = distroVersion
        self.clientVersion = clientVersion
        self.updateAvailable = updateAvailable
        self.authorized = authorized
        self.keyExpiryDisabled = keyExpiryDisabled
        self.sshEnabled = sshEnabled
        self.endpoints = endpoints
        self.derpLatencies = derpLatencies
    }

    public var preferredDERP: HSDERPLatency? {
        derpLatencies.first(where: \.preferred) ?? derpLatencies.min(by: { $0.latencyMs < $1.latencyMs })
    }

    public var shortClientVersion: String? {
        guard let clientVersion, !clientVersion.isEmpty else { return nil }
        return clientVersion.split(separator: "-").first.map(String.init) ?? clientVersion
    }

    public var osDisplayName: String? {
        if let distroName, !distroName.isEmpty {
            if let distroVersion, !distroVersion.isEmpty {
                return "\(distroName) \(distroVersion)"
            }
            return distroName
        }
        guard let os, !os.isEmpty else { return nil }
        switch os.lowercased() {
        case "ios": return "iOS"
        case "macos": return "macOS"
        case "ipados": return "iPadOS"
        case "tvos": return "tvOS"
        case "linux": return "Linux"
        case "windows": return "Windows"
        case "android": return "Android"
        default: return os
        }
    }
}

public struct HSNode: Sendable, Hashable, Identifiable, Codable {
    public let id: String
    public let name: String
    public let givenName: String
    public let user: HSUser?
    public let ipAddresses: [String]
    public let online: Bool
    public let ephemeral: Bool
    public let lastSeen: Date?
    public let expiry: Date?
    public let createdAt: Date?
    public let registerMethod: HSRegisterMethod
    public let machineKey: String
    public let nodeKey: String
    public let discoKey: String
    public let preAuthKey: HSPreAuthKey?
    public let approvedRoutes: [String]
    public let availableRoutes: [String]
    public let subnetRoutes: [String]
    public let tags: [String]
    public var enrichment: HSNodeEnrichment?

    public init(
        id: String,
        name: String,
        givenName: String,
        user: HSUser? = nil,
        ipAddresses: [String] = [],
        online: Bool = false,
        ephemeral: Bool = false,
        lastSeen: Date? = nil,
        expiry: Date? = nil,
        createdAt: Date? = nil,
        registerMethod: HSRegisterMethod = .unspecified,
        machineKey: String = "",
        nodeKey: String = "",
        discoKey: String = "",
        preAuthKey: HSPreAuthKey? = nil,
        approvedRoutes: [String] = [],
        availableRoutes: [String] = [],
        subnetRoutes: [String] = [],
        tags: [String] = [],
        enrichment: HSNodeEnrichment? = nil
    ) {
        self.id = id
        self.name = name
        self.givenName = givenName
        self.user = user
        self.ipAddresses = ipAddresses
        self.online = online
        self.ephemeral = ephemeral
        self.lastSeen = lastSeen
        self.expiry = expiry
        self.createdAt = createdAt
        self.registerMethod = registerMethod
        self.machineKey = machineKey
        self.nodeKey = nodeKey
        self.discoKey = discoKey
        self.preAuthKey = preAuthKey
        self.approvedRoutes = approvedRoutes
        self.availableRoutes = availableRoutes
        self.subnetRoutes = subnetRoutes
        self.tags = tags
        self.enrichment = enrichment
    }

    public var displayName: String {
        if !givenName.isEmpty { return givenName }
        if !name.isEmpty { return name }
        return "node-\(id)"
    }

    public var ipv4: String? {
        ipAddresses.first { !$0.contains(":") }
    }

    public var ipv6: String? {
        ipAddresses.first { $0.contains(":") }
    }

    public func isExpired(now: Date = Date()) -> Bool {
        if enrichment?.keyExpiryDisabled == true { return false }
        guard let expiry else { return false }
        return expiry < now
    }

    public func status(now: Date = Date()) -> HSNodeStatus {
        if isExpired(now: now) { return .expired }
        return online ? .online : .offline
    }

    public var pendingRoutes: [String] {
        let approvedSet = Set(approvedRoutes)
        return availableRoutes.filter { !approvedSet.contains($0) }
    }

    public var allKnownRoutes: [String] {
        var result = availableRoutes
        let existing = Set(availableRoutes)
        for route in approvedRoutes where !existing.contains(route) {
            result.append(route)
        }
        return result
    }

    public var isExitNode: Bool {
        approvedRoutes.contains("0.0.0.0/0") || approvedRoutes.contains("::/0")
    }

    public var hasPendingExitNode: Bool {
        let pending = pendingRoutes
        return pending.contains("0.0.0.0/0") || pending.contains("::/0")
    }

    public var hasAnyRoutes: Bool {
        !availableRoutes.isEmpty || !approvedRoutes.isEmpty
    }

    public var userLabel: String {
        user?.primaryLabel ?? "—"
    }

    public func magicDNSName(baseDomain: String?) -> String? {
        if let fqdn = enrichment?.fqdn, !fqdn.isEmpty {
            return fqdn.hasSuffix(".") ? String(fqdn.dropLast()) : fqdn
        }
        guard let baseDomain, !baseDomain.isEmpty else { return nil }
        return "\(displayName).\(baseDomain)"
    }
}

// MARK: - Aggregated Route Entry (Routes Center)

public struct HSRouteEntry: Sendable, Hashable, Identifiable {
    public let nodeID: String
    public let nodeName: String
    public let nodeOnline: Bool
    public let nodeIPv4: String?
    public let userLabel: String
    public let prefix: String
    public let isApproved: Bool
    public let isAvailable: Bool

    public var id: String { "\(nodeID)::\(prefix)" }

    public var isExitRoute: Bool {
        prefix == "0.0.0.0/0" || prefix == "::/0"
    }

    public var isPending: Bool {
        isAvailable && !isApproved
    }

    public init(
        nodeID: String,
        nodeName: String,
        nodeOnline: Bool,
        nodeIPv4: String?,
        userLabel: String,
        prefix: String,
        isApproved: Bool,
        isAvailable: Bool
    ) {
        self.nodeID = nodeID
        self.nodeName = nodeName
        self.nodeOnline = nodeOnline
        self.nodeIPv4 = nodeIPv4
        self.userLabel = userLabel
        self.prefix = prefix
        self.isApproved = isApproved
        self.isAvailable = isAvailable
    }
}

// MARK: - API Key, OAuth Client & Policy

public struct HSAPIKey: Sendable, Hashable, Identifiable, Codable {
    public let id: String
    public let prefix: String
    public let expiration: Date?
    public let createdAt: Date?
    public let lastSeen: Date?

    public init(
        id: String,
        prefix: String,
        expiration: Date? = nil,
        createdAt: Date? = nil,
        lastSeen: Date? = nil
    ) {
        self.id = id
        self.prefix = prefix
        self.expiration = expiration
        self.createdAt = createdAt
        self.lastSeen = lastSeen
    }

    public func isExpired(now: Date = Date()) -> Bool {
        guard let expiration else { return false }
        return expiration < now
    }
}

public struct HSOAuthClient: Sendable, Hashable, Identifiable, Codable {
    public let id: String
    public let description: String?
    public let scopes: [String]
    public let tags: [String]
    /// Present only immediately after creation; omitted on list/get.
    public let secret: String?
    public let createdAt: Date?
    public let expiresAt: Date?
    public let revokedAt: Date?
    public let invalid: Bool

    public init(
        id: String,
        description: String? = nil,
        scopes: [String] = [],
        tags: [String] = [],
        secret: String? = nil,
        createdAt: Date? = nil,
        expiresAt: Date? = nil,
        revokedAt: Date? = nil,
        invalid: Bool = false
    ) {
        self.id = id
        self.description = description
        self.scopes = scopes
        self.tags = tags
        self.secret = secret
        self.createdAt = createdAt
        self.expiresAt = expiresAt
        self.revokedAt = revokedAt
        self.invalid = invalid
    }

    public func isActive(now: Date = Date()) -> Bool {
        if invalid || revokedAt != nil { return false }
        if let expiresAt, expiresAt < now { return false }
        return true
    }

    /// Converts `hskey-client-...` to `tskey-client-...?baseURL=...` as required by Tailscale clients & GitHub Actions.
    public func tailscaleClientAuthKey(
        serverURL: String,
        ephemeral: Bool = false,
        preauthorized: Bool = true
    ) -> String? {
        guard let secret, !secret.isEmpty else { return nil }
        let aliased = secret.hasPrefix("hskey-client-")
            ? "tskey-client-" + secret.dropFirst("hskey-client-".count)
            : secret
        let normalizedURL = ServerProfile.normalizeBaseURL(serverURL)
        var params = ["baseURL=\(normalizedURL)"]
        if !ephemeral {
            params.append("ephemeral=false")
        }
        if preauthorized {
            params.append("preauthorized=true")
        }
        return "\(aliased)?\(params.joined(separator: "&"))"
    }
}

public struct HSPolicy: Sendable, Hashable, Codable {
    public let policy: String
    public let updatedAt: Date?

    public init(policy: String, updatedAt: Date? = nil) {
        self.policy = policy
        self.updatedAt = updatedAt
    }
}

public struct HSPolicyRevision: Sendable, Hashable, Identifiable, Codable {
    public let id: UUID
    public let serverID: UUID
    public let policy: String
    public let savedAt: Date
    public let note: String

    public init(
        id: UUID = UUID(),
        serverID: UUID,
        policy: String,
        savedAt: Date = Date(),
        note: String
    ) {
        self.id = id
        self.serverID = serverID
        self.policy = policy
        self.savedAt = savedAt
        self.note = note
    }
}

// MARK: - Snapshot for Offline Cache

public struct ServerSnapshot: Sendable, Codable {
    public let serverID: UUID
    public let capturedAt: Date
    public let overview: HSServerOverview?
    public let nodes: [HSNode]
    public let users: [HSUser]
    public let preAuthKeys: [HSPreAuthKey]

    public init(
        serverID: UUID,
        capturedAt: Date = Date(),
        overview: HSServerOverview?,
        nodes: [HSNode],
        users: [HSUser],
        preAuthKeys: [HSPreAuthKey]
    ) {
        self.serverID = serverID
        self.capturedAt = capturedAt
        self.overview = overview
        self.nodes = nodes
        self.users = users
        self.preAuthKeys = preAuthKeys
    }
}
