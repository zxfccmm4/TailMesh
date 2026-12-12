import Foundation
import Testing
@testable import HeadscaleKit

@Suite("Validation, Config Parser, Cache & Prober Tests")
struct ValidatorAndConfigTests {
    @Test("YAML config parser reads server_url, dns, policy, and derp cleanly")
    func testConfigParser() {
        let yaml = """
        # Headscale config
        server_url: https://ts.2020713.xyz:2053 # public endpoint
        listen_addr: 127.0.0.1:50444
        derp:
          server:
            enabled: false
        dns:
          magic_dns: true
          base_domain: "tn.2020713.xyz"
        policy:
          mode: database
        """
        let summary = ServerConfigParser.parseYAML(yaml)
        #expect(summary.serverURL == "https://ts.2020713.xyz:2053")
        #expect(summary.magicDNSEnabled == true)
        #expect(summary.baseDomain == "tn.2020713.xyz")
        #expect(summary.policyMode == "database")
        #expect(summary.embeddedDERPEnabled == false)
    }

    @Test("Tag normalization adds tag: prefix, deduplicates, and rejects invalid chars")
    func testTagValidation() throws {
        let tags = try HeadscaleValidation.normalizeAndValidateTags("router, tag:lab, router  prod-1")
        #expect(tags == ["tag:router", "tag:lab", "tag:prod-1"])

        #expect(throws: HeadscaleError.self) {
            _ = try HeadscaleValidation.normalizeAndValidateTags("tag:bad tag!")
        }
    }

    @Test("Node name and username validation match Headscale rules")
    func testNameAndUsernameValidation() throws {
        #expect(try HeadscaleValidation.validateNodeName("home-router.01") == "home-router.01")
        #expect(throws: HeadscaleError.self) {
            _ = try HeadscaleValidation.validateNodeName("bad name with spaces")
        }

        #expect(try HeadscaleValidation.validateUsername("steve.work") == "steve.work")
        #expect(throws: HeadscaleError.self) {
            _ = try HeadscaleValidation.validateUsername("UppercaseUser")
        }
    }

    @Test("Tailscale up command builder formats URL, auth key, and tags")
    func testTailscaleUpCommandBuilder() {
        let cmd = HeadscaleValidation.buildTailscaleUpCommand(
            serverURL: "https://ts.2020713.xyz:2053/",
            authKey: "hskey-auth-1234",
            advertiseTags: ["tag:server", "tag:lab"]
        )
        #expect(cmd == "tailscale up --login-server=https://ts.2020713.xyz:2053 --authkey=hskey-auth-1234 --advertise-tags=tag:server,tag:lab")
    }

    @Test("ServerProfile URL normalization prepends https and strips trailing slashes")
    func testServerProfileNormalization() {
        #expect(ServerProfile.normalizeBaseURL("ts.2020713.xyz:2053///") == "https://ts.2020713.xyz:2053")
        #expect(ServerProfile.normalizeBaseURL("http://192.168.31.1:8080/") == "http://192.168.31.1:8080")
    }

    @Test("SnapshotCache persists and loads ServerSnapshot")
    func testSnapshotCacheRoundtrip() async {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("tailmesh-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let cache = SnapshotCache(directoryURL: tmpDir)
        let serverID = UUID()
        let node = HSNode(id: "1", name: "mac", givenName: "my-mac", ipAddresses: ["100.64.0.5"], online: true)
        let snapshot = ServerSnapshot(serverID: serverID, overview: nil, nodes: [node], users: [], preAuthKeys: [])

        await cache.save(snapshot)
        let loaded = await cache.load(serverID: serverID)
        #expect(loaded?.nodes.count == 1)
        #expect(loaded?.nodes.first?.displayName == "my-mac")
    }

    @Test("API key sanitization strips Bearer/quotes and rejects Pre-Auth keys or masked prefixes")
    func testAPIKeySanitization() throws {
        #expect(try HeadscaleValidation.sanitizeAPIKey("  Bearer \"hskey-api-abc-123\" \n") == "hskey-api-abc-123")
        #expect(try HeadscaleValidation.sanitizeAPIKey("Authorization: Bearer hskey-api-xyz") == "hskey-api-xyz")

        #expect(throws: HeadscaleError.self) {
            _ = try HeadscaleValidation.sanitizeAPIKey("hskey-auth-abc-123")
        }
        #expect(throws: HeadscaleError.self) {
            _ = try HeadscaleValidation.sanitizeAPIKey("hskey-api-qdrrcC9qXd1W-***")
        }
    }

    @Test("ICMP checksum produces valid RFC 1071 complement")
    func testICMPChecksum() {
        var packet: [UInt8] = [8, 0, 0, 0, 0x12, 0x34, 0x00, 0x01]
        let sum = TailnetLatencyProber.icmpChecksum(packet)
        packet[2] = UInt8(sum >> 8)
        packet[3] = UInt8(sum & 0xFF)
        #expect(TailnetLatencyProber.icmpChecksum(packet) == 0)
    }
}
