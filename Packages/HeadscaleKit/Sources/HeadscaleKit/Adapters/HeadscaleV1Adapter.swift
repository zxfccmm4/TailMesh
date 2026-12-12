import Foundation

/// Adapter for Headscale `/api/v1/*` (supports v0.25–v0.29.x and 0.30.0-dev builds like d9bf885).
struct HeadscaleV1Adapter: Sendable {
    private let transport: HTTPTransport

    init(transport: HTTPTransport) {
        self.transport = transport
    }

    // MARK: - Health & Config

    func checkHealth() async throws -> Bool {
        let out: V1HealthResponse = try await transport.request(method: "GET", path: "/api/v1/health")
        return out.databaseConnectivity ?? true
    }

    func fetchConfigYAML() async throws -> HSServerConfigSummary {
        let response = try await transport.sendRaw(
            method: "GET",
            path: "/api/v1/config",
            queryItems: [URLQueryItem(name: "docs", value: "false")],
            accept: "application/yaml, text/plain, */*"
        )
        guard (200...299).contains(response.statusCode) else {
            throw HeadscaleError.fromHTTPResponse(statusCode: response.statusCode, data: response.data)
        }
        let text = String(data: response.data, encoding: .utf8) ?? ""
        return ServerConfigParser.parseYAML(text)
    }

    // MARK: - Nodes

    func listNodes() async throws -> [HSNode] {
        let out: V1ListNodesResponse = try await transport.request(method: "GET", path: "/api/v1/node")
        return (out.nodes ?? []).map { $0.toDomain() }
    }

    func renameNode(id: String, newName: String) async throws -> HSNode {
        let validated = try HeadscaleValidation.validateNodeName(newName)
        let encoded = validated.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? validated
        let out: V1NodeResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/node/\(id)/rename/\(encoded)"
        )
        return out.node.toDomain()
    }

    func setApprovedRoutes(nodeID: String, routes: [String]) async throws -> HSNode {
        let out: V1NodeResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/node/\(nodeID)/approve_routes",
            body: V1SetApprovedRoutesBody(routes: routes)
        )
        return out.node.toDomain()
    }

    func setNodeTags(nodeID: String, tags: [String]) async throws -> HSNode {
        let validated = try HeadscaleValidation.normalizeAndValidateTagList(tags)
        let out: V1NodeResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/node/\(nodeID)/tags",
            body: V1SetTagsBody(tags: validated)
        )
        return out.node.toDomain()
    }

    func updateNodeExpiry(nodeID: String, action: NodeExpiryAction) async throws -> HSNode {
        let body: V1ExpireNodeBody
        switch action {
        case .expireNow:
            body = V1ExpireNodeBody(expiry: nil, disableExpiry: nil)
        case .disableExpiry:
            body = V1ExpireNodeBody(expiry: nil, disableExpiry: true)
        case .setDate(let date):
            body = V1ExpireNodeBody(expiry: HeadscaleDateParser.formatRFC3339(date), disableExpiry: false)
        }
        let out: V1NodeResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/node/\(nodeID)/expire",
            body: body
        )
        return out.node.toDomain()
    }

    func deleteNode(id: String) async throws {
        try await transport.requestNoContent(method: "DELETE", path: "/api/v1/node/\(id)")
    }

    // MARK: - Users

    func listUsers() async throws -> [HSUser] {
        let out: V1ListUsersResponse = try await transport.request(method: "GET", path: "/api/v1/user")
        return (out.users ?? []).map { $0.toDomain() }
    }

    func createUser(_ input: CreateUserInput) async throws -> HSUser {
        let validatedName = try HeadscaleValidation.validateUsername(input.name)
        let body = V1CreateUserBody(
            name: validatedName,
            displayName: input.displayName?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
            email: input.email?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        )
        let out: V1UserResponse = try await transport.request(method: "POST", path: "/api/v1/user", body: body)
        return out.user.toDomain()
    }

    func renameUser(id: String, newName: String) async throws -> HSUser {
        let validatedName = try HeadscaleValidation.validateUsername(newName)
        let encoded = validatedName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? validatedName
        let out: V1UserResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/user/\(id)/rename/\(encoded)"
        )
        return out.user.toDomain()
    }

    func deleteUser(id: String) async throws {
        try await transport.requestNoContent(method: "DELETE", path: "/api/v1/user/\(id)")
    }

    // MARK: - Pre-Auth Keys

    func listPreAuthKeys(userID: String?) async throws -> [HSPreAuthKey] {
        let query = userID.flatMap { $0.isEmpty ? nil : [URLQueryItem(name: "user", value: $0)] } ?? []
        let out: V1ListPreAuthKeysResponse = try await transport.request(
            method: "GET",
            path: "/api/v1/preauthkey",
            queryItems: query
        )
        return (out.preAuthKeys ?? []).map { $0.toDomain() }
    }

    func createPreAuthKey(_ input: CreatePreAuthKeyInput) async throws -> HSPreAuthKey {
        let normalizedTags = try HeadscaleValidation.normalizeAndValidateTagList(input.aclTags)
        let body = V1CreatePreAuthKeyBody(
            user: input.userID,
            reusable: input.reusable,
            ephemeral: input.ephemeral,
            expiration: HeadscaleDateParser.formatRFC3339(input.expiration),
            aclTags: normalizedTags.isEmpty ? nil : normalizedTags
        )
        let out: V1PreAuthKeyResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/preauthkey",
            body: body
        )
        return out.preAuthKey.toDomain()
    }

    func expirePreAuthKey(id: String) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/v1/preauthkey/expire",
            body: V1ExpirePreAuthKeyBody(id: id)
        )
    }

    func deletePreAuthKey(id: String) async throws {
        try await transport.requestNoContent(
            method: "DELETE",
            path: "/api/v1/preauthkey",
            queryItems: [URLQueryItem(name: "id", value: id)]
        )
    }

    // MARK: - Auth & Registration

    func registerAuth(_ input: AuthRegistrationInput) async throws -> HSNode {
        let out: V1NodeResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/auth/register",
            body: V1AuthRegisterBody(authId: input.authID, user: input.userName)
        )
        return out.node.toDomain()
    }

    func registerLegacyNodeKey(user: String, key: String) async throws -> HSNode {
        let out: V1NodeResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/node/register",
            queryItems: [
                URLQueryItem(name: "user", value: user),
                URLQueryItem(name: "key", value: key)
            ]
        )
        return out.node.toDomain()
    }

    func approveAuth(authID: String) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/v1/auth/approve",
            body: V1AuthIDBody(authId: authID)
        )
    }

    func rejectAuth(authID: String) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/v1/auth/reject",
            body: V1AuthIDBody(authId: authID)
        )
    }

    // MARK: - API Keys

    func listAPIKeys() async throws -> [HSAPIKey] {
        let out: V1ListAPIKeysResponse = try await transport.request(method: "GET", path: "/api/v1/apikey")
        return (out.apiKeys ?? []).map { $0.toDomain() }
    }

    func createAPIKey(expiration: Date?) async throws -> String {
        let body = V1CreateAPIKeyBody(expiration: expiration.map { HeadscaleDateParser.formatRFC3339($0) })
        let out: V1CreateAPIKeyResponse = try await transport.request(
            method: "POST",
            path: "/api/v1/apikey",
            body: body
        )
        return out.apiKey
    }

    func expireAPIKey(id: String, prefix: String) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/v1/apikey/expire",
            body: V1ExpireAPIKeyBody(id: id.nilIfEmpty, prefix: prefix.nilIfEmpty)
        )
    }

    func deleteAPIKey(id: String, prefix: String) async throws {
        let encodedPrefix = prefix.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? prefix
        let query = id.isEmpty ? [] : [URLQueryItem(name: "id", value: id)]
        try await transport.requestNoContent(
            method: "DELETE",
            path: "/api/v1/apikey/\(encodedPrefix)",
            queryItems: query
        )
    }

    // MARK: - Policy

    func getPolicy() async throws -> HSPolicy {
        let out: V1PolicyResponse = try await transport.request(method: "GET", path: "/api/v1/policy")
        return HSPolicy(policy: out.policy ?? "", updatedAt: HeadscaleDateParser.parse(out.updatedAt))
    }

    func checkPolicy(_ hujson: String) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/v1/policy/check",
            body: V1PolicyBody(policy: hujson)
        )
    }

    func setPolicy(_ hujson: String) async throws -> HSPolicy {
        let out: V1PolicyResponse = try await transport.request(
            method: "PUT",
            path: "/api/v1/policy",
            body: V1PolicyBody(policy: hujson)
        )
        return HSPolicy(policy: out.policy ?? hujson, updatedAt: HeadscaleDateParser.parse(out.updatedAt))
    }
}

// MARK: - V1 Wire Models

private struct V1HealthResponse: Decodable {
    let databaseConnectivity: Bool?
}

private struct V1ListNodesResponse: Decodable {
    let nodes: [V1Node]?
}

private struct V1NodeResponse: Decodable {
    let node: V1Node
}

private struct V1ListUsersResponse: Decodable {
    let users: [V1User]?
}

private struct V1UserResponse: Decodable {
    let user: V1User
}

private struct V1ListPreAuthKeysResponse: Decodable {
    let preAuthKeys: [V1PreAuthKey]?
}

private struct V1PreAuthKeyResponse: Decodable {
    let preAuthKey: V1PreAuthKey
}

private struct V1User: Decodable {
    let id: FlexibleStringID
    let name: String?
    let displayName: String?
    let email: String?
    let profilePicUrl: String?
    let provider: String?
    let providerId: String?
    let createdAt: String?

    func toDomain() -> HSUser {
        HSUser(
            id: id.value,
            name: name ?? "",
            displayName: displayName?.nilIfEmpty,
            email: email?.nilIfEmpty,
            profilePicURL: profilePicUrl?.nilIfEmpty,
            provider: provider?.nilIfEmpty,
            providerID: providerId?.nilIfEmpty,
            createdAt: HeadscaleDateParser.parse(createdAt)
        )
    }
}

private struct V1PreAuthKey: Decodable {
    let id: FlexibleStringID
    let user: V1User?
    let key: String?
    let reusable: Bool?
    let ephemeral: Bool?
    let used: Bool?
    let expiration: String?
    let createdAt: String?
    let aclTags: [String]?

    func toDomain() -> HSPreAuthKey {
        HSPreAuthKey(
            id: id.value,
            user: user?.toDomain(),
            key: key ?? "",
            reusable: reusable ?? false,
            ephemeral: ephemeral ?? false,
            used: used ?? false,
            expiration: HeadscaleDateParser.parse(expiration),
            createdAt: HeadscaleDateParser.parse(createdAt),
            aclTags: aclTags ?? []
        )
    }
}

private struct V1Node: Decodable {
    let id: FlexibleStringID
    let machineKey: String?
    let nodeKey: String?
    let discoKey: String?
    let ipAddresses: [String]?
    let name: String?
    let givenName: String?
    let user: V1User?
    let lastSeen: String?
    let expiry: String?
    let preAuthKey: V1PreAuthKey?
    let createdAt: String?
    let registerMethod: String?
    let online: Bool?
    let ephemeral: Bool?
    let approvedRoutes: [String]?
    let availableRoutes: [String]?
    let subnetRoutes: [String]?
    let tags: [String]?

    func toDomain() -> HSNode {
        HSNode(
            id: id.value,
            name: name ?? "",
            givenName: givenName ?? "",
            user: user?.toDomain(),
            ipAddresses: ipAddresses ?? [],
            online: online ?? false,
            ephemeral: ephemeral ?? false,
            lastSeen: HeadscaleDateParser.parse(lastSeen),
            expiry: HeadscaleDateParser.parse(expiry),
            createdAt: HeadscaleDateParser.parse(createdAt),
            registerMethod: HSRegisterMethod(rawString: registerMethod),
            machineKey: machineKey ?? "",
            nodeKey: nodeKey ?? "",
            discoKey: discoKey ?? "",
            preAuthKey: preAuthKey?.toDomain(),
            approvedRoutes: approvedRoutes ?? [],
            availableRoutes: availableRoutes ?? [],
            subnetRoutes: subnetRoutes ?? [],
            tags: tags ?? []
        )
    }
}

private struct V1SetApprovedRoutesBody: Encodable {
    let routes: [String]
}

private struct V1SetTagsBody: Encodable {
    let tags: [String]
}

private struct V1ExpireNodeBody: Encodable {
    let expiry: String?
    let disableExpiry: Bool?
}

private struct V1CreateUserBody: Encodable {
    let name: String
    let displayName: String?
    let email: String?
}

private struct V1CreatePreAuthKeyBody: Encodable {
    let user: String
    let reusable: Bool
    let ephemeral: Bool
    let expiration: String
    let aclTags: [String]?
}

private struct V1ExpirePreAuthKeyBody: Encodable {
    let id: String
}

private struct V1PolicyBody: Encodable {
    let policy: String
}

private struct V1PolicyResponse: Decodable {
    let policy: String?
    let updatedAt: String?
}

private struct V1AuthRegisterBody: Encodable {
    let authId: String
    let user: String
}

private struct V1AuthIDBody: Encodable {
    let authId: String
}

private struct V1ListAPIKeysResponse: Decodable {
    let apiKeys: [V1APIKey]?
}

private struct V1APIKey: Decodable {
    let id: FlexibleStringID
    let prefix: String?
    let expiration: String?
    let createdAt: String?
    let lastSeen: String?

    func toDomain() -> HSAPIKey {
        HSAPIKey(
            id: id.value,
            prefix: prefix ?? "",
            expiration: HeadscaleDateParser.parse(expiration),
            createdAt: HeadscaleDateParser.parse(createdAt),
            lastSeen: HeadscaleDateParser.parse(lastSeen)
        )
    }
}

private struct V1CreateAPIKeyBody: Encodable {
    let expiration: String?
}

private struct V1CreateAPIKeyResponse: Decodable {
    let apiKey: String
}

private struct V1ExpireAPIKeyBody: Encodable {
    let id: String?
    let prefix: String?
}

extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
