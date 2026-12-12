import Foundation
import Testing
@testable import HeadscaleKit

// MARK: - Thread-Safe Mock URLProtocol

private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    typealias Handler = @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)

    nonisolated(unsafe) static var handlers: [String: Handler] = [:]
    static let lock = NSLock()

    static func register(id: String, handler: @escaping Handler) {
        lock.withLock {
            handlers[id] = handler
        }
    }

    static func unregister(id: String) {
        _ = lock.withLock {
            handlers.removeValue(forKey: id)
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let testID = request.url?.host ?? ""
        let handler = Self.lock.withLock { Self.handlers[testID] }
        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private func makeMockSessionConfig() -> URLSessionConfiguration {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [MockURLProtocol.self]
    return config
}

private func httpResponse(url: URL, status: Int, contentType: String = "application/json") -> HTTPURLResponse {
    HTTPURLResponse(
        url: url,
        statusCode: status,
        httpVersion: "HTTP/1.1",
        headerFields: ["Content-Type": contentType]
    )!
}

// MARK: - Adapter & Capability Tests

@Suite("HeadscaleClient Adapter Tests")
struct HeadscaleAdapterTests {
    @Test("d9bf885 (v1 + v2) probe, overview, and v2 node enrichment")
    func testV1WithV2Enrichment() async throws {
        let host = "mock-v1v2-\(UUID().uuidString.lowercased()).test"
        let baseURL = URL(string: "https://\(host):2053")!

        MockURLProtocol.register(id: host) { request in
            let url = request.url!
            let path = url.path

            switch (request.httpMethod ?? "GET", path) {
            case ("GET", "/health"):
                return (httpResponse(url: url, status: 200), Data(#"{"status":"pass"}"#.utf8))
            case ("GET", "/version"):
                return (httpResponse(url: url, status: 200), Data(#"""
                {
                  "version": "v0.0.0-20261125200334-d9bf885c4911",
                  "commit": "d9bf885c4911bfd079842ba70165b809e7c52c6d",
                  "buildTime": "2026-11-25T20:03:34Z",
                  "go": {"version": "go1.27.4", "os": "linux", "arch": "amd64"},
                  "dirty": false
                }
                """#.utf8))
            case ("GET", "/api/v1/openapi.json"):
                return (httpResponse(url: url, status: 200), Data("{}".utf8))
            case ("GET", "/api/v2/openapi.json"):
                return (httpResponse(url: url, status: 200), Data("{}".utf8))
            case ("GET", "/api/headscale/v0/openapi.json"), ("GET", "/api/headscale/v0/health"):
                return (httpResponse(url: url, status: 404), Data("not found".utf8))
            case ("GET", "/api/v1/health"):
                #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-api-key")
                return (httpResponse(url: url, status: 200), Data(#"{"databaseConnectivity":true}"#.utf8))
            case ("GET", "/api/v1/config"):
                let yaml = """
                server_url: https://ts.2020713.xyz:2053
                dns:
                  magic_dns: true
                  base_domain: tn.2020713.xyz
                policy:
                  mode: database
                """
                return (httpResponse(url: url, status: 200, contentType: "application/yaml"), Data(yaml.utf8))
            case ("GET", "/api/v1/node"):
                let body = #"""
                {
                  "nodes": [
                    {
                      "id": "12",
                      "machineKey": "mkey:abc",
                      "nodeKey": "nodekey:def",
                      "discoKey": "discokey:ghi",
                      "ipAddresses": ["100.64.0.1", "fd7a:115c:a1e0::1"],
                      "name": "istoreos-router",
                      "givenName": "home-router",
                      "user": {"id": "1", "name": "steve", "displayName": "Steve", "createdAt": "2026-10-01T00:00:00Z"},
                      "lastSeen": "2026-12-11T18:00:00Z",
                      "expiry": null,
                      "createdAt": "2026-10-01T00:00:00Z",
                      "registerMethod": "REGISTER_METHOD_AUTH_KEY",
                      "online": true,
                      "ephemeral": false,
                      "approvedRoutes": ["192.168.31.0/24", "0.0.0.0/0"],
                      "availableRoutes": ["192.168.31.0/24", "0.0.0.0/0", "10.0.0.0/24"],
                      "subnetRoutes": ["192.168.31.0/24"],
                      "tags": ["tag:router"]
                    }
                  ]
                }
                """#
                return (httpResponse(url: url, status: 200), Data(body.utf8))
            case ("GET", "/api/v2/tailnet/-/devices"):
                let body = #"""
                {
                  "devices": [
                    {
                      "id": "12",
                      "name": "home-router.tn.2020713.xyz",
                      "os": "linux",
                      "distro": {"name": "OpenWrt", "version": "24.10.4"},
                      "clientVersion": "1.104.2-t1234",
                      "updateAvailable": true,
                      "authorized": true,
                      "keyExpiryDisabled": true,
                      "sshEnabled": false,
                      "clientConnectivity": {
                        "endpoints": ["192.168.31.1:41641"],
                        "latency": {
                          "Hong Kong": {"latencyMs": 18.4, "preferred": true},
                          "Tokyo": {"latencyMs": 52.1, "preferred": false}
                        }
                      }
                    }
                  ]
                }
                """#
                return (httpResponse(url: url, status: 200), Data(body.utf8))
            case ("POST", "/api/v2/device/12/update-client"):
                return (httpResponse(url: url, status: 200), Data("{}".utf8))
            default:
                return (httpResponse(url: url, status: 404), Data(#"{"message":"not found"}"#.utf8))
            }
        }
        defer { MockURLProtocol.unregister(id: host) }

        let client = HeadscaleClient(
            baseURL: baseURL,
            apiKey: "test-api-key",
            sessionConfiguration: makeMockSessionConfig()
        )

        let overview = try await client.fetchOverview()
        #expect(overview.healthy == true)
        #expect(overview.databaseConnected == true)
        #expect(overview.capabilities.generation == .v1WithV2)
        #expect(overview.capabilities.supportsRemoteClientUpdate == true)
        #expect(overview.version?.displayVersion == "dev-d9bf885")
        #expect(overview.config?.baseDomain == "tn.2020713.xyz")
        #expect(overview.config?.policyMode == "database")

        let nodes = try await client.listNodes()
        #expect(nodes.count == 1)
        let router = try #require(nodes.first)
        #expect(router.displayName == "home-router")
        #expect(router.ipv4 == "100.64.0.1")
        #expect(router.ipv6 == "fd7a:115c:a1e0::1")
        #expect(router.isExitNode == true)
        #expect(router.pendingRoutes == ["10.0.0.0/24"])
        #expect(router.enrichment?.osDisplayName == "OpenWrt 24.10.4")
        #expect(router.enrichment?.shortClientVersion == "1.104.2")
        #expect(router.enrichment?.updateAvailable == true)
        #expect(router.enrichment?.preferredDERP?.regionName == "Hong Kong")

        try await client.triggerClientUpdate(nodeID: "12")
    }

    @Test("headscale/v0 native adapter supports cursor pagination")
    func testV0Pagination() async throws {
        let host = "mock-v0-\(UUID().uuidString.lowercased()).test"
        let baseURL = URL(string: "https://\(host)")!

        MockURLProtocol.register(id: host) { request in
            let url = request.url!
            let path = url.path
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

            switch (request.httpMethod ?? "GET", path) {
            case ("GET", "/api/headscale/v0/openapi.json"):
                return (httpResponse(url: url, status: 200), Data("{}".utf8))
            case ("GET", "/api/headscale/v0/health"):
                return (httpResponse(url: url, status: 200), Data(#"{"databaseConnectivity":true}"#.utf8))
            case ("GET", "/api/v2/openapi.json"), ("GET", "/api/v1/openapi.json"), ("GET", "/api/v1/health"):
                return (httpResponse(url: url, status: 404), Data("{}".utf8))
            case ("GET", "/api/headscale/v0/nodes"):
                let token = query.first(where: { $0.name == "pageToken" })?.value
                if token == nil {
                    let page1 = #"""
                    {
                      "nodes": [{"id": "1", "name": "macbook", "hostname": "macbook-pro", "addresses": ["100.64.0.10"], "connectedToControl": true}],
                      "nextPageToken": "cursor-2"
                    }
                    """#
                    return (httpResponse(url: url, status: 200), Data(page1.utf8))
                } else {
                    #expect(token == "cursor-2")
                    let page2 = #"""
                    {
                      "nodes": [{"id": "2", "name": "iphone", "hostname": "iphone-17", "addresses": ["100.64.0.11"], "connectedToControl": false}]
                    }
                    """#
                    return (httpResponse(url: url, status: 200), Data(page2.utf8))
                }
            default:
                return (httpResponse(url: url, status: 404), Data("{}".utf8))
            }
        }
        defer { MockURLProtocol.unregister(id: host) }

        let client = HeadscaleClient(
            baseURL: baseURL,
            apiKey: "hskey-api-v0",
            sessionConfiguration: makeMockSessionConfig()
        )

        let caps = await client.probeCapabilities()
        #expect(caps.generation == .v0Native)

        let nodes = try await client.listNodes()
        #expect(nodes.map(\.id) == ["1", "2"])
        #expect(nodes.map(\.displayName) == ["macbook", "iphone"])
    }

    @Test("Error parsing decodes Huma Problem Details and Tailscale v2 errors")
    func testErrorExtraction() {
        let humaProblem = Data(#"""
        {
          "title": "Unprocessable Entity",
          "status": 422,
          "detail": "validation failed",
          "code": "invalid_field",
          "errors": [{"location": "body.name", "message": "must be lowercase"}]
        }
        """#.utf8)
        let err1 = HeadscaleError.fromHTTPResponse(statusCode: 422, data: humaProblem)
        #expect(err1 == .serverError(statusCode: 422, message: "validation failed: must be lowercase", code: "invalid_field"))

        let authErr = HeadscaleError.fromHTTPResponse(statusCode: 401, data: Data(#"{"message":"invalid api key"}"#.utf8))
        #expect(authErr == .unauthorized("invalid api key"))
    }
}
