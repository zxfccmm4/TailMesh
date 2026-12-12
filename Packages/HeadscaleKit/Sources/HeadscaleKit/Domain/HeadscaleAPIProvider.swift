import Foundation

public struct CreatePreAuthKeyInput: Sendable, Hashable {
    public let userID: String
    public let userName: String?
    public let expiration: Date
    public let reusable: Bool
    public let ephemeral: Bool
    public let aclTags: [String]

    public init(
        userID: String,
        userName: String? = nil,
        expiration: Date,
        reusable: Bool = false,
        ephemeral: Bool = false,
        aclTags: [String] = []
    ) {
        self.userID = userID
        self.userName = userName
        self.expiration = expiration
        self.reusable = reusable
        self.ephemeral = ephemeral
        self.aclTags = aclTags
    }
}

public enum NodeExpiryAction: Sendable, Hashable {
    case expireNow
    case disableExpiry
    case setDate(Date)
}

public struct CreateUserInput: Sendable, Hashable {
    public let name: String
    public let displayName: String?
    public let email: String?

    public init(name: String, displayName: String? = nil, email: String? = nil) {
        self.name = name
        self.displayName = displayName
        self.email = email
    }
}

public struct AuthRegistrationInput: Sendable, Hashable {
    public let authID: String
    public let userID: String
    public let userName: String

    public init(authID: String, userID: String, userName: String) {
        self.authID = authID
        self.userID = userID
        self.userName = userName
    }
}

public struct CreateOAuthClientInput: Sendable, Hashable {
    public let description: String?
    public let scopes: [String]
    public let tags: [String]
    public let expirySeconds: Int?

    public init(
        description: String? = nil,
        scopes: [String],
        tags: [String] = [],
        expirySeconds: Int? = nil
    ) {
        self.description = description
        self.scopes = scopes
        self.tags = tags
        self.expirySeconds = expirySeconds
    }
}

public struct OAuthScopeInfo: Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let summary: String
    public let requiresTags: Bool

    public init(id: String, title: String, summary: String, requiresTags: Bool = false) {
        self.id = id
        self.title = title
        self.summary = summary
        self.requiresTags = requiresTags
    }

    public static var catalog: [OAuthScopeInfo] {
        [
            OAuthScopeInfo(
                id: "auth_keys",
                title: "Auth Keys",
                summary: String(
                    localized: "oauth.scope.auth_keys",
                    defaultValue: "Create and revoke pre-auth keys (recommended for CI/Docker auto-registration)",
                    bundle: .module
                ),
                requiresTags: true
            ),
            OAuthScopeInfo(
                id: "devices:core",
                title: "Devices Core",
                summary: String(
                    localized: "oauth.scope.devices_core",
                    defaultValue: "Read and write node info, tags, authorization, and client updates",
                    bundle: .module
                ),
                requiresTags: false
            ),
            OAuthScopeInfo(
                id: "devices:core:read",
                title: "Devices Read",
                summary: String(
                    localized: "oauth.scope.devices_read",
                    defaultValue: "Read-only access to all nodes and routes",
                    bundle: .module
                ),
                requiresTags: false
            ),
            OAuthScopeInfo(
                id: "devices:routes",
                title: "Devices Routes",
                summary: String(
                    localized: "oauth.scope.devices_routes",
                    defaultValue: "Read and write subnet and exit node routes",
                    bundle: .module
                ),
                requiresTags: false
            ),
            OAuthScopeInfo(
                id: "policy_file",
                title: "ACL Policy",
                summary: String(
                    localized: "oauth.scope.policy_file",
                    defaultValue: "Read, write, and validate ACL policy files",
                    bundle: .module
                ),
                requiresTags: false
            ),
            OAuthScopeInfo(
                id: "policy_file:read",
                title: "ACL Policy Read",
                summary: String(
                    localized: "oauth.scope.policy_file_read",
                    defaultValue: "Read-only access to ACL policy",
                    bundle: .module
                ),
                requiresTags: false
            ),
            OAuthScopeInfo(
                id: "oauth_keys",
                title: "OAuth Clients",
                summary: String(
                    localized: "oauth.scope.oauth_keys",
                    defaultValue: "Manage OAuth client credentials",
                    bundle: .module
                ),
                requiresTags: false
            ),
            OAuthScopeInfo(
                id: "all:read",
                title: "All Read",
                summary: String(
                    localized: "oauth.scope.all_read",
                    defaultValue: "Full read-only access",
                    bundle: .module
                ),
                requiresTags: false
            ),
            OAuthScopeInfo(
                id: "all",
                title: "All Write",
                summary: String(
                    localized: "oauth.scope.all",
                    defaultValue: "Full read and write admin access",
                    bundle: .module
                ),
                requiresTags: false
            )
        ]
    }
}

public protocol HeadscaleAPIProvider: Sendable {
    func fetchOverview() async throws -> HSServerOverview
    func listNodes() async throws -> [HSNode]
    func renameNode(id: String, newName: String) async throws -> HSNode
    func setApprovedRoutes(nodeID: String, routes: [String]) async throws -> HSNode
    func setNodeTags(nodeID: String, tags: [String]) async throws -> HSNode
    func updateNodeExpiry(nodeID: String, action: NodeExpiryAction) async throws -> HSNode
    func deleteNode(id: String) async throws
    func triggerClientUpdate(nodeID: String) async throws
    func setNodeAuthorized(nodeID: String, authorized: Bool) async throws

    func listUsers() async throws -> [HSUser]
    func createUser(_ input: CreateUserInput) async throws -> HSUser
    func renameUser(id: String, newName: String) async throws -> HSUser
    func deleteUser(id: String) async throws

    func listPreAuthKeys(userID: String?) async throws -> [HSPreAuthKey]
    func createPreAuthKey(_ input: CreatePreAuthKeyInput) async throws -> HSPreAuthKey
    func expirePreAuthKey(id: String) async throws
    func deletePreAuthKey(id: String) async throws

    func registerAuth(_ input: AuthRegistrationInput) async throws -> HSNode
    func registerLegacyNodeKey(user: String, key: String) async throws -> HSNode
    func approveAuth(authID: String) async throws
    func rejectAuth(authID: String) async throws

    func listAPIKeys() async throws -> [HSAPIKey]
    func createAPIKey(expiration: Date?) async throws -> String
    func expireAPIKey(id: String, prefix: String) async throws
    func deleteAPIKey(id: String, prefix: String) async throws

    func listOAuthClients() async throws -> [HSOAuthClient]
    func createOAuthClient(_ input: CreateOAuthClientInput) async throws -> HSOAuthClient
    func deleteOAuthClient(id: String) async throws

    func getPolicy() async throws -> HSPolicy
    func checkPolicy(_ hujson: String) async throws
    func setPolicy(_ hujson: String) async throws -> HSPolicy
    func reloadPolicy() async throws
}

// MARK: - Input Validation & Command Builder

public enum HeadscaleValidation {
    /// Cleans accidental `Authorization:`, `Bearer `, surrounding quotes, and whitespace/newlines,
    /// and rejects obviously wrong key types (Pre-Auth keys or masked prefixes).
    public static func sanitizeAPIKey(_ raw: String) throws -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.lowercased().hasPrefix("authorization:") {
            cleaned = String(cleaned.dropFirst("authorization:".count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if cleaned.lowercased().hasPrefix("bearer ") {
            cleaned = String(cleaned.dropFirst("bearer ".count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if (cleaned.hasPrefix("\"") && cleaned.hasSuffix("\"")) ||
           (cleaned.hasPrefix("'") && cleaned.hasSuffix("'")), cleaned.count >= 2 {
            cleaned.removeFirst()
            cleaned.removeLast()
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !cleaned.isEmpty else {
            throw HeadscaleError.missingAPIKey
        }
        if cleaned.hasPrefix("hskey-auth-") || cleaned.hasPrefix("tskey-auth-") {
            throw HeadscaleError.validationFailed(
                String(
                    localized: "validation.preauth_as_apikey",
                    defaultValue: "Pre-Auth Key detected; an API Key (starting with hskey-api-) is required for administration",
                    bundle: .module
                )
            )
        }
        if cleaned.contains("***") || cleaned.contains("…") {
            throw HeadscaleError.validationFailed(
                String(
                    localized: "validation.masked_apikey",
                    defaultValue: "Masked key prefix (containing ***) detected; please paste the full plaintext API Key",
                    bundle: .module
                )
            )
        }
        return cleaned
    }

    public static func validateNodeName(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^[A-Za-z0-9%._~-]{1,63}$"#
        guard trimmed.range(of: pattern, options: .regularExpression) != nil else {
            throw HeadscaleError.validationFailed(
                String(
                    localized: "validation.node_name",
                    defaultValue: "Node names may only contain letters, digits, and % . _ ~ - (1–63 characters)",
                    bundle: .module
                )
            )
        }
        return trimmed
    }

    public static func validateUsername(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^[a-z0-9][a-z0-9._-]{0,62}$"#
        guard trimmed.range(of: pattern, options: .regularExpression) != nil else {
            throw HeadscaleError.validationFailed(
                String(
                    localized: "validation.username",
                    defaultValue: "Usernames may only contain lowercase letters, digits, and . _ -, starting with a letter or digit",
                    bundle: .module
                )
            )
        }
        return trimmed
    }

    public static func normalizeAndValidateTags(_ raw: String) throws -> [String] {
        let separators = CharacterSet(charactersIn: ", \t\n")
        let parts = raw
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return try normalizeAndValidateTagList(parts)
    }

    public static func normalizeAndValidateTagList(_ rawTags: [String]) throws -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        let pattern = #"^tag:[A-Za-z0-9][A-Za-z0-9._-]{0,62}$"#
        for item in rawTags {
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let normalized = trimmed.hasPrefix("tag:") ? trimmed : "tag:\(trimmed)"
            guard normalized.range(of: pattern, options: .regularExpression) != nil else {
                throw HeadscaleError.validationFailed(
                    String(
                        localized: "validation.invalid_tag",
                        defaultValue: "Invalid tag format (must match tag:xxx): \(normalized)",
                        bundle: .module
                    )
                )
            }
            if seen.insert(normalized).inserted {
                result.append(normalized)
            }
        }
        return result
    }

    public static func buildTailscaleUpCommand(
        serverURL: String,
        authKey: String,
        advertiseTags: [String] = []
    ) -> String {
        let normalizedURL = ServerProfile.normalizeBaseURL(serverURL)
        var parts = [
            "tailscale up",
            "--login-server=\(normalizedURL)",
            "--authkey=\(authKey)"
        ]
        if !advertiseTags.isEmpty {
            parts.append("--advertise-tags=\(advertiseTags.joined(separator: ","))")
        }
        return parts.joined(separator: " ")
    }
}

// MARK: - Date Coding Helpers

public enum HeadscaleDateParser {
    public static func parse(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        // Ignore Go zero timestamps
        if raw.hasPrefix("0001-01-01") { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: raw) {
            return date
        }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: raw)
    }

    public static func formatRFC3339(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}
