import AssistantKit
import Foundation
import HeadscaleKit
import Observation

@MainActor
@Observable
final class TailMeshAssistantController {
    let manager: AssistantManager
    private weak var store: AppStore?

    init(store: AppStore) {
        self.store = store

        let toolGroups: [AssistantToolGroupDescriptor] = [
            AssistantToolGroupDescriptor(
                id: "tailnet_inspect",
                displayName: String(localized: "assistant.group.inspect.title", defaultValue: "Tailnet Diagnostics & Queries"),
                subtitle: String(localized: "assistant.group.inspect.subtitle", defaultValue: "Read node status, latency, route topology, and ACL policy"),
                systemImage: "network",
                isReadOnly: true
            ),
            AssistantToolGroupDescriptor(
                id: "tailnet_ops",
                displayName: String(localized: "assistant.group.ops.title", defaultValue: "Tailnet Operations"),
                subtitle: String(localized: "assistant.group.ops.subtitle", defaultValue: "Run approval-gated control plane actions such as approving routes"),
                systemImage: "wrench.and.screwdriver",
                isReadOnly: false
            ),
            .skillsDefault,
            .mcpDefault
        ]

        let welcomePrompts: [AssistantPromptPreset] = [
            AssistantPromptPreset(
                id: "tailnet-health",
                title: String(localized: "assistant.preset.health.title", defaultValue: "Network Health Check"),
                subtitle: String(localized: "assistant.preset.health.subtitle", defaultValue: "Check online rate, expired nodes, client updates, and pending routes"),
                systemImage: "heart.text.square",
                prompt: String(
                    localized: "assistant.preset.health.prompt",
                    defaultValue: "Please use diagnostic tools to analyze my current Headscale Tailnet health: online/offline nodes, expiring or expired devices, nodes with available client updates, and pending routes, then give clear troubleshooting and optimization advice."
                )
            ),
            AssistantPromptPreset(
                id: "latency-derp",
                title: String(localized: "assistant.preset.latency.title", defaultValue: "Latency & DERP Diagnostics"),
                subtitle: String(localized: "assistant.preset.latency.subtitle", defaultValue: "Measure node RTT latency and analyze relays & direct endpoints"),
                systemImage: "waveform.path.ecg",
                prompt: String(
                    localized: "assistant.preset.latency.prompt",
                    defaultValue: "Please measure live latency for online nodes and analyze each node's DERP relay latencies and direct endpoints to identify high-latency or poorly connected nodes with troubleshooting advice."
                )
            ),
            AssistantPromptPreset(
                id: "acl-audit",
                title: String(localized: "assistant.preset.acl.title", defaultValue: "ACL Security Audit"),
                subtitle: String(localized: "assistant.preset.acl.subtitle", defaultValue: "Review HuJSON permission boundaries, tagOwners, and potential risks"),
                systemImage: "shield.lefthalf.filled",
                prompt: String(
                    localized: "assistant.preset.acl.prompt",
                    defaultValue: "Please read the current Headscale ACL policy and audit it against existing users and node tags. Point out overly permissive rules, tags missing tagOwners, or improvements, with ready-to-use examples."
                )
            ),
            AssistantPromptPreset(
                id: "route-topology",
                title: String(localized: "assistant.preset.routes.title", defaultValue: "Route Topology Analysis"),
                subtitle: String(localized: "assistant.preset.routes.subtitle", defaultValue: "Review exit gateways, subnet forwarding, and potential prefix conflicts"),
                systemImage: "point.3.connected.trianglepath.dotted",
                prompt: String(
                    localized: "assistant.preset.routes.prompt",
                    defaultValue: "Please analyze all advertised and approved subnet routes and exit node configurations, check for overlapping subnets, offline gateways, or pending routes, and summarize the forwarding topology clearly."
                )
            )
        ]

        let config = AssistantConfiguration(
            appName: "TailMesh",
            assistantName: String(localized: "assistant.name", defaultValue: "TailMesh AI Assistant"),
            storageNamespace: "xyz.2020713.headscale.assistant",
            keychainService: "xyz.2020713.headscale.assistant.apikeys",
            diskDirectoryName: "TailMeshAssistant",
            defaultClientName: "TailMesh AI",
            askModeSystemPrompt: String(
                localized: "assistant.system_prompt.ask",
                defaultValue: """
                You are the built-in Headscale / Tailscale network analysis assistant in TailMesh (currently in read-only Ask mode).
                Rules:
                1. Always reply in the user's language (defaulting to English), leading with key conclusions and risk assessments before structured details and suggestions.
                2. Never fabricate nodes, IPs, latencies, or policy content; if live node details, latency probing, or ACL inspection are needed, call `request_agent_mode` to switch to Agent mode.
                3. Never ask for or expose any Headscale API Key, plaintext Pre-Auth Key, or OAuth Secret.
                """
            ),
            agentModeSystemPrompt: String(
                localized: "assistant.system_prompt.agent",
                defaultValue: """
                You are the built-in Headscale / Tailscale network operations and diagnostics expert in TailMesh (Agent mode).
                Rules:
                1. Always reply in the user's language (defaulting to English), leading with impact and conclusions before concrete checks and actionable recommendations.
                2. Before answering any question about live Tailnet status, node latency, route topology, or ACL policy, call the relevant diagnostic tools to fetch real data—never guess.
                3. Write each tool's `reason` parameter concisely and naturally in the user's language explaining the purpose of the call.
                4. Operations that modify control-plane state (such as approving routes) are gated by an approval card; if the user denies it, respect their decision and do not retry.
                5. Never ask for, read, or output plaintext API Keys, Pre-Auth Keys, or OAuth Secrets.
                """
            ),
            toolGroups: toolGroups,
            defaultWelcomePrompts: welcomePrompts,
            operationToolNames: ["probe_node_latencies", "approve_pending_routes"],
            privacyFootnote: String(
                localized: "assistant.privacy_footnote",
                defaultValue: "AI API keys and Headscale credentials are encrypted in your local Keychain; write operations always require explicit approval."
            )
        )

        self.manager = AssistantManager(configuration: config)
        wireProviders()
    }

    private func wireProviders() {
        manager.dynamicToolsProvider = { [weak self] _, enabledGroups in
            guard let self, let store = self.store else { return [] }
            var tools: [any AssistantTool] = []
            if enabledGroups.contains("tailnet_inspect") {
                tools.append(InspectTailnetOverviewTool(store: store))
                tools.append(ListNodesDetailTool(store: store))
                tools.append(InspectRoutesTopologyTool(store: store))
                tools.append(InspectACLPolicyTool(store: store))
                tools.append(ProbeNodeLatenciesTool(store: store))
            }
            if enabledGroups.contains("tailnet_ops") {
                tools.append(ApprovePendingRoutesTool(store: store))
            }
            return tools
        }

        manager.dynamicSystemContextProvider = { [weak self] _, compactForOnDevice in
            guard let self, let store = self.store else { return "" }
            return self.buildLiveContext(store: store, compact: compactForOnDevice)
        }
    }

    private func buildLiveContext(store: AppStore, compact: Bool) -> String {
        guard let profile = store.selectedProfile else {
            return String(localized: "assistant.context.no_server", defaultValue: "Current state: No Headscale server configured yet.")
        }
        let unknown = String(localized: "common.unknown", defaultValue: "Unknown")
        let version = store.overview?.version?.displayVersion ?? unknown
        let healthy = store.overview?.healthy == true
            ? String(localized: "assistant.status.normal", defaultValue: "Healthy")
            : String(localized: "assistant.status.abnormal", defaultValue: "Abnormal / Needs check")
        let dns = store.effectiveMagicDNSDomain ?? String(localized: "common.unconfigured", defaultValue: "Not configured")
        let policyMode = store.overview?.config?.policyMode ?? unknown
        let apiCaps = [
            store.capabilities.supportsV1 ? "v1" : nil,
            store.capabilities.supportsV2 ? "v2" : nil,
            store.capabilities.supportsV0 ? "headscale/v0" : nil
        ].compactMap { $0 }.joined(separator: ", ")
        let effectiveAPI = apiCaps.isEmpty ? store.capabilities.preferredPrimaryAPI : apiCaps

        var lines: [String] = [
            String(localized: "assistant.context.active_instance", defaultValue: "Active Headscale instance: \(profile.name) (\(profile.hostDisplay))"),
            String(localized: "assistant.context.control_plane", defaultValue: "Control plane: \(healthy) · Version: \(version) · API: \(effectiveAPI)"),
            String(localized: "assistant.context.dns_policy", defaultValue: "MagicDNS: \(dns) · ACL mode: \(policyMode)"),
            String(
                localized: "assistant.context.network_overview",
                defaultValue: "Overview: \(store.nodes.count) nodes (\(store.onlineNodeCount) online / \(store.offlineNodeCount) offline / \(store.expiredNodeCount) expired), \(store.exitNodeCount) exit nodes, \(store.routeEntries.count) routes (\(store.pendingRouteCount) pending), \(store.users.count) users."
            )
        ]

        if !compact {
            let onlineNodes = store.nodes.filter(\.online).prefix(12)
            if !onlineNodes.isEmpty {
                lines.append(String(localized: "assistant.context.online_summary_header", defaultValue: "Online nodes summary (up to 12):"))
                for n in onlineNodes {
                    let ip = n.ipv4 ?? String(localized: "assistant.context.no_ipv4", defaultValue: "No IPv4")
                    let os = n.enrichment?.osDisplayName ?? String(localized: "assistant.context.unknown_os", defaultValue: "Unknown OS")
                    let rtt: String = {
                        if let ip4 = n.ipv4, case .measured(let ms) = store.latencies[ip4] {
                            return String(format: "%.1fms", ms)
                        }
                        return String(localized: "assistant.context.unmeasured", defaultValue: "Not probed")
                    }()
                    let routesNote = n.hasAnyRoutes
                        ? String(localized: "assistant.context.routes_note", defaultValue: " · Routes[approved:\(n.approvedRoutes.count)/pending:\(n.pendingRoutes.count)]")
                        : ""
                    lines.append("- #\(n.id) \(n.displayName) (\(ip), \(os), \(rtt)\(routesNote))")
                }
            }
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - 1. Inspect Tailnet Overview Tool (Read-Only)

private final class InspectTailnetOverviewTool: AssistantTool, @unchecked Sendable {
    private weak var store: AppStore?

    init(store: AppStore) { self.store = store }

    let functionName = "inspect_tailnet_overview"
    let displayName = String(localized: "assistant.tool.overview.title", defaultValue: "Inspect Tailnet Overview")
    let activeStatusText = String(localized: "assistant.tool.overview.active", defaultValue: "Reading control plane and Tailnet overview…")
    let systemImage = "server.rack"
    let groupID = "tailnet_inspect"
    let access: AssistantToolAccess = .readOnly

    let schema = LLMToolSchema(
        name: "inspect_tailnet_overview",
        description: "Get live Headscale control plane health, version, API capabilities, DNS/ACL configuration, user list, and aggregate node/route counts.",
        inputSchema: [
            "type": "object",
            "properties": [
                "refresh": [
                    "type": "boolean",
                    "description": "Whether to force a fresh API sync before returning the overview."
                ]
            ]
        ]
    )

    func execute(_ arguments: AssistantToolArguments, context: AssistantToolContext) async throws -> AssistantToolOutput {
        guard let store else {
            throw AssistantToolError.failure(String(localized: "assistant.tool.error.store_unavailable", defaultValue: "AppStore is unavailable"))
        }
        let shouldRefresh = arguments.decodedJSONValue()["refresh"]?.bool ?? false
        if shouldRefresh {
            await store.refreshAll(silent: true)
        }

        return await MainActor.run {
            guard let profile = store.selectedProfile else {
                return AssistantToolOutput(
                    text: String(localized: "assistant.tool.error.no_server", defaultValue: "No Headscale server is configured."),
                    isError: true
                )
            }
            let ov = store.overview
            let unknown = String(localized: "common.unknown", defaultValue: "Unknown")
            let healthStr = ov?.healthy == true
                ? String(localized: "assistant.status.running_ok", defaultValue: "Healthy")
                : String(localized: "nav.status.unhealthy", defaultValue: "Connection issue")
            let dbStr = ov?.databaseConnected == true
                ? String(localized: "assistant.status.normal", defaultValue: "Healthy")
                : String(localized: "assistant.status.unknown_or_abnormal", defaultValue: "Unknown / Abnormal")
            let verDisplay = ov?.version?.displayVersion ?? unknown
            let runtimeInfo = "\(ov?.version?.goVersion ?? "") \(ov?.version?.arch ?? "")".trimmingCharacters(in: .whitespaces)
            let dnsStr = store.effectiveMagicDNSDomain ?? String(localized: "common.unconfigured", defaultValue: "Not configured")
            let modeStr = ov?.config?.policyMode ?? unknown
            let userList = store.users.map { "\($0.name)(#\($0.id))" }.joined(separator: ", ")
            let activeKeysCount = store.preAuthKeys.filter { $0.status() == .active }.count

            var lines: [String] = [
                String(localized: "assistant.tool.overview.server", defaultValue: "Server: \(profile.name) (\(profile.baseURLString))"),
                String(localized: "assistant.tool.overview.health", defaultValue: "Health: \(healthStr)"),
                String(localized: "assistant.tool.overview.database", defaultValue: "Database: \(dbStr)"),
                String(localized: "assistant.tool.overview.version", defaultValue: "Version: \(verDisplay) (\(runtimeInfo))"),
                String(
                    localized: "assistant.tool.overview.capabilities",
                    defaultValue: "Capabilities: primary=\(store.capabilities.preferredPrimaryAPI) | v1=\(String(store.capabilities.supportsV1)), v2=\(String(store.capabilities.supportsV2)), v0=\(String(store.capabilities.supportsV0))"
                ),
                String(localized: "assistant.tool.overview.dns_acl", defaultValue: "MagicDNS: \(dnsStr) | ACL mode: \(modeStr)"),
                String(
                    localized: "assistant.tool.overview.stats",
                    defaultValue: "Stats: \(store.nodes.count) nodes (\(store.onlineNodeCount) online, \(store.offlineNodeCount) offline, \(store.expiredNodeCount) expired), \(store.exitNodeCount) exit nodes, \(store.routeEntries.count) routes (\(store.pendingRouteCount) pending)"
                ),
                String(localized: "assistant.tool.overview.users", defaultValue: "Users (\(store.users.count)): \(userList)"),
                String(localized: "assistant.tool.overview.preauth_keys", defaultValue: "Pre-Auth Keys: \(store.preAuthKeys.count) (\(activeKeysCount) active)"),
                String(localized: "assistant.tool.overview.api_oauth", defaultValue: "API Keys: \(store.apiKeys.count) · OAuth Clients: \(store.oauthClients.count)")
            ]
            if let updated = store.lastUpdatedAt {
                lines.append(String(localized: "assistant.tool.overview.updated_at", defaultValue: "Last updated: \(TimeDisplay.absolute(updated))"))
            }
            return AssistantToolOutput(text: lines.joined(separator: "\n"), targets: [profile.name])
        }
    }
}

// MARK: - 2. List Nodes Detail Tool (Read-Only)

private final class ListNodesDetailTool: AssistantTool, @unchecked Sendable {
    private weak var store: AppStore?

    init(store: AppStore) { self.store = store }

    let functionName = "list_nodes_detail"
    let displayName = String(localized: "assistant.tool.nodes.title", defaultValue: "List Node Details")
    let activeStatusText = String(localized: "assistant.tool.nodes.active", defaultValue: "Reading node details and relay latencies…")
    let systemImage = "list.bullet.rectangle"
    let groupID = "tailnet_inspect"
    let access: AssistantToolAccess = .readOnly

    let schema = LLMToolSchema(
        name: "list_nodes_detail",
        description: "List Tailnet nodes with IPv4/IPv6, OS, client version, update availability, expiry, tags, measured RTT latency, DERP relay latencies, endpoints, and routes.",
        inputSchema: [
            "type": "object",
            "properties": [
                "filter": [
                    "type": "string",
                    "enum": ["all", "online", "offline", "expired", "exit", "pending_routes"],
                    "description": "Filter nodes by status or role (default: all)."
                ],
                "query": [
                    "type": "string",
                    "description": "Optional substring filter matching node name, IP, user, OS, or tag."
                ]
            ]
        ]
    )

    func execute(_ arguments: AssistantToolArguments, context: AssistantToolContext) async throws -> AssistantToolOutput {
        guard let store else {
            throw AssistantToolError.failure(String(localized: "assistant.tool.error.store_unavailable", defaultValue: "AppStore is unavailable"))
        }
        let args = arguments.decodedJSONValue()
        let filter = args["filter"]?.string?.lowercased() ?? "all"
        let query = args["query"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""

        return await MainActor.run {
            let matched = store.nodes.filter { node in
                switch filter {
                case "online": if !node.online { return false }
                case "offline": if node.online { return false }
                case "expired": if !node.isExpired() { return false }
                case "exit": if !node.isExitNode { return false }
                case "pending_routes": if node.pendingRoutes.isEmpty { return false }
                default: break
                }
                if !query.isEmpty {
                    let hay = "\(node.displayName) \(node.name) \(node.ipv4 ?? "") \(node.userLabel) \(node.tags.joined(separator: " ")) \(node.enrichment?.osDisplayName ?? "")".lowercased()
                    if !hay.contains(query) { return false }
                }
                return true
            }

            if matched.isEmpty {
                return AssistantToolOutput(
                    text: String(localized: "assistant.tool.nodes.empty", defaultValue: "No nodes matched filter “\(filter)”.")
                )
            }

            var lines: [String] = [
                String(localized: "assistant.tool.nodes.header", defaultValue: "Matched \(matched.count) nodes (filter=\(filter)):")
            ]
            let updateTag = String(localized: "assistant.tool.nodes.update_tag", defaultValue: "[Update available]")
            let userField = String(localized: "nodes.col.user", defaultValue: "User")
            let latencyField = String(localized: "nodes.col.latency", defaultValue: "Latency")
            let expiryField = String(localized: "nodes.field.expiry", defaultValue: "Expiry")

            for n in matched {
                let status: String = {
                    if n.isExpired() { return String(localized: "common.expired", defaultValue: "Expired") }
                    if n.online { return String(localized: "common.online", defaultValue: "Online") }
                    return String(localized: "assistant.tool.nodes.offline_seen", defaultValue: "Offline(\(TimeDisplay.relative(n.lastSeen)))")
                }()
                let os = n.enrichment?.osDisplayName ?? String(localized: "assistant.context.unknown_os", defaultValue: "Unknown OS")
                let ver = n.enrichment?.clientVersion.map { "TS \($0)\(n.enrichment?.updateAvailable == true ? updateTag : "")" } ?? ""
                let rtt: String = {
                    guard let ip = n.ipv4, let res = store.latencies[ip] else {
                        return String(localized: "assistant.context.unmeasured", defaultValue: "Not probed")
                    }
                    switch res {
                    case .measured(let ms): return String(format: "%.1fms", ms)
                    case .timeout: return String(localized: "assistant.tool.nodes.icmp_timeout", defaultValue: "ICMP timeout")
                    }
                }()
                let derp = n.enrichment?.derpLatencies.prefix(2).map {
                    "\($0.regionName)\($0.preferred ? "*" : ""):\(String(format: "%.0fms", $0.latencyMs))"
                }.joined(separator: ", ") ?? ""
                let tags = n.tags.isEmpty ? "" : " | tags=[\(n.tags.joined(separator: ","))]"
                let routes = n.hasAnyRoutes ? " | routes(approved=[\(n.approvedRoutes.joined(separator: ","))], pending=[\(n.pendingRoutes.joined(separator: ","))])" : ""
                let expiry = n.enrichment?.keyExpiryDisabled == true || n.expiry == nil
                    ? String(localized: "common.permanent", defaultValue: "Never")
                    : TimeDisplay.absolute(n.expiry)
                lines.append("- #\(n.id) \(n.displayName) | \(status) | IPv4=\(n.ipv4 ?? "—") | \(userField)=\(n.userLabel) | \(os) \(ver) | \(latencyField)=\(rtt)\(derp.isEmpty ? "" : " | DERP=[\(derp)]") | \(expiryField)=\(expiry)\(tags)\(routes)")
            }
            return AssistantToolOutput(text: lines.joined(separator: "\n"), targets: matched.prefix(5).map(\.displayName))
        }
    }
}

// MARK: - 3. Inspect Routes & Topology Tool (Read-Only)

private final class InspectRoutesTopologyTool: AssistantTool, @unchecked Sendable {
    private weak var store: AppStore?

    init(store: AppStore) { self.store = store }

    let functionName = "inspect_routes_topology"
    let displayName = String(localized: "assistant.tool.routes.title", defaultValue: "Analyze Routes & Exit Topology")
    let activeStatusText = String(localized: "assistant.tool.routes.active", defaultValue: "Analyzing routing table and gateways…")
    let systemImage = "point.3.connected.trianglepath.dotted"
    let groupID = "tailnet_inspect"
    let access: AssistantToolAccess = .readOnly

    let schema = LLMToolSchema(
        name: "inspect_routes_topology",
        description: "Inspect all advertised, approved, and pending subnet routes and exit nodes, grouped by gateway node, including potential duplicate prefix detection.",
        inputSchema: [
            "type": "object",
            "properties": [:]
        ]
    )

    func execute(_ arguments: AssistantToolArguments, context: AssistantToolContext) async throws -> AssistantToolOutput {
        guard let store else {
            throw AssistantToolError.failure(String(localized: "assistant.tool.error.store_unavailable", defaultValue: "AppStore is unavailable"))
        }
        return await MainActor.run {
            let entries = store.routeEntries
            if entries.isEmpty {
                return AssistantToolOutput(
                    text: String(localized: "assistant.tool.routes.empty", defaultValue: "No nodes are currently advertising subnet or exit node routes.")
                )
            }

            var prefixCounts: [String: Int] = [:]
            for e in entries where !e.isExitRoute {
                prefixCounts[e.prefix, default: 0] += 1
            }
            let duplicates = prefixCounts.filter { $0.value > 1 }.map(\.key).sorted()

            let approvedCount = entries.filter(\.isApproved).count
            let pendingCount = entries.filter(\.isPending).count
            let exitCount = entries.filter(\.isExitRoute).count
            var lines: [String] = [
                String(
                    localized: "assistant.tool.routes.summary",
                    defaultValue: "Total \(entries.count) routes (\(approvedCount) approved / \(pendingCount) pending / \(exitCount) exit routes):"
                )
            ]
            if !duplicates.isEmpty {
                let dupList = duplicates.joined(separator: ", ")
                lines.append(
                    String(
                        localized: "assistant.tool.routes.duplicates",
                        defaultValue: "⚠️ Duplicate subnet prefixes advertised by multiple nodes (HA failover or potential conflict): \(dupList)"
                    )
                )
            }

            let byNode = Dictionary(grouping: entries, by: \.nodeName)
            for (nodeName, nodeEntries) in byNode.sorted(by: { $0.key < $1.key }) {
                let online = nodeEntries.first?.nodeOnline == true
                    ? String(localized: "common.online", defaultValue: "Online")
                    : String(localized: "assistant.tool.routes.offline_warning", defaultValue: "Offline⚠️")
                let ip = nodeEntries.first?.nodeIPv4 ?? "—"
                lines.append(String(localized: "assistant.tool.routes.gateway_header", defaultValue: "Gateway \(nodeName) (\(ip), \(online)):"))
                for e in nodeEntries {
                    let kind = e.isExitRoute
                        ? String(localized: "common.exit", defaultValue: "Exit")
                        : String(localized: "common.subnet", defaultValue: "Subnet")
                    let state = e.isApproved
                        ? String(localized: "routes.status.approved", defaultValue: "Approved")
                        : String(localized: "routes.status.pending", defaultValue: "Pending")
                    lines.append("  • \(e.prefix) [\(kind) · \(state)]")
                }
            }
            return AssistantToolOutput(text: lines.joined(separator: "\n"), targets: Array(byNode.keys))
        }
    }
}

// MARK: - 4. Inspect ACL Policy Tool (Read-Only)

private final class InspectACLPolicyTool: AssistantTool, @unchecked Sendable {
    private weak var store: AppStore?

    init(store: AppStore) { self.store = store }

    let functionName = "inspect_acl_policy"
    let displayName = String(localized: "assistant.tool.policy.title", defaultValue: "Inspect ACL Policy")
    let activeStatusText = String(localized: "assistant.tool.policy.active", defaultValue: "Fetching server HuJSON ACL policy…")
    let systemImage = "shield.lefthalf.filled"
    let groupID = "tailnet_inspect"
    let access: AssistantToolAccess = .readOnly

    let schema = LLMToolSchema(
        name: "inspect_acl_policy",
        description: "Fetch and inspect the current Headscale HuJSON ACL policy, policy mode (database or file), and local revision count for security auditing.",
        inputSchema: [
            "type": "object",
            "properties": [:]
        ]
    )

    func execute(_ arguments: AssistantToolArguments, context: AssistantToolContext) async throws -> AssistantToolOutput {
        guard let store else {
            throw AssistantToolError.failure(String(localized: "assistant.tool.error.store_unavailable", defaultValue: "AppStore is unavailable"))
        }
        await store.loadPolicy(silent: true)

        return await MainActor.run {
            let mode = store.overview?.config?.policyMode ?? "database"
            let raw = store.currentPolicy?.policy.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if raw.isEmpty {
                return AssistantToolOutput(
                    text: String(
                        localized: "assistant.tool.policy.empty",
                        defaultValue: "ACL mode: \(mode)\nThe server policy is currently empty (Headscale defaults to allow-all; consider configuring least-privilege ACLs and tagOwners)."
                    )
                )
            }
            let updated = TimeDisplay.absolute(store.currentPolicy?.updatedAt)
            let header = String(
                localized: "assistant.tool.policy.header",
                defaultValue: "ACL mode: \(mode) · Updated: \(updated) · Local revisions: \(store.policyRevisions.count)"
            )
            return AssistantToolOutput(text: "\(header)\n\n```hujson\n\(raw)\n```", targets: ["ACL Policy"])
        }
    }
}

// MARK: - 5. Probe Node Latencies Tool (Read-Only Live Diagnostics)

private final class ProbeNodeLatenciesTool: AssistantTool, @unchecked Sendable {
    private weak var store: AppStore?

    init(store: AppStore) { self.store = store }

    let functionName = "probe_node_latencies"
    let displayName = String(localized: "assistant.tool.latency.title", defaultValue: "Probe Node Latencies")
    let activeStatusText = String(localized: "assistant.tool.latency.active", defaultValue: "Probing ICMP latency across online nodes…")
    let systemImage = "waveform.path.ecg"
    let groupID = "tailnet_inspect"
    let access: AssistantToolAccess = .readOnly

    let schema = LLMToolSchema(
        name: "probe_node_latencies",
        description: "Trigger real concurrent ICMP latency probing against all online Tailnet nodes and return measured RTT latencies and timeouts.",
        inputSchema: [
            "type": "object",
            "properties": [:]
        ]
    )

    func execute(_ arguments: AssistantToolArguments, context: AssistantToolContext) async throws -> AssistantToolOutput {
        guard let store else {
            throw AssistantToolError.failure(String(localized: "assistant.tool.error.store_unavailable", defaultValue: "AppStore is unavailable"))
        }
        await store.probeLatencies()

        return await MainActor.run {
            let onlineNodes = store.nodes.filter(\.online)
            if onlineNodes.isEmpty {
                return AssistantToolOutput(
                    text: String(localized: "assistant.tool.latency.no_online", defaultValue: "There are currently no online nodes to probe.")
                )
            }
            var lines: [String] = [
                String(localized: "assistant.tool.latency.header", defaultValue: "Concurrent ICMP probe results (\(onlineNodes.count) online nodes):")
            ]
            let sorted = onlineNodes.sorted { a, b in
                let va = a.ipv4.flatMap { store.latencies[$0] }.flatMap { if case .measured(let ms) = $0 { return ms } else { return nil } } ?? 999_999
                let vb = b.ipv4.flatMap { store.latencies[$0] }.flatMap { if case .measured(let ms) = $0 { return ms } else { return nil } } ?? 999_999
                return va < vb
            }
            for n in sorted {
                let ip = n.ipv4 ?? String(localized: "assistant.context.no_ipv4", defaultValue: "No IPv4")
                let reading: String = {
                    guard let ip4 = n.ipv4, let res = store.latencies[ip4] else {
                        return String(localized: "assistant.tool.latency.no_response", defaultValue: "No response")
                    }
                    switch res {
                    case .measured(let ms): return String(format: "%.1f ms", ms)
                    case .timeout:
                        return String(
                            localized: "assistant.tool.latency.timeout_detail",
                            defaultValue: "Timeout (may not be on the same Tailnet or ICMP blocked)"
                        )
                    }
                }()
                lines.append("- \(n.displayName) (\(ip)): \(reading)")
            }
            return AssistantToolOutput(text: lines.joined(separator: "\n"), targets: sorted.prefix(5).map(\.displayName))
        }
    }
}

// MARK: - 6. Approve Pending Routes Tool (Approval-Gated Write Operation)

private final class ApprovePendingRoutesTool: AssistantTool, @unchecked Sendable {
    private weak var store: AppStore?

    init(store: AppStore) { self.store = store }

    let functionName = "approve_pending_routes"
    let displayName = String(localized: "assistant.tool.approve_routes.title", defaultValue: "Approve Pending Routes")
    let activeStatusText = String(localized: "assistant.tool.approve_routes.active", defaultValue: "Waiting for approval to apply routes…")
    let systemImage = "checkmark.circle.fill"
    let groupID = "tailnet_ops"
    let access: AssistantToolAccess = .approvalGated
    let argumentOrder = ["reason", "node_name"]

    let schema = LLMToolSchema(
        name: "approve_pending_routes",
        description: "Approve all pending advertised routes on the Tailnet (or for a specific gateway node). Always requires explicit inline user approval.",
        inputSchema: [
            "type": "object",
            "properties": [
                "node_name": [
                    "type": "string",
                    "description": "Optional specific node display name; omit to approve all pending routes across the tailnet."
                ]
            ]
        ]
    )

    func riskAssessment(for arguments: AssistantToolArguments) -> AssistantRiskAssessment {
        AssistantRiskAssessment(
            level: .modify,
            reasons: [
                String(
                    localized: "assistant.tool.approve_routes.risk_reason",
                    defaultValue: "Enabling subnet or exit route forwarding will route Tailnet traffic through the corresponding gateway"
                )
            ]
        )
    }

    func execute(_ arguments: AssistantToolArguments, context: AssistantToolContext) async throws -> AssistantToolOutput {
        guard let store else {
            throw AssistantToolError.failure(String(localized: "assistant.tool.error.store_unavailable", defaultValue: "AppStore is unavailable"))
        }
        let targetNodeName = arguments.decodedJSONValue()["node_name"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines)

        let pendingSummary: (count: Int, detail: String, targetNode: HSNode?) = await MainActor.run {
            if let name = targetNodeName, !name.isEmpty {
                let match = store.nodes.first { $0.displayName.caseInsensitiveCompare(name) == .orderedSame || $0.name.caseInsensitiveCompare(name) == .orderedSame }
                let routes = match?.pendingRoutes ?? []
                let detailText = match.map { "\($0.displayName): \(routes.joined(separator: ", "))" }
                    ?? String(localized: "assistant.tool.approve_routes.node_not_found", defaultValue: "Node not found: \(name)")
                return (routes.count, detailText, match)
            } else {
                let pending = store.routeEntries.filter(\.isPending)
                let desc = pending.map { "\($0.nodeName) → \($0.prefix)" }.joined(separator: "\n")
                return (pending.count, desc, nil)
            }
        }

        guard pendingSummary.count > 0 else {
            return AssistantToolOutput(
                text: String(localized: "assistant.tool.approve_routes.none_pending", defaultValue: "There are currently no pending routes to approve.")
            )
        }

        let allPendingTarget = String(localized: "assistant.tool.approve_routes.all_target", defaultValue: "All Pending Routes")

        if let gate = context.approvalGate {
            let decision = await gate.request(
                AssistantApprovalRequest(
                    conversationID: context.conversationID,
                    client: context.clientName,
                    toolName: functionName,
                    title: String(localized: "assistant.tool.approve_routes.confirm_title", defaultValue: "Approve \(pendingSummary.count) pending routes"),
                    icon: systemImage,
                    reason: context.reason,
                    detail: pendingSummary.detail,
                    argumentsJSON: context.rawArgumentsJSON,
                    argumentOrder: context.argumentOrder,
                    targets: targetNodeName.map { [$0] } ?? [allPendingTarget],
                    risk: riskAssessment(for: arguments)
                )
            )
            if decision == .deny {
                throw AssistantToolError.denied
            }
        }

        if let targetNode = pendingSummary.targetNode {
            await store.approveRoutes(for: targetNode, routes: targetNode.allKnownRoutes)
            return AssistantToolOutput(
                text: String(
                    localized: "assistant.tool.approve_routes.done_node",
                    defaultValue: "Approved \(pendingSummary.count) routes for node “\(targetNode.displayName)”."
                ),
                targets: [targetNode.displayName]
            )
        } else {
            await store.approveAllPendingRoutes()
            return AssistantToolOutput(
                text: String(
                    localized: "assistant.tool.approve_routes.done_all",
                    defaultValue: "Approved \(pendingSummary.count) pending routes across the network."
                ),
                targets: [allPendingTarget]
            )
        }
    }
}
