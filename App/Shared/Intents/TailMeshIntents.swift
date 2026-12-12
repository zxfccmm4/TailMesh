import AppIntents
import Foundation
import HeadscaleKit
import WidgetKit

// MARK: - Shared Intent Helper

enum TailMeshIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noServerConfigured
    case missingCredentials
    case noUsersAvailable
    case userNotFound(String)
    case operationFailed(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noServerConfigured:
            return LocalizedStringResource("intent.error.no_server", defaultValue: "No Headscale server is configured. Please open TailMesh and add a server first.")
        case .missingCredentials:
            return LocalizedStringResource("intent.error.missing_credentials", defaultValue: "API key for the active server was not found in Keychain.")
        case .noUsersAvailable:
            return LocalizedStringResource("intent.error.no_users", defaultValue: "No users are available on the Headscale server.")
        case .userNotFound(let name):
            return LocalizedStringResource("intent.error.user_not_found", defaultValue: "Headscale user “\(name)” was not found.")
        case .operationFailed(let detail):
            return LocalizedStringResource("intent.error.operation_failed", defaultValue: "Operation failed: \(detail)")
        }
    }
}

private struct HeadlessServerContext {
    let profile: ServerProfile
    let client: HeadscaleClient
}

private enum TailMeshIntentRuntime {
    static func resolveActiveServer() throws -> HeadlessServerContext {
        let profileStore = ServerProfileStore()
        let profiles = profileStore.loadProfiles()
        let selectedID = profileStore.loadSelectedServerID()
        guard let profile = profiles.first(where: { $0.id == selectedID }) ?? profiles.first else {
            throw TailMeshIntentError.noServerConfigured
        }
        let keychain = KeychainCredentialStore()
        guard let apiKey = try? keychain.loadAPIKey(for: profile.id), !apiKey.isEmpty else {
            throw TailMeshIntentError.missingCredentials
        }
        do {
            let client = try HeadscaleClient(profile: profile, apiKey: apiKey)
            return HeadlessServerContext(profile: profile, client: client)
        } catch {
            throw TailMeshIntentError.operationFailed(error.localizedDescription)
        }
    }

    static func syncWidgetSummary(profile: ServerProfile, overview: HSServerOverview?, nodes: [HSNode]) {
        let summary = TailMeshWidgetSummary.build(profile: profile, overview: overview, nodes: nodes)
        WidgetSummaryStore().save(summary)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - 1. Query Tailnet Status

struct GetTailnetStatusIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("intent.status.title", defaultValue: "Check Tailnet Status")
    static let description = IntentDescription(
        LocalizedStringResource("intent.status.description", defaultValue: "View current Headscale control plane health, online node count, and pending routes.")
    )
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let ctx = try TailMeshIntentRuntime.resolveActiveServer()
        do {
            async let ovTask = ctx.client.fetchOverview()
            async let nodesTask = ctx.client.listNodes()
            let (overview, nodes) = try await (ovTask, nodesTask)

            TailMeshIntentRuntime.syncWidgetSummary(profile: ctx.profile, overview: overview, nodes: nodes)

            let online = nodes.filter { $0.status() == .online }.count
            let exits = nodes.filter(\.isExitNode).count
            let pending = nodes.reduce(0) { $0 + $1.pendingRoutes.count }
            let healthText = overview.healthy
                ? String(localized: "intent.status.healthy", defaultValue: "Healthy")
                : String(localized: "intent.status.unhealthy", defaultValue: "Unhealthy")
            let summary = String(
                localized: "intent.status.summary",
                defaultValue: "\(ctx.profile.name) (\(healthText)): \(online)/\(nodes.count) nodes online, \(exits) exit nodes, \(pending) pending routes."
            )
            return .result(value: summary, dialog: IntentDialog(stringLiteral: summary))
        } catch {
            throw TailMeshIntentError.operationFailed(error.localizedDescription)
        }
    }
}

// MARK: - 2. List Online Nodes

struct ListOnlineNodesIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("intent.online_nodes.title", defaultValue: "List Online Nodes")
    static let description = IntentDescription(
        LocalizedStringResource("intent.online_nodes.description", defaultValue: "Return the names and Tailscale IPv4 addresses of currently online Headscale nodes for copying or notifications.")
    )
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ReturnsValue<[String]> & ProvidesDialog {
        let ctx = try TailMeshIntentRuntime.resolveActiveServer()
        do {
            let nodes = try await ctx.client.listNodes()
            let onlineNodes = nodes
                .filter { $0.status() == .online }
                .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }

            let lines = onlineNodes.map { node in
                if let ip = node.ipv4 {
                    return "\(node.displayName) — \(ip)"
                }
                return node.displayName
            }

            let dialog = onlineNodes.isEmpty
                ? String(localized: "intent.online_nodes.empty", defaultValue: "\(ctx.profile.name) currently has no online nodes.")
                : String(localized: "intent.online_nodes.count", defaultValue: "\(ctx.profile.name) currently has \(onlineNodes.count) online nodes.")
            return .result(value: lines, dialog: IntentDialog(stringLiteral: dialog))
        } catch {
            throw TailMeshIntentError.operationFailed(error.localizedDescription)
        }
    }
}

// MARK: - 3. Create Pre-Auth Key

struct CreateEphemeralAuthKeyIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("intent.create_key.title", defaultValue: "Create Headscale Auth Key")
    static let description = IntentDescription(
        LocalizedStringResource("intent.create_key.description", defaultValue: "Create a Pre-Auth Key and output a ready-to-run tailscale up command.")
    )
    static let openAppWhenRun = false

    @Parameter(title: LocalizedStringResource("intent.create_key.param.username", defaultValue: "Username (leave empty for first user)"))
    var userName: String?

    @Parameter(title: LocalizedStringResource("intent.create_key.param.hours", defaultValue: "Expiration (Hours)"), default: 2, inclusiveRange: (1, 2160))
    var expirationHours: Int

    @Parameter(title: LocalizedStringResource("intent.create_key.param.reusable", defaultValue: "Reusable"), default: false)
    var reusable: Bool

    @Parameter(title: LocalizedStringResource("intent.create_key.param.ephemeral", defaultValue: "Ephemeral"), default: true)
    var ephemeral: Bool

    @Parameter(title: LocalizedStringResource("intent.create_key.param.tags", defaultValue: "ACL Tags (comma-separated, optional)"))
    var tags: String?

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let ctx = try TailMeshIntentRuntime.resolveActiveServer()
        do {
            let users = try await ctx.client.listUsers()
            guard !users.isEmpty else {
                throw TailMeshIntentError.noUsersAvailable
            }

            let targetUser: HSUser
            if let requested = userName?.trimmingCharacters(in: .whitespacesAndNewlines), !requested.isEmpty {
                guard let found = users.first(where: { $0.name.caseInsensitiveCompare(requested) == .orderedSame }) else {
                    throw TailMeshIntentError.userNotFound(requested)
                }
                targetUser = found
            } else {
                targetUser = users[0]
            }

            let normalizedTags = try HeadscaleValidation.normalizeAndValidateTags(tags ?? "")
            let expiry = Date().addingTimeInterval(TimeInterval(max(1, expirationHours)) * 3600)
            let created = try await ctx.client.createPreAuthKey(
                CreatePreAuthKeyInput(
                    userID: targetUser.id,
                    userName: targetUser.name,
                    expiration: expiry,
                    reusable: reusable,
                    ephemeral: ephemeral,
                    aclTags: normalizedTags
                )
            )

            let overview = try? await ctx.client.fetchOverview()
            let serverURL = overview?.config?.serverURL ?? ctx.profile.baseURLString
            let command = HeadscaleValidation.buildTailscaleUpCommand(
                serverURL: serverURL,
                authKey: created.key,
                advertiseTags: normalizedTags
            )

            return .result(
                value: command,
                dialog: IntentDialog(
                    LocalizedStringResource(
                        "intent.create_key.dialog",
                        defaultValue: "Generated a pre-auth key command for user \(targetUser.name) valid for \(expirationHours) hours."
                    )
                )
            )
        } catch let intentError as TailMeshIntentError {
            throw intentError
        } catch {
            throw TailMeshIntentError.operationFailed(error.localizedDescription)
        }
    }
}

// MARK: - 4. Approve All Pending Routes

struct ApproveAllPendingRoutesIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("intent.approve_routes.title", defaultValue: "Approve All Pending Routes")
    static let description = IntentDescription(
        LocalizedStringResource("intent.approve_routes.description", defaultValue: "Automatically approve all pending subnet and exit node routes across Headscale nodes.")
    )
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let ctx = try TailMeshIntentRuntime.resolveActiveServer()
        do {
            let nodes = try await ctx.client.listNodes()
            let pendingNodes = nodes.filter { !$0.pendingRoutes.isEmpty }
            let totalPending = pendingNodes.reduce(0) { $0 + $1.pendingRoutes.count }

            guard totalPending > 0 else {
                return .result(
                    value: 0,
                    dialog: IntentDialog(
                        LocalizedStringResource("intent.approve_routes.none", defaultValue: "There are currently no pending routes to approve.")
                    )
                )
            }

            for node in pendingNodes {
                let merged = Array(Set(node.approvedRoutes).union(node.availableRoutes)).sorted()
                _ = try await ctx.client.setApprovedRoutes(nodeID: node.id, routes: merged)
            }

            let refreshedNodes = try await ctx.client.listNodes()
            let overview = try? await ctx.client.fetchOverview()
            TailMeshIntentRuntime.syncWidgetSummary(profile: ctx.profile, overview: overview, nodes: refreshedNodes)

            return .result(
                value: totalPending,
                dialog: IntentDialog(
                    LocalizedStringResource(
                        "intent.approve_routes.done",
                        defaultValue: "Approved \(totalPending) pending routes across \(pendingNodes.count) nodes."
                    )
                )
            )
        } catch {
            throw TailMeshIntentError.operationFailed(error.localizedDescription)
        }
    }
}

// MARK: - App Shortcuts Registration

struct TailMeshShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: GetTailnetStatusIntent(),
            phrases: [
                "Check Tailnet status in \(.applicationName)",
                "Check \(.applicationName) status"
            ],
            shortTitle: LocalizedStringResource("intent.status.short_title", defaultValue: "Tailnet Status"),
            systemImageName: "network"
        )
        AppShortcut(
            intent: ListOnlineNodesIntent(),
            phrases: [
                "List online nodes in \(.applicationName)",
                "Show online nodes in \(.applicationName)"
            ],
            shortTitle: LocalizedStringResource("intent.online_nodes.short_title", defaultValue: "Online Nodes"),
            systemImageName: "server.rack"
        )
        AppShortcut(
            intent: CreateEphemeralAuthKeyIntent(),
            phrases: [
                "Create auth key in \(.applicationName)",
                "Generate auth key in \(.applicationName)"
            ],
            shortTitle: LocalizedStringResource("intent.create_key.short_title", defaultValue: "Create Auth Key"),
            systemImageName: "key.fill"
        )
        AppShortcut(
            intent: ApproveAllPendingRoutesIntent(),
            phrases: [
                "Approve pending routes in \(.applicationName)",
                "Approve all routes in \(.applicationName)"
            ],
            shortTitle: LocalizedStringResource("intent.approve_routes.short_title", defaultValue: "Approve Routes"),
            systemImageName: "point.3.connected.trianglepath.dotted"
        )
    }
}
