import Foundation
import Testing
@testable import HeadscaleKit

@Suite("Phase 3: Widget Summary & Shared Identifiers")
struct Phase3StorageTests {
    @Test("TailMeshWidgetSummary aggregates online/offline/exit/pending counts accurately")
    func testWidgetSummaryBuild() {
        let profile = ServerProfile(name: "家庭主路由", baseURLString: "https://ts.2020713.xyz:2053", badgeColor: .teal)
        let overview = HSServerOverview(
            healthy: true,
            databaseConnected: true,
            version: HSVersionInfo(version: "v0.0.0-20261125-d9bf885", commit: "d9bf885c4911"),
            capabilities: ServerCapabilities(supportsV1: true, supportsV2: true)
        )
        let now = Date()
        let nodes = [
            HSNode(
                id: "1",
                name: "router",
                givenName: "home-router",
                ipAddresses: ["100.64.0.1"],
                online: true,
                approvedRoutes: ["0.0.0.0/0", "192.168.31.0/24"],
                availableRoutes: ["0.0.0.0/0", "192.168.31.0/24", "10.0.0.0/24"],
                enrichment: HSNodeEnrichment(os: "linux")
            ),
            HSNode(
                id: "2",
                name: "mac",
                givenName: "macbook",
                ipAddresses: ["100.64.0.2"],
                online: true,
                enrichment: HSNodeEnrichment(os: "macos")
            ),
            HSNode(
                id: "3",
                name: "old-phone",
                givenName: "old-phone",
                ipAddresses: ["100.64.0.3"],
                online: false,
                expiry: now.addingTimeInterval(-3600)
            )
        ]

        let summary = TailMeshWidgetSummary.build(profile: profile, overview: overview, nodes: nodes, now: now)
        #expect(summary.serverName == "家庭主路由")
        #expect(summary.serverHost == "ts.2020713.xyz:2053")
        #expect(summary.totalNodes == 3)
        #expect(summary.onlineNodes == 2)
        #expect(summary.exitNodes == 1)
        #expect(summary.pendingRoutes == 1)
        #expect(summary.expiredNodes == 1)
        #expect(summary.topOnlineNodes.count == 2)
        #expect(summary.topOnlineNodes.first?.name == "home-router")
        #expect(summary.topOnlineNodes.first?.isExitNode == true)
    }

    @Test("WidgetSummaryStore persists and reloads TailMeshWidgetSummary")
    func testWidgetSummaryStoreRoundtrip() {
        let suite = "tailmesh.test.widget.\(UUID().uuidString)"
        let store = WidgetSummaryStore(suiteName: suite)
        defer {
            store.clear()
            UserDefaults.standard.removePersistentDomain(forName: suite)
        }

        store.save(.placeholder)
        let loaded = store.load()
        #expect(loaded?.serverName == TailMeshWidgetSummary.placeholder.serverName)
        #expect(loaded?.onlineNodes == TailMeshWidgetSummary.placeholder.onlineNodes)
    }
}
