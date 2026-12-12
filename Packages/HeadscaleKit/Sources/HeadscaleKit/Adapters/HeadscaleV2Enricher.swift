import Foundation

/// Tailscale-compatible `/api/v2/*` enricher (live on headscale:0.30.0-dev-d9bf885 and newer).
/// Enriches nodes with OS, distro, clientVersion, updateAvailable, endpoints, DERP latency,
/// and unlocks remote client updates and device authorization.
struct HeadscaleV2Enricher: Sendable {
    private let transport: HTTPTransport

    init(transport: HTTPTransport) {
        self.transport = transport
    }

    func fetchDeviceEnrichments() async throws -> [String: HSNodeEnrichment] {
        let response: V2ListDevicesResponse = try await transport.request(
            method: "GET",
            path: "/api/v2/tailnet/-/devices",
            queryItems: [URLQueryItem(name: "fields", value: "all")]
        )
        var map: [String: HSNodeEnrichment] = [:]
        for device in response.devices ?? [] {
            let derps = Self.parseDERPLatencies(device.clientConnectivity?.latency)
            let enrichment = HSNodeEnrichment(
                fqdn: device.name?.nilIfEmpty,
                os: device.os?.nilIfEmpty,
                distroName: device.distro?.name?.nilIfEmpty,
                distroVersion: device.distro?.version?.nilIfEmpty,
                clientVersion: device.clientVersion?.nilIfEmpty,
                updateAvailable: device.updateAvailable ?? false,
                authorized: device.authorized ?? true,
                keyExpiryDisabled: device.keyExpiryDisabled ?? false,
                sshEnabled: device.sshEnabled ?? false,
                endpoints: device.clientConnectivity?.endpoints ?? [],
                derpLatencies: derps
            )
            map[device.id.value] = enrichment
        }
        return map
    }

    func triggerClientUpdate(nodeID: String) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/v2/device/\(nodeID)/update-client"
        )
    }

    func setAuthorized(nodeID: String, authorized: Bool) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/v2/device/\(nodeID)/authorized",
            body: V2SetAuthorizedBody(authorized: authorized)
        )
    }

    func setKeyExpiryDisabled(nodeID: String, disabled: Bool) async throws {
        try await transport.requestNoContent(
            method: "POST",
            path: "/api/v2/device/\(nodeID)/key",
            body: V2SetKeyBody(keyExpiryDisabled: disabled)
        )
    }

    // MARK: - OAuth Clients (keyType == "client")

    func listOAuthClients() async throws -> [HSOAuthClient] {
        let out: V2ListKeysResponse = try await transport.request(
            method: "GET",
            path: "/api/v2/tailnet/-/keys",
            queryItems: [URLQueryItem(name: "all", value: "true")]
        )
        return (out.keys ?? [])
            .filter { ($0.keyType ?? "").lowercased() == "client" }
            .map { $0.toOAuthClient() }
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
        let body = V2CreateOAuthClientBody(
            keyType: "client",
            description: input.description?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
            scopes: input.scopes,
            tags: normalizedTags.isEmpty ? nil : normalizedTags,
            expirySeconds: input.expirySeconds
        )
        let out: V2Key = try await transport.request(
            method: "POST",
            path: "/api/v2/tailnet/-/keys",
            body: body
        )
        return out.toOAuthClient()
    }

    func deleteOAuthClient(id: String) async throws {
        try await transport.requestNoContent(
            method: "DELETE",
            path: "/api/v2/tailnet/-/keys/\(id)"
        )
    }

    private static func parseDERPLatencies(_ raw: [String: V2DERPLatency]?) -> [HSDERPLatency] {
        guard let raw else { return [] }
        return raw.compactMap { region, entry in
            guard let ms = entry.latencyMs else { return nil }
            return HSDERPLatency(regionName: region, latencyMs: ms, preferred: entry.preferred ?? false)
        }
        .sorted { lhs, rhs in
            if lhs.preferred != rhs.preferred { return lhs.preferred }
            return lhs.latencyMs < rhs.latencyMs
        }
    }
}

// MARK: - V2 Wire Models

private struct V2ListDevicesResponse: Decodable {
    let devices: [V2Device]?
}

private struct V2Device: Decodable {
    let id: FlexibleStringID
    let name: String?
    let os: String?
    let distro: V2Distro?
    let clientVersion: String?
    let updateAvailable: Bool?
    let authorized: Bool?
    let keyExpiryDisabled: Bool?
    let sshEnabled: Bool?
    let clientConnectivity: V2ClientConnectivity?
}

private struct V2Distro: Decodable {
    let name: String?
    let version: String?
    let codeName: String?
}

private struct V2ClientConnectivity: Decodable {
    let endpoints: [String]?
    let latency: [String: V2DERPLatency]?
}

private struct V2DERPLatency: Decodable {
    let latencyMs: Double?
    let preferred: Bool?
}

private struct V2SetAuthorizedBody: Encodable {
    let authorized: Bool
}

private struct V2SetKeyBody: Encodable {
    let keyExpiryDisabled: Bool
}

private struct V2ListKeysResponse: Decodable {
    let keys: [V2Key]?
}

private struct V2Key: Decodable {
    let id: FlexibleStringID
    let key: String?
    let keyType: String?
    let description: String?
    let scopes: [String]?
    let tags: [String]?
    let created: String?
    let expires: String?
    let revoked: String?
    let invalid: Bool?

    func toOAuthClient() -> HSOAuthClient {
        HSOAuthClient(
            id: id.value,
            description: description?.nilIfEmpty,
            scopes: scopes ?? [],
            tags: tags ?? [],
            secret: key?.nilIfEmpty,
            createdAt: HeadscaleDateParser.parse(created),
            expiresAt: HeadscaleDateParser.parse(expires),
            revokedAt: HeadscaleDateParser.parse(revoked),
            invalid: invalid ?? false
        )
    }
}

private struct V2CreateOAuthClientBody: Encodable {
    let keyType: String
    let description: String?
    let scopes: [String]
    let tags: [String]?
    let expirySeconds: Int?
}
