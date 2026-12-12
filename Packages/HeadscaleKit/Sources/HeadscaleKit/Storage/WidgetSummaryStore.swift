import Foundation

public enum TailMeshSharedIdentifiers {
    public static let appGroupID = "group.xyz.2020713.headscale"
    public static let keychainService = "xyz.2020713.headscale.apikeys"
    public static let urlScheme = "tailmesh"
}

public struct WidgetNodeDigest: Sendable, Hashable, Identifiable, Codable {
    public let id: String
    public let name: String
    public let ipv4: String?
    public let os: String?
    public let isExitNode: Bool
    public let pendingRouteCount: Int

    public init(
        id: String,
        name: String,
        ipv4: String? = nil,
        os: String? = nil,
        isExitNode: Bool = false,
        pendingRouteCount: Int = 0
    ) {
        self.id = id
        self.name = name
        self.ipv4 = ipv4
        self.os = os
        self.isExitNode = isExitNode
        self.pendingRouteCount = pendingRouteCount
    }
}

public struct TailMeshWidgetSummary: Sendable, Hashable, Codable {
    public let serverName: String
    public let serverHost: String
    public let badgeColor: ServerBadgeColor
    public let healthy: Bool
    public let version: String?
    public let totalNodes: Int
    public let onlineNodes: Int
    public let offlineNodes: Int
    public let exitNodes: Int
    public let pendingRoutes: Int
    public let expiredNodes: Int
    public let topOnlineNodes: [WidgetNodeDigest]
    public let updatedAt: Date

    public init(
        serverName: String,
        serverHost: String,
        badgeColor: ServerBadgeColor,
        healthy: Bool,
        version: String? = nil,
        totalNodes: Int,
        onlineNodes: Int,
        offlineNodes: Int,
        exitNodes: Int,
        pendingRoutes: Int,
        expiredNodes: Int,
        topOnlineNodes: [WidgetNodeDigest] = [],
        updatedAt: Date = Date()
    ) {
        self.serverName = serverName
        self.serverHost = serverHost
        self.badgeColor = badgeColor
        self.healthy = healthy
        self.version = version
        self.totalNodes = totalNodes
        self.onlineNodes = onlineNodes
        self.offlineNodes = offlineNodes
        self.exitNodes = exitNodes
        self.pendingRoutes = pendingRoutes
        self.expiredNodes = expiredNodes
        self.topOnlineNodes = topOnlineNodes
        self.updatedAt = updatedAt
    }

    public static func build(
        profile: ServerProfile,
        overview: HSServerOverview?,
        nodes: [HSNode],
        now: Date = Date()
    ) -> TailMeshWidgetSummary {
        let onlineList = nodes
            .filter { $0.status(now: now) == .online }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        let digests = onlineList.prefix(8).map { node in
            WidgetNodeDigest(
                id: node.id,
                name: node.displayName,
                ipv4: node.ipv4,
                os: node.enrichment?.os,
                isExitNode: node.isExitNode,
                pendingRouteCount: node.pendingRoutes.count
            )
        }
        return TailMeshWidgetSummary(
            serverName: profile.name,
            serverHost: profile.hostDisplay,
            badgeColor: profile.badgeColor,
            healthy: overview?.healthy ?? true,
            version: overview?.version?.displayVersion,
            totalNodes: nodes.count,
            onlineNodes: onlineList.count,
            offlineNodes: nodes.filter { $0.status(now: now) == .offline }.count,
            exitNodes: nodes.filter(\.isExitNode).count,
            pendingRoutes: nodes.reduce(0) { $0 + $1.pendingRoutes.count },
            expiredNodes: nodes.filter { $0.isExpired(now: now) }.count,
            topOnlineNodes: digests,
            updatedAt: now
        )
    }

    public static let placeholder = TailMeshWidgetSummary(
        serverName: "Home Headscale",
        serverHost: "ts.example.com",
        badgeColor: .blue,
        healthy: true,
        version: "0.30.0",
        totalNodes: 8,
        onlineNodes: 6,
        offlineNodes: 2,
        exitNodes: 1,
        pendingRoutes: 0,
        expiredNodes: 0,
        topOnlineNodes: [
            WidgetNodeDigest(id: "1", name: "home-router", ipv4: "100.64.0.1", os: "linux", isExitNode: true),
            WidgetNodeDigest(id: "2", name: "macbook-pro", ipv4: "100.64.0.2", os: "macos"),
            WidgetNodeDigest(id: "3", name: "iphone", ipv4: "100.64.0.3", os: "ios")
        ],
        updatedAt: Date()
    )
}

/// Shared App Group storage allowing the main app, WidgetKit extension, and App Intents
/// to read the latest Tailnet snapshot cleanly without duplicating network requests.
public struct WidgetSummaryStore: Sendable {
    private let suiteName: String
    private let summaryKey = "tailmesh.widget.summary.v1"

    public init(suiteName: String = TailMeshSharedIdentifiers.appGroupID) {
        self.suiteName = suiteName
    }

    private var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    public func save(_ summary: TailMeshWidgetSummary) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(summary) else { return }
        sharedDefaults.set(data, forKey: summaryKey)
        // Mirror to standard defaults when running in environments where App Group suite differs.
        if sharedDefaults !== UserDefaults.standard {
            UserDefaults.standard.set(data, forKey: summaryKey)
        }
    }

    public func load() -> TailMeshWidgetSummary? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = sharedDefaults.data(forKey: summaryKey),
           let decoded = try? decoder.decode(TailMeshWidgetSummary.self, from: data) {
            return decoded
        }
        if sharedDefaults !== UserDefaults.standard,
           let fallback = UserDefaults.standard.data(forKey: summaryKey),
           let decoded = try? decoder.decode(TailMeshWidgetSummary.self, from: fallback) {
            return decoded
        }
        return nil
    }

    public func clear() {
        sharedDefaults.removeObject(forKey: summaryKey)
        if sharedDefaults !== UserDefaults.standard {
            UserDefaults.standard.removeObject(forKey: summaryKey)
        }
    }
}
