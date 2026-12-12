import Foundation

/// Adapter for Headscale's next-generation `/api/headscale/v0/*` API (main branch Dec 2026+ / 0.30 final+).
struct HeadscaleV0Adapter: Sendable {
    private let transport: HTTPTransport

    init(transport: HTTPTransport) {
        self.transport = transport
    }

    func checkHealth() async throws -> Bool {
        let out: V0HealthResponse = try await transport.request(method: "GET", path: "/api/headscale/v0/health")
        return out.databaseConnectivity ?? true
    }

    func fetchConfigYAML() async throws -> HSServerConfigSummary {
        let response = try await transport.sendRaw(
            method: "GET",
            path: "/api/headscale/v0/config",
            accept: "application/yaml, application/json, text/plain, */*"
        )
        guard (200...299).contains(response.statusCode) else {
            throw HeadscaleError.fromHTTPResponse(statusCode: response.statusCode, data: response.data)
        }
        if let json = try? JSONSerialization.jsonObject(with: response.data) as? [String: Any] {
            let dns = json["dns"] as? [String: Any]
            let policy = json["policy"] as? [String: Any]
            let derp = json["derp"] as? [String: Any]
            let derpServer = derp?["server"] as? [String: Any]
            return HSServerConfigSummary(
                serverURL: json["serverUrl"] as? String ?? json["server_url"] as? String,
                baseDomain: dns?["baseDomain"] as? String ?? dns?["base_domain"] as? String,
                magicDNSEnabled: dns?["magicDns"] as? Bool ?? dns?["magic_dns"] as? Bool,
                policyMode: policy?["mode"] as? String,
                embeddedDERPEnabled: derpServer?["enabled"] as? Bool
            )
        }
        let text = String(data: response.data, encoding: .utf8) ?? ""
        return ServerConfigParser.parseYAML(text)
    }

    func listNodes() async throws -> [HSNode] {
        var all: [HSNode] = []
        var pageToken: String?
        repeat {
            var query: [URLQueryItem] = []
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            let page: V0NodesPage = try await transport.request(
                method: "GET",
                path: "/api/headscale/v0/nodes",
                queryItems: query
            )
            all.append(contentsOf: (page.nodes ?? []).map { $0.toDomain() })
            pageToken = page.nextPageToken?.nilIfEmpty
        } while pageToken != nil
        return all
    }

    func renameNode(id: String, newName: String) async throws -> HSNode {
        let validated = try HeadscaleValidation.validateNodeName(newName)
        let out: V0Node = try await transport.request(
            method: "PATCH",
            path: "/api/headscale/v0/nodes/\(id)",
            body: V0PatchNodeNameBody(name: validated),
            contentType: "application/merge-patch+json"
        )
        return out.toDomain()
    }

    func setApprovedRoutes(nodeID: String, routes: [String]) async throws -> HSNode {
        let out: V0Node = try await transport.request(
            method: "PUT",
            path: "/api/headscale/v0/nodes/\(nodeID)/routes",
            body: V0RoutesBody(routes: routes)
        )
        return out.toDomain()
    }

    func setNodeTags(nodeID: String, tags: [String]) async throws -> HSNode {
        let validated = try HeadscaleValidation.normalizeAndValidateTagList(tags)
        let out: V0Node = try await transport.request(
            method: "PUT",
            path: "/api/headscale/v0/nodes/\(nodeID)/tags",
            body: V0TagsBody(tags: validated)
        )
        return out.toDomain()
    }

    func updateNodeExpiry(nodeID: String, action: NodeExpiryAction) async throws -> HSNode {
        switch action {
        case .expireNow:
            let out: V0Node = try await transport.request(
                method: "POST",
                path: "/api/headscale/v0/nodes/\(nodeID)/expire"
            )
            return out.toDomain()
        case .disableExpiry:
            let out: V0Node = try await transport.request(
                method: "PATCH",
                path: "/api/headscale/v0/nodes/\(nodeID)",
                body: V0PatchNodeExpiryNullBody(),
                contentType: "application/merge-patch+json"
            )
            return out.toDomain()
        case .setDate(let date):
            let out: V0Node = try await transport.request(
                method: "PATCH",
                path: "/api/headscale/v0/nodes/\(nodeID)",
                body: V0PatchNodeExpiryBody(expiry: HeadscaleDateParser.formatRFC3339(date)),
                contentType: "application/merge-patch+json"
            )
            return out.toDomain()
        }
    }

    func deleteNode(id: String) async throws {
        try await transport.requestNoContent(method: "DELETE", path: "/api/headscale/v0/nodes/\(id)")
    }

    func triggerClientUpdate(nodeID: String) async throws {
        try await transport.requestNoContent(method: "POST", path: "/api/headscale/v0/nodes/\(nodeID)/update-client")
    }

    func setNodeAuthorized(nodeID: String, authorized: Bool) async throws {
        try await transport.requestNoContent(
            method: "PUT",
            path: "/api/headscale/v0/nodes/\(nodeID)/approval",
            body: V0ApprovalBody(approved: authorized)
        )
    }

    func listUsers() async throws -> [HSUser] {
        var all: [HSUser] = []
        var pageToken: String?
        repeat {
            var query: [URLQueryItem] = []
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            let page: V0UsersPage = try await transport.request(
                method: "GET",
                path: "/api/headscale/v0/users",
                queryItems: query
            )
            all.append(contentsOf: (page.users ?? []).map { $0.toDomain() })
            pageToken = page.nextPageToken?.nilIfEmpty
        } while pageToken != nil
        return all
    }

    func createUser(_ input: CreateUserInput) async throws -> HSUser {
        let validatedName = try HeadscaleValidation.validateUsername(input.name)
        let out: V0User = try await transport.request(
            method: "POST",
            path: "/api/headscale/v0/users",
            body: V0CreateUserBody(
                name: validatedName,
                displayName: input.displayName?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                email: input.email?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            )
        )
        return out.toDomain()
    }

    func renameUser(id: String, newName: String) async throws -> HSUser {
        let validatedName = try HeadscaleValidation.validateUsername(newName)
        let out: V0User = try await transport.request(
            method: "PATCH",
            path: "/api/headscale/v0/users/\(id)",
            body: V0PatchUserNameBody(name: validatedName),
            contentType: "application/merge-patch+json"
        )
        return out.toDomain()
    }

    func deleteUser(id: String) async throws {
        try await transport.requestNoContent(method: "DELETE", path: "/api/headscale/v0/users/\(id)")
    }

    func listPreAuthKeys(userID: String?) async throws -> [HSPreAuthKey] {
        var all: [HSPreAuthKey] = []
        var pageToken: String?
        repeat {
            var query: [URLQueryItem] = []
            if let userID, !userID.isEmpty { query.append(URLQueryItem(name: "userId", value: userID)) }
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            let page: V0AuthKeysPage = try await transport.request(
                method: "GET",
                path: "/api/headscale/v0/auth-keys",
                queryItems: query
            )
            all.append(contentsOf: (page.authKeys ?? []).map { $0.toDomain() })
            pageToken = page.nextPageToken?.nilIfEmpty
        } while pageToken != nil
        return all
    }

    func createPreAuthKey(_ input: CreatePreAuthKeyInput) async throws -> HSPreAuthKey {
        let normalizedTags = try HeadscaleValidation.normalizeAndValidateTagList(input.aclTags)
        let body = V0CreateAuthKeyBody(
            userId: normalizedTags.isEmpty ? input.userID : nil,
            tags: normalizedTags.isEmpty ? nil : normalizedTags,
            reusable: input.reusable,
            ephemeral: input.ephemeral,
            expiry: HeadscaleDateParser.formatRFC3339(input.expiration)
        )
        let out: V0AuthKey = try await transport.request(
            method: "POST",
            path: "/api/headscale/v0/auth-keys",
            body: body
        )
        return out.toDomain()
    }

    func revokePreAuthKey(id: String) async throws {
        try await transport.requestNoContent(method: "DELETE", path: "/api/headscale/v0/auth-keys/\(id)")
    }

    // MARK: - Auth Requests

    func registerAuth(_ input: AuthRegistrationInput) async throws -> HSNode {
        let out: V0Node = try await transport.request(
            method: "POST",
            path: "/api/headscale/v0/auth-requests/\(input.authID)/register",
            body: V0AuthRegisterBody(userId: input.userID)
        )
        return out.toDomain()
    }

    func approveAuth(authID: String) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/headscale/v0/auth-requests/\(authID)/approve"
        )
    }

    func rejectAuth(authID: String) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/headscale/v0/auth-requests/\(authID)/reject"
        )
    }

    // MARK: - API Keys

    func listAPIKeys() async throws -> [HSAPIKey] {
        var all: [HSAPIKey] = []
        var pageToken: String?
        repeat {
            var query: [URLQueryItem] = []
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            let page: V0APIKeysPage = try await transport.request(
                method: "GET",
                path: "/api/headscale/v0/api-keys",
                queryItems: query
            )
            all.append(contentsOf: (page.apiKeys ?? []).map { $0.toDomain() })
            pageToken = page.nextPageToken?.nilIfEmpty
        } while pageToken != nil
        return all
    }

    func createAPIKey(expiration: Date?) async throws -> String {
        let body = V0CreateAPIKeyBody(expiry: expiration.map { HeadscaleDateParser.formatRFC3339($0) })
        let out: V0CreateAPIKeyResponse = try await transport.request(
            method: "POST",
            path: "/api/headscale/v0/api-keys",
            body: body
        )
        return out.key ?? out.apiKey ?? ""
    }

    func revokeAPIKey(id: String) async throws {
        try await transport.requestNoContent(method: "DELETE", path: "/api/headscale/v0/api-keys/\(id)")
    }

    // MARK: - OAuth Clients

    func listOAuthClients() async throws -> [HSOAuthClient] {
        var all: [HSOAuthClient] = []
        var pageToken: String?
        repeat {
            var query: [URLQueryItem] = []
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            let page: V0OAuthClientsPage = try await transport.request(
                method: "GET",
                path: "/api/headscale/v0/oauth-clients",
                queryItems: query
            )
            all.append(contentsOf: (page.oauthClients ?? []).map { $0.toDomain() })
            pageToken = page.nextPageToken?.nilIfEmpty
        } while pageToken != nil
        return all
    }

    func createOAuthClient(_ input: CreateOAuthClientInput) async throws -> HSOAuthClient {
        guard !input.scopes.isEmpty else {
            throw HeadscaleError.validationFailed(
                String(
                    localized: "validation.oauth_scope_required",
                    defaultValue: "Please select at least one OAuth scope",
                    bundle: .module
                )
            )
        }
        let normalizedTags = try HeadscaleValidation.normalizeAndValidateTagList(input.tags)
        let expiryDate = input.expirySeconds.map { Date().addingTimeInterval(TimeInterval($0)) }
        let body = V0CreateOAuthClientBody(
            description: input.description?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
            scopes: input.scopes,
            tags: normalizedTags.isEmpty ? nil : normalizedTags,
            expiry: expiryDate.map { HeadscaleDateParser.formatRFC3339($0) }
        )
        let out: V0OAuthClient = try await transport.request(
            method: "POST",
            path: "/api/headscale/v0/oauth-clients",
            body: body
        )
        return out.toDomain()
    }

    func revokeOAuthClient(id: String) async throws {
        try await transport.requestNoContent(method: "DELETE", path: "/api/headscale/v0/oauth-clients/\(id)")
    }

    // MARK: - Policy

    func reloadPolicy() async throws {
        try await transport.requestNoContent(method: "POST", path: "/api/headscale/v0/policy/reload")
    }

    func getPolicy() async throws -> HSPolicy {
        let out: V0PolicyResponse = try await transport.request(method: "GET", path: "/api/headscale/v0/policy")
        return HSPolicy(policy: out.policy ?? "", updatedAt: HeadscaleDateParser.parse(out.updatedAt))
    }

    func checkPolicy(_ hujson: String) async throws {
        let response = try await transport.sendRaw(
            method: "PUT",
            path: "/api/headscale/v0/policy",
            queryItems: [URLQueryItem(name: "dryRun", value: "true")],
            body: Data(hujson.utf8),
            contentType: "application/hujson"
        )
        guard (200...299).contains(response.statusCode) else {
            throw HeadscaleError.fromHTTPResponse(statusCode: response.statusCode, data: response.data)
        }
    }

    func setPolicy(_ hujson: String) async throws -> HSPolicy {
        let response = try await transport.sendRaw(
            method: "PUT",
            path: "/api/headscale/v0/policy",
            body: Data(hujson.utf8),
            contentType: "application/hujson"
        )
        guard (200...299).contains(response.statusCode) else {
            throw HeadscaleError.fromHTTPResponse(statusCode: response.statusCode, data: response.data)
        }
        if let decoded = try? JSONDecoder().decode(V0PolicyResponse.self, from: response.data) {
            return HSPolicy(policy: decoded.policy ?? hujson, updatedAt: HeadscaleDateParser.parse(decoded.updatedAt))
        }
        return HSPolicy(policy: hujson, updatedAt: Date())
    }
}

// MARK: - V0 Wire Models

private struct V0HealthResponse: Decodable {
    let databaseConnectivity: Bool?
}

private struct V0UsersPage: Decodable {
    let users: [V0User]?
    let nextPageToken: String?
}

private struct V0User: Decodable {
    let id: FlexibleStringID
    let name: String?
    let displayName: String?
    let email: String?
    let pictureUrl: String?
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
            profilePicURL: (pictureUrl ?? profilePicUrl)?.nilIfEmpty,
            provider: provider?.nilIfEmpty,
            providerID: providerId?.nilIfEmpty,
            createdAt: HeadscaleDateParser.parse(createdAt)
        )
    }
}

private struct V0NodeOwner: Decodable {
    let user: V0User?
    let tags: [String]?
}

private struct V0NodesPage: Decodable {
    let nodes: [V0Node]?
    let nextPageToken: String?
}

private struct V0Node: Decodable {
    let id: FlexibleStringID
    let name: String?
    let hostname: String?
    let owner: V0NodeOwner?
    let addresses: [String]?
    let connectedToControl: Bool?
    let ephemeral: Bool?
    let lastSeen: String?
    let expiry: String?
    let createdAt: String?
    let registerMethod: String?
    let machineKey: String?
    let nodeKey: String?
    let discoKey: String?
    let advertisedRoutes: [String]?
    let enabledRoutes: [String]?

    func toDomain() -> HSNode {
        HSNode(
            id: id.value,
            name: hostname ?? name ?? "",
            givenName: name ?? hostname ?? "",
            user: owner?.user?.toDomain(),
            ipAddresses: addresses ?? [],
            online: connectedToControl ?? false,
            ephemeral: ephemeral ?? false,
            lastSeen: HeadscaleDateParser.parse(lastSeen),
            expiry: HeadscaleDateParser.parse(expiry),
            createdAt: HeadscaleDateParser.parse(createdAt),
            registerMethod: HSRegisterMethod(rawString: registerMethod),
            machineKey: machineKey ?? "",
            nodeKey: nodeKey ?? "",
            discoKey: discoKey ?? "",
            approvedRoutes: enabledRoutes ?? [],
            availableRoutes: advertisedRoutes ?? [],
            subnetRoutes: enabledRoutes ?? [],
            tags: owner?.tags ?? []
        )
    }
}

private struct V0AuthKeysPage: Decodable {
    let authKeys: [V0AuthKey]?
    let nextPageToken: String?
}

private struct V0AuthKey: Decodable {
    let id: FlexibleStringID
    let user: V0User?
    let key: String?
    let prefix: String?
    let reusable: Bool?
    let ephemeral: Bool?
    let used: Bool?
    let expiry: String?
    let createdAt: String?
    let tags: [String]?

    func toDomain() -> HSPreAuthKey {
        HSPreAuthKey(
            id: id.value,
            user: user?.toDomain(),
            key: key ?? prefix ?? "",
            reusable: reusable ?? false,
            ephemeral: ephemeral ?? false,
            used: used ?? false,
            expiration: HeadscaleDateParser.parse(expiry),
            createdAt: HeadscaleDateParser.parse(createdAt),
            aclTags: tags ?? []
        )
    }
}

private struct V0PatchNodeNameBody: Encodable {
    let name: String
}

private struct V0PatchNodeExpiryBody: Encodable {
    let expiry: String
}

private struct V0PatchNodeExpiryNullBody: Encodable {
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeNil(forKey: .expiry)
    }

    enum CodingKeys: String, CodingKey {
        case expiry
    }
}

private struct V0RoutesBody: Encodable {
    let routes: [String]
}

private struct V0TagsBody: Encodable {
    let tags: [String]
}

private struct V0ApprovalBody: Encodable {
    let approved: Bool
}

private struct V0CreateUserBody: Encodable {
    let name: String
    let displayName: String?
    let email: String?
}

private struct V0PatchUserNameBody: Encodable {
    let name: String
}

private struct V0CreateAuthKeyBody: Encodable {
    let userId: String?
    let tags: [String]?
    let reusable: Bool
    let ephemeral: Bool
    let expiry: String
}

private struct V0PolicyResponse: Decodable {
    let policy: String?
    let updatedAt: String?
}

private struct V0AuthRegisterBody: Encodable {
    let userId: String
}

private struct V0APIKeysPage: Decodable {
    let apiKeys: [V0APIKey]?
    let nextPageToken: String?
}

private struct V0APIKey: Decodable {
    let id: FlexibleStringID
    let prefix: String?
    let expiry: String?
    let expiration: String?
    let createdAt: String?
    let lastSeen: String?

    func toDomain() -> HSAPIKey {
        HSAPIKey(
            id: id.value,
            prefix: prefix ?? "",
            expiration: HeadscaleDateParser.parse(expiry ?? expiration),
            createdAt: HeadscaleDateParser.parse(createdAt),
            lastSeen: HeadscaleDateParser.parse(lastSeen)
        )
    }
}

private struct V0CreateAPIKeyBody: Encodable {
    let expiry: String?
}

private struct V0CreateAPIKeyResponse: Decodable {
    let key: String?
    let apiKey: String?
}

private struct V0OAuthClientsPage: Decodable {
    let oauthClients: [V0OAuthClient]?
    let nextPageToken: String?
}

private struct V0OAuthClient: Decodable {
    let id: FlexibleStringID
    let description: String?
    let scopes: [String]?
    let tags: [String]?
    let secret: String?
    let key: String?
    let createdAt: String?
    let expiry: String?
    let revokedAt: String?
    let invalid: Bool?

    func toDomain() -> HSOAuthClient {
        HSOAuthClient(
            id: id.value,
            description: description?.nilIfEmpty,
            scopes: scopes ?? [],
            tags: tags ?? [],
            secret: (secret ?? key)?.nilIfEmpty,
            createdAt: HeadscaleDateParser.parse(createdAt),
            expiresAt: HeadscaleDateParser.parse(expiry),
            revokedAt: HeadscaleDateParser.parse(revokedAt),
            invalid: invalid ?? false
        )
    }
}

private struct V0CreateOAuthClientBody: Encodable {
    let description: String?
    let scopes: [String]
    let tags: [String]?
    let expiry: String?
}
