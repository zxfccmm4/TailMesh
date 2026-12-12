import Foundation
import Testing
@testable import HeadscaleKit

private final class Phase2MockURLProtocol: URLProtocol, @unchecked Sendable {
    typealias Handler = @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)

    nonisolated(unsafe) static var handlers: [String: Handler] = [:]
    static let lock = NSLock()

    static func register(id: String, handler: @escaping Handler) {
        lock.withLock { handlers[id] = handler }
    }

    static func unregister(id: String) {
        _ = lock.withLock { handlers.removeValue(forKey: id) }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let host = request.url?.host ?? ""
        let handler = Self.lock.withLock { Self.handlers[host] }
        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (resp, data) = try handler(request)
            client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

@Suite("Phase 2: Policy, Auth, API Keys & OAuth Clients")
struct Phase2FeatureTests {
    @Test("AuthInputParser handles registration URLs, CLI commands, and legacy keys")
    func testAuthInputParser() {
        #expect(
            AuthInputParser.parse("https://ts.2020713.xyz:2053/register/hsauth_abc12345")
                == .registerAuthID(authID: "hsauth_abc12345", suggestedUser: nil)
        )
        #expect(
            AuthInputParser.parse("https://ts.2020713.xyz:2053/auth/sshcheck_987654")
                == .approveOrRejectAuthID(authID: "sshcheck_987654")
        )
        #expect(
            AuthInputParser.parse("headscale nodes register --user steve --key mkey:abcdef012345")
                == .legacyNodeKey(key: "mkey:abcdef012345", suggestedUser: "steve")
        )
        #expect(
            AuthInputParser.parse("headscale auth register hsauth_xyz98765 steve")
                == .registerAuthID(authID: "hsauth_xyz98765", suggestedUser: "steve")
        )
        #expect(
            AuthInputParser.parse("headscale auth approve --auth-id hsauth_approve1")
                == .approveOrRejectAuthID(authID: "hsauth_approve1")
        )
        #expect(
            AuthInputParser.parse("hsauth_rawtoken99")
                == .registerAuthID(authID: "hsauth_rawtoken99", suggestedUser: nil)
        )
    }

    @Test("PolicyDiffEngine computes line additions, removals, and context accurately")
    func testPolicyDiff() {
        let old = """
        {
          "acls": [
            {"action": "accept", "src": ["*"], "dst": ["*:*"]}
          ]
        }
        """
        let new = """
        {
          "tagOwners": {
            "tag:router": ["steve"]
          },
          "acls": [
            {"action": "accept", "src": ["steve"], "dst": ["*:*"]}
          ]
        }
        """
        let diff = PolicyDiffEngine.diff(old: old, new: new)
        #expect(diff.hasChanges == true)
        #expect(diff.removedCount == 1)
        #expect(diff.addedCount == 4)
        #expect(diff.lines.contains(where: { $0.kind == .added && $0.text.contains("tag:router") }))
        #expect(diff.lines.contains(where: { $0.kind == .removed && $0.text.contains("\"src\": [\"*\"]") }))

        let identical = PolicyDiffEngine.diff(old: old, new: old)
        #expect(identical.hasChanges == false)
    }

    @Test("PolicyRevisionStore deduplicates consecutive saves and enforces cap")
    func testPolicyRevisionStore() async {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("tailmesh-policy-rev-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmp) }

        let store = PolicyRevisionStore(directoryURL: tmp, maxRevisionsPerServer: 2)
        let id = UUID()

        _ = await store.record(serverID: id, policy: "{\"v\":1}", note: "初次拉取")
        _ = await store.record(serverID: id, policy: "{\"v\":1}", note: "重复")
        #expect(await store.list(serverID: id).count == 1)

        _ = await store.record(serverID: id, policy: "{\"v\":2}", note: "更新 2")
        _ = await store.record(serverID: id, policy: "{\"v\":3}", note: "更新 3")
        let all = await store.list(serverID: id)
        #expect(all.count == 2)
        #expect(all.first?.policy == "{\"v\":3}")
    }

    @Test("OAuth client formats Tailscale tskey-client authkey with baseURL")
    func testOAuthClientAliasFormatting() {
        let client = HSOAuthClient(
            id: "c123",
            description: "CI runner",
            scopes: ["auth_keys"],
            tags: ["tag:ci"],
            secret: "hskey-client-c123-supersecret"
        )
        let alias = client.tailscaleClientAuthKey(
            serverURL: "https://ts.2020713.xyz:2053/",
            ephemeral: false,
            preauthorized: true
        )
        #expect(alias == "tskey-client-c123-supersecret?baseURL=https://ts.2020713.xyz:2053&ephemeral=false&preauthorized=true")
    }

    @Test("HeadscaleClient Phase 2 endpoints work across v1 and v2")
    func testPhase2Endpoints() async throws {
        let host = "mock-p2-\(UUID().uuidString.lowercased()).test"
        let baseURL = URL(string: "https://\(host)")!

        Phase2MockURLProtocol.register(id: host) { request in
            let url = request.url!
            let path = url.path
            func resp(_ status: Int, _ body: String) -> (HTTPURLResponse, Data) {
                (HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!, Data(body.utf8))
            }

            switch (request.httpMethod ?? "GET", path) {
            case ("GET", "/api/v1/openapi.json"), ("GET", "/api/v2/openapi.json"):
                return resp(200, "{}")
            case ("GET", "/api/headscale/v0/openapi.json"), ("GET", "/api/headscale/v0/health"):
                return resp(404, "{}")
            case ("GET", "/api/v1/health"):
                return resp(200, #"{"databaseConnectivity":true}"#)
            case ("GET", "/api/v1/policy"):
                return resp(200, #"{"policy":"{\"acls\":[]}","updatedAt":"2026-12-12T00:00:00Z"}"#)
            case ("POST", "/api/v1/policy/check"):
                return resp(200, "{}")
            case ("PUT", "/api/v1/policy"):
                return resp(200, #"{"policy":"{\"acls\":[{\"action\":\"accept\"}]}","updatedAt":"2026-12-12T01:00:00Z"}"#)
            case ("POST", "/api/v1/auth/register"):
                return resp(200, #"{"node":{"id":"77","name":"new-mac","givenName":"new-mac","online":true}}"#)
            case ("POST", "/api/v1/auth/approve"), ("POST", "/api/v1/auth/reject"):
                return resp(200, "{}")
            case ("GET", "/api/v1/apikey"):
                return resp(200, #"{"apiKeys":[{"id":"10","prefix":"hskey-api-abc","expiration":"2027-11-21T16:17:30Z","createdAt":"2026-11-21T16:17:31Z"}]}"#)
            case ("POST", "/api/v1/apikey"):
                return resp(200, #"{"apiKey":"hskey-api-new-secret-value"}"#)
            case ("POST", "/api/v1/apikey/expire"):
                return resp(200, "{}")
            case ("DELETE", "/api/v1/apikey/hskey-api-abc"):
                return resp(200, "{}")
            case ("GET", "/api/v2/tailnet/-/keys"):
                let body = #"""
                {
                  "keys": [
                    {"id":"k-auth","keyType":"auth","description":"normal key"},
                    {"id":"c-01","keyType":"client","description":"CI Bot","scopes":["auth_keys"],"tags":["tag:ci"],"created":"2026-12-01T00:00:00Z","invalid":false}
                  ]
                }
                """#
                return resp(200, body)
            case ("POST", "/api/v2/tailnet/-/keys"):
                return resp(200, #"{"id":"c-02","key":"hskey-client-c-02-secret","keyType":"client","description":"Docker","scopes":["auth_keys"],"tags":["tag:docker"],"invalid":false}"#)
            case ("DELETE", "/api/v2/tailnet/-/keys/c-01"):
                return resp(200, "{}")
            default:
                return resp(404, #"{"message":"unhandled: \#(path)"}"#)
            }
        }
        defer { Phase2MockURLProtocol.unregister(id: host) }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Phase2MockURLProtocol.self]
        let client = HeadscaleClient(baseURL: baseURL, apiKey: "hskey-api-test", sessionConfiguration: config)

        let pol = try await client.getPolicy()
        #expect(pol.policy == #"{"acls":[]}"#)
        try await client.checkPolicy(#"{"acls":[]}"#)
        let updatedPol = try await client.setPolicy(#"{"acls":[{"action":"accept"}]}"#)
        #expect(updatedPol.policy.contains("accept"))

        let registered = try await client.registerAuth(AuthRegistrationInput(authID: "hsauth_123", userID: "1", userName: "steve"))
        #expect(registered.id == "77")
        try await client.approveAuth(authID: "hsauth_123")
        try await client.rejectAuth(authID: "hsauth_123")

        let apiKeys = try await client.listAPIKeys()
        #expect(apiKeys.count == 1)
        #expect(apiKeys.first?.prefix == "hskey-api-abc")
        let secret = try await client.createAPIKey(expiration: Date().addingTimeInterval(86400))
        #expect(secret == "hskey-api-new-secret-value")
        try await client.expireAPIKey(id: "10", prefix: "hskey-api-abc")
        try await client.deleteAPIKey(id: "10", prefix: "hskey-api-abc")

        let oauthClients = try await client.listOAuthClients()
        #expect(oauthClients.count == 1)
        #expect(oauthClients.first?.id == "c-01")
        let createdClient = try await client.createOAuthClient(
            CreateOAuthClientInput(description: "Docker", scopes: ["auth_keys"], tags: ["docker"])
        )
        #expect(createdClient.secret == "hskey-client-c-02-secret")
        try await client.deleteOAuthClient(id: "c-01")
    }
}
