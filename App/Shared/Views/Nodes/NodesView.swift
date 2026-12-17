import SwiftUI
import HeadscaleKit

enum NodeFilter: String, CaseIterable, Identifiable {
    case all
    case online
    case offline
    case pending
    case expired

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return String(localized: "common.all", defaultValue: "All")
        case .online: return String(localized: "common.online", defaultValue: "Online")
        case .offline: return String(localized: "common.offline", defaultValue: "Offline")
        case .pending: return String(localized: "nodes.filter.pending", defaultValue: "Pending Routes")
        case .expired: return String(localized: "common.expired", defaultValue: "Expired")
        }
    }

    var shortChipTitle: String {
        switch self {
        case .all: return String(localized: "common.all", defaultValue: "All")
        case .online: return String(localized: "common.online", defaultValue: "Online")
        case .offline: return String(localized: "common.offline", defaultValue: "Offline")
        case .pending: return String(localized: "routes.status.pending", defaultValue: "Pending")
        case .expired: return String(localized: "common.expired", defaultValue: "Expired")
        }
    }

    var dotColor: Color? {
        switch self {
        case .all: return nil
        case .online: return SlackWater.healthyGreen
        case .offline: return SlackWater.tertiary
        case .pending: return SlackWater.sunAmber
        case .expired: return SlackWater.nowRed
        }
    }
}

enum NodeSortOrder: String, CaseIterable, Identifiable {
    case status
    case name
    case ipv4
    case latency
    case lastSeen

    var id: String { rawValue }

    var title: String {
        switch self {
        case .status: return String(localized: "nodes.sort.status", defaultValue: "Status First")
        case .name: return String(localized: "nodes.sort.name", defaultValue: "Node Name")
        case .ipv4: return String(localized: "nodes.sort.ipv4", defaultValue: "IPv4 Address")
        case .latency: return String(localized: "nodes.sort.latency", defaultValue: "Live Latency")
        case .lastSeen: return String(localized: "nodes.sort.last_seen", defaultValue: "Last Seen")
        }
    }
}

struct NodesView: View {
    @Environment(AppStore.self) private var store
    @Environment(TailMeshAssistantController.self) private var assistantController
    @Environment(\.colorScheme) private var colorScheme

    @State private var searchText = ""
    @State private var filter: NodeFilter = .all
    @State private var sortOrder: NodeSortOrder = .status
    @State private var selectedNodeID: HSNode.ID?
    @State private var showInspector = false

    @State private var renamingNode: HSNode?
    @State private var routingNode: HSNode?
    @State private var taggingNode: HSNode?
    @State private var expiringNode: HSNode?
    @State private var deletingNode: HSNode?
    @State private var iconPickingNode: HSNode?

    private var selectedNode: HSNode? {
        guard let selectedNodeID else { return nil }
        return store.nodes.first { $0.id == selectedNodeID }
    }

    private var averageLatencyMs: Double? {
        let values: [Double] = store.nodes.compactMap { node in
            guard node.online, let ip = node.ipv4, case .measured(let ms) = store.latencies[ip] else { return nil }
            return ms
        }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private var onlinePercentText: String {
        guard !store.nodes.isEmpty else { return "—" }
        let pct = Int(round(Double(store.onlineNodeCount) / Double(store.nodes.count) * 100.0))
        return "\(pct)%"
    }

    private var averageLatencyShortText: String {
        guard let avg = averageLatencyMs else { return "—" }
        return avg < 10 ? String(format: "%.1fms", avg) : String(format: "%.0fms", avg)
    }

    private var telemetryWavePoints: [MeshTelemetryWaveView.TelemetryPoint] {
        store.nodes
            .filter(\.online)
            .sorted { a, b in
                a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            }
            .map { node in
                let ms: Double? = {
                    guard let ip = node.ipv4, case .measured(let value) = store.latencies[ip] else { return nil }
                    return value
                }()
                return MeshTelemetryWaveView.TelemetryPoint(
                    id: node.id,
                    label: node.displayName,
                    valueMs: ms,
                    isOnline: node.online
                )
            }
    }

    private var telemetryAxisLabels: [String] {
        let onlineNodes = store.nodes.filter(\.online)
        let measured = onlineNodes.compactMap { node -> Double? in
            guard let ip = node.ipv4, case .measured(let ms) = store.latencies[ip] else { return nil }
            return ms
        }
        if measured.count >= 2, let best = measured.min(), let worst = measured.max() {
            let fmt: (Double) -> String = { $0 < 10 ? String(format: "%.1fms", $0) : String(format: "%.0fms", $0) }
            return [fmt(best), averageLatencyShortText, fmt(worst)]
        }
        var parts: [String] = []
        if let gen = store.overview?.capabilities.generation.rawValue {
            parts.append(gen)
        }
        if let ver = store.overview?.version?.displayVersion {
            parts.append(ver)
        }
        parts.append("\(store.onlineNodeCount)/\(store.nodes.count)")
        return parts
    }

    private var navigationSubtitleText: String {
        var parts: [String] = []
        if !store.nodes.isEmpty {
            parts.append(String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online"))
        }
        if let domain = store.effectiveMagicDNSDomain, !domain.isEmpty {
            parts.append(domain)
        } else if let host = store.selectedProfile?.hostDisplay, !host.isEmpty {
            parts.append(host)
        }
        return parts.joined(separator: " · ")
    }

    private var filteredNodes: [HSNode] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matched = store.nodes.filter { node in
            if !q.isEmpty {
                let hay = [
                    node.displayName,
                    node.name,
                    node.ipv4 ?? "",
                    node.ipv6 ?? "",
                    node.userLabel,
                    node.tags.joined(separator: " "),
                    node.enrichment?.osDisplayName ?? ""
                ].joined(separator: " ").lowercased()
                if !hay.contains(q) { return false }
            }
            switch filter {
            case .all: return true
            case .online: return node.status() == .online
            case .offline: return node.status() == .offline
            case .pending: return !node.pendingRoutes.isEmpty
            case .expired: return node.isExpired()
            }
        }

        return matched.sorted { a, b in
            switch sortOrder {
            case .name:
                return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            case .ipv4:
                return (a.ipv4 ?? "").localizedStandardCompare(b.ipv4 ?? "") == .orderedAscending
            case .latency:
                let va = numericLatency(for: a)
                let vb = numericLatency(for: b)
                if va != vb { return va < vb }
                return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            case .lastSeen:
                return (a.lastSeen ?? .distantPast) > (b.lastSeen ?? .distantPast)
            case .status:
                let ao = a.online ? 0 : 1
                let bo = b.online ? 0 : 1
                if ao != bo { return ao < bo }
                return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            }
        }
    }

    var body: some View {
        Group {
            #if os(macOS)
            macOSContent
            #else
            iOSSlackWaterContent
            #endif
        }
        .navigationTitle("nav.tab.nodes")
        #if os(macOS)
        .navigationSubtitle(navigationSubtitleText)
        #endif
        .searchable(text: $searchText, prompt: "nodes.search.prompt")
        .sheet(item: $renamingNode) { node in
            RenameNodeSheet(node: node)
                .environment(store)
        }
        .sheet(item: $routingNode) { node in
            ApproveRoutesSheet(node: node)
                .environment(store)
        }
        .sheet(item: $taggingNode) { node in
            EditTagsSheet(node: node)
                .environment(store)
        }
        .sheet(item: $expiringNode) { node in
            NodeExpirySheet(node: node)
                .environment(store)
        }
        .onChange(of: store.nodes.count) { _, newCount in
            #if DEBUG
            if newCount > 0,
               iconPickingNode == nil,
               ProcessInfo.processInfo.arguments.contains("--open-icon-picker"),
               let first = store.nodes.first {
                iconPickingNode = first
            }
            #endif
        }
        #if DEBUG && os(iOS)
        .navigationDestination(isPresented: $showInspector) {
            if let first = store.nodes.first {
                NodeDetailInspector(
                    node: first,
                    onCustomizeIcon: { iconPickingNode = $0 },
                    onRename: { renamingNode = $0 },
                    onRoutes: { routingNode = $0 },
                    onTags: { taggingNode = $0 },
                    onExpiry: { expiringNode = $0 },
                    onDelete: { deletingNode = $0 }
                )
                .environment(store)
            }
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--open-first-node"),
               !showInspector,
               !store.nodes.isEmpty {
                showInspector = true
            }
        }
        #endif
        .sheet(item: $iconPickingNode) { node in
            NodeIconPickerSheet(node: node)
                .environment(store)
        }
        .confirmationDialog(
            String(localized: "nodes.delete_confirm.title", defaultValue: "Delete node “\(deletingNode?.displayName ?? "")”?"),
            isPresented: Binding(
                get: { deletingNode != nil },
                set: { if !$0 { deletingNode = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("common.confirm_delete", role: .destructive) {
                if let target = deletingNode {
                    Task {
                        await store.deleteNode(target)
                        if selectedNodeID == target.id {
                            selectedNodeID = nil
                            showInspector = false
                        }
                    }
                }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("nodes.delete_confirm.message")
        }
    }

    // MARK: - iOS Slack Water Cover (Now Figure + 4-Part Strip + Edge-to-Edge Wave + Overlapping Sheet)

    #if os(iOS)
    private var iOSSlackWaterContent: some View {
        let isSearching = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return ScrollView {
            VStack(spacing: 0) {
                if !isSearching {
                    iOSCoverHeader
                    iOSFourPartTelemetryStrip
                    if store.isLoading || store.isProbingLatency {
                        InlineActivityBar()
                            .padding(.horizontal, 20)
                            .padding(.top, 8)
                    }
                    MeshTelemetryWaveView(
                        points: telemetryWavePoints,
                        onlineCount: store.onlineNodeCount,
                        totalCount: store.nodes.count,
                        averageLatencyMs: averageLatencyMs,
                        healthy: store.overview?.healthy ?? true,
                        statusCaption: store.lastUpdatedAt.map { TimeDisplay.shortClock($0) }
                            ?? (store.overview?.capabilities.generation.rawValue ?? "Live"),
                        height: 214,
                        axisLabels: telemetryAxisLabels
                    )
                    .padding(.top, 4)
                }

                // Overlapping #FAFAF8 Sheet (26pt Top Corners, Upward Blue-Tinted Shadow)
                VStack(alignment: .leading, spacing: 14) {
                    // Filter Rail
                    SlackFilterRail(spacing: 6) {
                        ForEach(NodeFilter.allCases) { item in
                            let itemCount = count(for: item)
                            if item == .all || item == .online || item == .offline || itemCount > 0 || filter == item {
                                SlackFilterChip(
                                    title: item.shortChipTitle,
                                    count: itemCount,
                                    dotColor: item.dotColor,
                                    isSelected: filter == item
                                ) {
                                    toggleFilter(item)
                                }
                            }
                        }
                    }

                    // Actionable Pending Routes Banner (Slack Water #EAF1F8 Banner Pattern)
                    if store.pendingRouteCount > 0 && filter != .expired && !isSearching {
                        HStack(spacing: 12) {
                            Image(systemName: "point.3.connected.trianglepath.dotted")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(SlackWater.blue)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "menubar.pending_routes_banner", defaultValue: "\(store.pendingRouteCount) pending routes"))
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(SlackWater.ink)
                                Text("nodes.filter.pending")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(SlackWater.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 6)
                            Button("menubar.approve_all") {
                                AppleHaptics.success()
                                Task { await store.approveAllPendingRoutes() }
                            }
                            .buttonStyle(SlackPrimaryButtonStyle(compact: true))
                            .disabled(store.isMutating)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .slackBanner()
                    }

                    // Section Heading Row
                    HStack(alignment: .firstTextBaseline) {
                        Text(String(localized: "common.section_count", defaultValue: "\(filter.title) (\(filteredNodes.count))"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(SlackWater.text)
                        Spacer()
                        if sortOrder != .status {
                            Text(sortOrder.title)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(SlackWater.secondary)
                        }
                    }
                    .padding(.horizontal, 2)

                    // Plain White 18pt Node Table Card
                    if filteredNodes.isEmpty {
                        ContentUnavailableView(
                            store.nodes.isEmpty
                                ? String(localized: "nodes.empty.no_nodes_title", defaultValue: "No Registered Nodes")
                                : String(localized: "nodes.empty.no_match_title", defaultValue: "No Matching Nodes"),
                            systemImage: store.nodes.isEmpty ? "server.rack" : "magnifyingglass",
                            description: Text(
                                store.nodes.isEmpty
                                    ? String(localized: "nodes.empty.no_nodes_ios_desc", defaultValue: "Go to Keys to create a Pre-Auth Key, or tap the top-right button to approve a new device.")
                                    : String(localized: "nodes.empty.no_match_desc", defaultValue: "Try changing your search term or switching filters.")
                            )
                        )
                        .padding(.vertical, 28)
                        .frame(maxWidth: .infinity)
                        .slackCard()
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(filteredNodes.enumerated()), id: \.element.id) { index, node in
                                if index > 0 {
                                    SlackHairline(leadingInset: 62)
                                }
                                NavigationLink(value: node.id) {
                                    iOSSlackNodeRow(node)
                                }
                                .buttonStyle(SlackQuietButtonStyle())
                                .contextMenu {
                                    nodeContextActions(for: node)
                                }
                            }
                        }
                        .slackCard()
                    }
                }
                .padding(.horizontal, SlackSpacing.screenMargin)
                .padding(.top, isSearching ? 12 : 18)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, minHeight: 420, alignment: .top)
                .background(
                    isSearching ? SlackWater.canvas : SlackWater.sheet,
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: isSearching ? 0 : SlackRadius.sheet,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: isSearching ? 0 : SlackRadius.sheet,
                        style: .continuous
                    )
                )
                .shadow(
                    color: isSearching ? .clear : SlackWater.sheetUpwardShadow(for: colorScheme),
                    radius: 14,
                    y: -4
                )
                .padding(.top, isSearching ? 0 : -18)
            }
        }
        .background(SlackWater.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: HSNode.ID.self) { nodeID in
            if let liveNode = store.nodes.first(where: { $0.id == nodeID }) {
                NodeDetailInspector(
                    node: liveNode,
                    onCustomizeIcon: { iconPickingNode = $0 },
                    onRename: { renamingNode = $0 },
                    onRoutes: { routingNode = $0 },
                    onTags: { taggingNode = $0 },
                    onExpiry: { expiringNode = $0 },
                    onDelete: { deletingNode = $0 }
                )
                .environment(store)
            } else {
                ContentUnavailableView(
                    "nodes.empty.no_match_title",
                    systemImage: "server.rack"
                )
            }
        }
        .refreshable {
            await store.refreshAll(silent: true)
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    AppleHaptics.light()
                    store.presentAuthRegistrationSheet = true
                } label: {
                    Label("nodes.toolbar.register_approve", systemImage: "person.badge.key")
                }

                Menu {
                    Picker("nodes.toolbar.sort_order", selection: $sortOrder) {
                        ForEach(NodeSortOrder.allCases) { order in
                            Text(order.title).tag(order)
                        }
                    }
                    Divider()
                    Button {
                        Task { await store.probeLatencies() }
                    } label: {
                        Label("menu.probe_latency", systemImage: "waveform.path.ecg")
                    }
                    .disabled(store.isProbingLatency || store.nodes.isEmpty)

                    Button {
                        Task { await store.refreshAll(silent: false) }
                    } label: {
                        Label("nodes.toolbar.refresh_now", systemImage: "arrow.clockwise")
                    }
                    Divider()
                    Button {
                        store.presentIconPackManagerSheet = true
                    } label: {
                        Label("nodes.toolbar.manage_icon_packs", systemImage: "photo.stack")
                    }
                } label: {
                    Label("common.more_actions", systemImage: "ellipsis.circle")
                }
            }
        }
    }

    private var iOSCoverHeader: some View {
        let healthy = store.overview?.healthy ?? true
        let eyebrow = [
            store.effectiveMagicDNSDomain ?? store.selectedProfile?.hostDisplay,
            store.lastUpdatedAt.map { TimeDisplay.shortClock($0) }
        ]
        .compactMap { $0 }
        .filter { !$0.isEmpty }
        .joined(separator: " · ")

        return VStack(spacing: 12) {
            // Centered Eyebrow Pill (Matches Slack Water "Today · Dec 2")
            if !eyebrow.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "network")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(SlackWater.secondary)
                    Text(eyebrow)
                        .font(.system(size: 14, weight: .regular).monospacedDigit())
                        .foregroundStyle(SlackWater.text)
                        .lineLimit(1)
                }
                .padding(.top, 4)
            }

            // Giant Neutral Figure + 42pt Blue-Tint Circle + Two-Line Live State
            HStack(alignment: .center, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(store.onlineNodeCount)")
                        .font(SlackType.figure)
                        .tracking(-1.5)
                        .foregroundStyle(SlackWater.ink)
                        .contentTransition(.numericText())
                    Text("/\(store.nodes.count)")
                        .font(.system(size: 22, weight: .regular).monospacedDigit())
                        .foregroundStyle(SlackWater.secondary)
                        .contentTransition(.numericText())
                }

                Button {
                    AppleHaptics.light()
                    Task { await store.probeLatencies() }
                } label: {
                    SlackStatusCircle(
                        systemImage: store.isProbingLatency
                            ? "waveform.path.ecg"
                            : (healthy ? "arrow.up" : "exclamationmark"),
                        iconColor: healthy ? SlackWater.blue : SlackWater.nowRed,
                        fillColor: healthy ? SlackWater.blueTint : SlackWater.lowRed.opacity(0.15),
                        size: 42
                    )
                    .symbolEffect(.variableColor.iterative, isActive: store.isProbingLatency)
                }
                .buttonStyle(SlackQuietButtonStyle())
                .disabled(store.isProbingLatency || store.nodes.isEmpty)
                .accessibilityLabel("menu.probe_latency")

                VStack(alignment: .leading, spacing: 3) {
                    Text(
                        store.isProbingLatency
                            ? String(localized: "nodes.status.probing_latencies", defaultValue: "Probing latencies…")
                            : (healthy
                                ? String(localized: "nodes.status.control_plane_healthy", defaultValue: "Control plane healthy")
                                : String(localized: "nodes.status.control_plane_unhealthy", defaultValue: "Connection issue"))
                    )
                    .font(.system(size: 17.5, weight: .semibold))
                    .foregroundStyle(SlackWater.ink)
                    .lineLimit(1)

                    Text(
                        [
                            store.overview?.capabilities.generation.rawValue,
                            store.overview?.version?.displayVersion
                        ]
                        .compactMap { $0 }
                        .filter { !$0.isEmpty }
                        .joined(separator: " · ")
                    )
                    .font(SlackType.meta.monospacedDigit())
                    .foregroundStyle(SlackWater.secondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)

            SlackHairline()
                .padding(.horizontal, 26)
        }
        .padding(.top, 6)
    }

    private var iOSFourPartTelemetryStrip: some View {
        HStack(spacing: 0) {
            // 1. Online Ratio
            stripCell(
                icon: "checkmark.circle",
                iconColor: SlackWater.healthyGreen,
                value: onlinePercentText
            )

            SlackVerticalRule()

            // 2. Average Latency (Tap to Probe)
            Button {
                AppleHaptics.light()
                Task { await store.probeLatencies() }
            } label: {
                stripCell(
                    icon: "waveform.path.ecg",
                    iconColor: SlackWater.windViolet,
                    value: averageLatencyShortText
                )
            }
            .buttonStyle(SlackQuietButtonStyle())
            .disabled(store.isProbingLatency || store.nodes.isEmpty)

            SlackVerticalRule()

            // 3. Exit Nodes
            stripCell(
                icon: "globe",
                iconColor: SlackWater.ink,
                value: "\(store.exitNodeCount)"
            )

            SlackVerticalRule()

            // 4. Pending Routes (Tap to Filter Pending)
            Button {
                if store.pendingRouteCount > 0 {
                    AppleHaptics.selection()
                    toggleFilter(.pending)
                }
            } label: {
                stripCell(
                    icon: "point.3.connected.trianglepath.dotted",
                    iconColor: store.pendingRouteCount > 0 ? SlackWater.nowRed : SlackWater.secondary,
                    value: "\(store.pendingRouteCount)"
                )
            }
            .buttonStyle(SlackQuietButtonStyle())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private func stripCell(icon: String, iconColor: Color, value: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(iconColor)
            Text(value)
                .font(.system(size: 15, weight: .medium).monospacedDigit())
                .foregroundStyle(SlackWater.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, minHeight: 30)
    }

    private func iOSSlackNodeRow(_ node: HSNode) -> some View {
        let isOffline = !node.online && !node.isExpired()

        return HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                NodeIconAvatar(
                    node: node,
                    assignment: store.nodeIconAssignment(for: node),
                    size: 36
                )
                .opacity(isOffline ? 0.52 : 1.0)

                NodeStatusDot(
                    status: node.status(),
                    size: 9,
                    ringColor: SlackWater.surface
                )
                .offset(x: 2, y: 2)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(node.displayName)
                        .font(.system(size: 15.5, weight: isOffline ? .regular : .semibold))
                        .foregroundStyle(isOffline ? SlackWater.secondary : SlackWater.ink)
                        .lineLimit(1)
                        .layoutPriority(1)

                    if !node.pendingRoutes.isEmpty {
                        BadgePill(
                            text: String(localized: "nodes.badge.pending_count", defaultValue: "\(node.pendingRoutes.count) pending"),
                            tone: .warning
                        )
                        .fixedSize()
                    } else if node.isExitNode {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                            .fixedSize()
                    }
                }

                Text(iOSSubtitle(for: node))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(isOffline ? SlackWater.tertiary : SlackWater.secondary)
                    .lineLimit(1)
            }
            .layoutPriority(1)

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 3) {
                if let ip = node.ipv4 {
                    Text(ip)
                        .font(.system(size: 13.5, weight: isOffline ? .regular : .medium, design: .monospaced).monospacedDigit())
                        .foregroundStyle(isOffline ? SlackWater.tertiary : SlackWater.ink)
                        .lineLimit(1)
                        .fixedSize()
                }
                iOSStatusCaption(for: node)
                    .fixedSize()
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(SlackWater.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func iOSStatusCaption(for node: HSNode) -> some View {
        if node.isExpired() {
            HStack(spacing: 4) {
                SlackTriangleMarker(direction: .down, color: SlackWater.nowRed, size: 7.5)
                Text("common.expired")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SlackWater.nowRed)
            }
        } else if node.online {
            if let ip = node.ipv4, case .measured(let ms) = store.latencies[ip] {
                let formatted = ms < 10 ? String(format: "%.1f ms", ms) : String(format: "%.0f ms", ms)
                let markerColor: Color = ms < 45 ? SlackWater.healthyGreen : (ms < 120 ? SlackWater.highBlue : SlackWater.lowRed)
                HStack(spacing: 4) {
                    SlackTriangleMarker(direction: ms < 120 ? .up : .down, color: markerColor, size: 7)
                    Text(formatted)
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(SlackWater.text)
                }
            } else {
                HStack(spacing: 4) {
                    SlackTriangleMarker(direction: .up, color: SlackWater.highBlue, size: 7)
                    Text("common.online")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(SlackWater.secondary)
                }
            }
        } else {
            Text(TimeDisplay.relative(node.lastSeen))
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(SlackWater.tertiary)
        }
    }

    private func iOSSubtitle(for node: HSNode) -> String {
        var parts: [String] = []
        if let os = node.enrichment?.osDisplayName, !os.isEmpty {
            parts.append(os)
        }
        parts.append(node.userLabel)
        parts.append("#\(node.id)")
        return parts.joined(separator: " · ")
    }
    #endif

    // MARK: - macOS Slack Water Instrument Workspace

    #if os(macOS)
    private var macOSContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    // Compact Live Figure + Direction Circle
                    HStack(spacing: 9) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text("\(store.onlineNodeCount)")
                                .font(.system(size: 26, weight: .medium).monospacedDigit())
                                .foregroundStyle(SlackWater.ink)
                                .contentTransition(.numericText())
                            Text("/\(store.nodes.count)")
                                .font(.system(size: 14, weight: .regular).monospacedDigit())
                                .foregroundStyle(SlackWater.secondary)
                        }

                        SlackVerticalRule(height: 18)

                        SlackFilterRail(spacing: 6) {
                            ForEach(NodeFilter.allCases) { item in
                                let itemCount = count(for: item)
                                if item == .all || item == .online || item == .offline || itemCount > 0 || filter == item {
                                    SlackFilterChip(
                                        title: item.shortChipTitle,
                                        count: itemCount,
                                        dotColor: item.dotColor,
                                        isSelected: filter == item
                                    ) {
                                        toggleFilter(item)
                                    }
                                }
                            }
                        }
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 10) {
                        if let avg = averageLatencyMs {
                            let formatted = avg < 10 ? String(format: "%.1f ms", avg) : String(format: "%.0f ms", avg)
                            BadgePill(
                                text: formatted,
                                tone: avg < 45 ? .success : (avg < 120 ? .accent : .danger),
                                icon: "waveform.path.ecg",
                                monospaced: true
                            )
                        }

                        if store.exitNodeCount > 0 {
                            BadgePill(
                                text: String(localized: "nodes.kpi.exit_count", defaultValue: "\(store.exitNodeCount) exit nodes"),
                                tone: .accent,
                                icon: "globe"
                            )
                        }

                        MeshAvailabilityBar(
                            online: store.onlineNodeCount,
                            total: store.nodes.count,
                            healthy: store.overview?.healthy ?? true,
                            height: 4.5
                        )
                        .frame(width: 52)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(SlackWater.canvas)

                if store.isLoading || store.isProbingLatency {
                    InlineActivityBar()
                        .padding(.horizontal, 16)
                        .padding(.bottom, 6)
                }
            }

            SlackHairline()

            if filteredNodes.isEmpty {
                ContentUnavailableView(
                    store.nodes.isEmpty
                        ? String(localized: "nodes.empty.no_nodes_title", defaultValue: "No Registered Nodes")
                        : String(localized: "nodes.empty.no_match_title", defaultValue: "No Matching Nodes"),
                    systemImage: store.nodes.isEmpty ? "server.rack" : "magnifyingglass",
                    description: Text(
                        store.nodes.isEmpty
                            ? String(localized: "nodes.empty.no_nodes_mac_desc", defaultValue: "Generate a Pre-Auth Key in Keys & Credentials to connect a device.")
                            : String(localized: "nodes.empty.no_match_desc", defaultValue: "Try changing your search term or switching filters.")
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SlackWater.canvas)
            } else {
                Table(filteredNodes, selection: $selectedNodeID) {
                    TableColumn("nodes.col.node") { node in
                        let isOffline = !node.online && !node.isExpired()
                        HStack(spacing: 11) {
                            ZStack(alignment: .bottomTrailing) {
                                NodeIconAvatar(
                                    node: node,
                                    assignment: store.nodeIconAssignment(for: node),
                                    size: 32
                                )
                                .opacity(isOffline ? 0.55 : 1.0)
                                NodeStatusDot(
                                    status: node.status(),
                                    size: 8.5,
                                    ringColor: SlackWater.surface
                                )
                                .offset(x: 2, y: 2)
                            }

                            VStack(alignment: .leading, spacing: 2.5) {
                                HStack(spacing: 6) {
                                    Text(node.displayName)
                                        .font(.system(size: 14.5, weight: isOffline ? .regular : .semibold))
                                        .foregroundStyle(isOffline ? SlackWater.secondary : SlackWater.ink)
                                        .lineLimit(1)
                                    if node.isExitNode {
                                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent, icon: "globe")
                                    } else if node.hasPendingExitNode {
                                        BadgePill(text: String(localized: "nodes.badge.pending_exit", defaultValue: "Pending Exit"), tone: .warning)
                                    }
                                    if node.enrichment?.updateAvailable == true {
                                        BadgePill(text: String(localized: "nodes.badge.update_available", defaultValue: "Update"), tone: .accent, icon: "arrow.down.circle.fill")
                                    }
                                }
                                HStack(spacing: 5) {
                                    Text("#\(node.id)")
                                    if let os = node.enrichment?.osDisplayName, !os.isEmpty {
                                        Text("· \(os)")
                                    }
                                    if let ver = node.enrichment?.shortClientVersion {
                                        Text("· v\(ver)")
                                    }
                                }
                                .font(SlackType.monoMicro)
                                .foregroundStyle(SlackWater.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .width(min: 225, ideal: 295)

                    TableColumn("IPv4") { node in
                        if let ip = node.ipv4 {
                            CopyableIPButton(text: ip) {
                                store.copyToClipboard(ip, label: ip)
                            }
                        } else {
                            Text("—").foregroundStyle(SlackWater.tertiary)
                        }
                    }
                    .width(min: 124, ideal: 142)

                    TableColumn("nodes.col.latency") { node in
                        LatencyBadge(
                            online: node.online,
                            result: node.ipv4.flatMap { store.latencies[$0] },
                            isProbing: store.isProbingLatency,
                            compactPlain: true
                        )
                    }
                    .width(min: 78, ideal: 92)

                    TableColumn("nodes.col.user") { node in
                        Text(node.userLabel)
                            .font(.callout)
                            .foregroundStyle(SlackWater.secondary)
                            .lineLimit(1)
                    }
                    .width(min: 70, ideal: 95)

                    TableColumn("nodes.col.routes") { node in
                        routeSummaryCell(for: node)
                    }
                    .width(min: 130, ideal: 185)

                    TableColumn("nodes.col.status") { node in
                        HStack(spacing: 4) {
                            if node.online {
                                SlackTriangleMarker(direction: .up, color: SlackWater.highBlue, size: 7)
                            }
                            Text(node.online ? String(localized: "common.online", defaultValue: "Online") : TimeDisplay.relative(node.lastSeen))
                                .font(.caption.weight(node.online ? .medium : .regular))
                                .foregroundStyle(node.online ? SlackWater.ink : SlackWater.tertiary)
                        }
                    }
                    .width(min: 76, ideal: 96)

                    TableColumn("nodes.col.actions") { node in
                        HStack(spacing: 6) {
                            Button("nav.tab.routes") { routingNode = node }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(node.pendingRoutes.isEmpty ? SlackWater.blue : SlackWater.sunAmber)
                                .disabled(!node.hasAnyRoutes)

                            Menu {
                                nodeContextActions(for: node)
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                            .menuStyle(.borderlessButton)
                            .frame(width: 24)
                        }
                    }
                    .width(min: 86, ideal: 96)
                }
                .contextMenu(forSelectionType: HSNode.ID.self) { ids in
                    if let id = ids.first, let node = store.nodes.first(where: { $0.id == id }) {
                        nodeContextActions(for: node)
                    }
                } primaryAction: { ids in
                    if let id = ids.first {
                        selectedNodeID = id
                        showInspector = true
                    }
                }
                .onChange(of: selectedNodeID) { _, newValue in
                    if newValue != nil {
                        showInspector = true
                    }
                }
            }

            SlackHairline()

            HStack {
                Text(
                    filteredNodes.count != store.nodes.count
                        ? String(localized: "nodes.footer.showing_of_total", defaultValue: "Showing \(filteredNodes.count) of \(store.nodes.count) nodes")
                        : String(localized: "nodes.footer.showing", defaultValue: "Showing \(filteredNodes.count) nodes")
                )
                Spacer()
                if let updated = store.lastUpdatedAt {
                    Text(
                        String(
                            localized: "nodes.footer.auto_refresh",
                            defaultValue: "Updated \(updated.formatted(date: .omitted, time: .standard)) · Auto-refresh every 30s"
                        )
                    )
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(SlackWater.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(SlackWater.tabBar)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Menu {
                    Picker("nodes.toolbar.sort_order", selection: $sortOrder) {
                        ForEach(NodeSortOrder.allCases) { order in
                            Text(order.title).tag(order)
                        }
                    }
                } label: {
                    Label("common.sort", systemImage: "arrow.up.arrow.down")
                }

                Button {
                    Task { await store.probeLatencies() }
                } label: {
                    Label("menubar.probe_latency", systemImage: "waveform.path.ecg")
                }
                .disabled(store.isProbingLatency || store.nodes.isEmpty)

                Button {
                    Task { await store.refreshAll(silent: false) }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, value: store.isLoading)
                }
                .disabled(store.isLoading)
            }

            ToolbarSpacer(.fixed, placement: .primaryAction)

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    store.presentAuthRegistrationSheet = true
                } label: {
                    Label("nodes.toolbar.register_approve", systemImage: "person.badge.key")
                }

                Button {
                    store.presentIconPackManagerSheet = true
                } label: {
                    Label("nodes.toolbar.icon_packs", systemImage: "photo.stack")
                }

                AssistantToolbarButton(assistant: assistantController.manager) {
                    store.activeSection = .assistant
                }
            }

            ToolbarSpacer(.fixed, placement: .primaryAction)

            ToolbarItem(placement: .primaryAction) {
                Button {
                    showInspector.toggle()
                } label: {
                    Label("nodes.toolbar.inspector", systemImage: "sidebar.right")
                }
                .disabled(selectedNode == nil)
            }
        }
        .inspector(isPresented: $showInspector) {
            if let node = selectedNode {
                NodeDetailInspector(
                    node: node,
                    onCustomizeIcon: { iconPickingNode = $0 },
                    onRename: { renamingNode = $0 },
                    onRoutes: { routingNode = $0 },
                    onTags: { taggingNode = $0 },
                    onExpiry: { expiringNode = $0 },
                    onDelete: { deletingNode = $0 }
                )
                .environment(store)
                .inspectorColumnWidth(min: 320, ideal: 360, max: 430)
            } else {
                ContentUnavailableView("nodes.inspector.empty_title", systemImage: "sidebar.right", description: Text("nodes.inspector.empty_desc"))
            }
        }
    }
    #endif

    // MARK: - Shared Helpers

    @ViewBuilder
    private func routeSummaryCell(for node: HSNode) -> some View {
        if !node.hasAnyRoutes {
            Text("common.none")
                .font(.caption)
                .foregroundStyle(SlackWater.tertiary)
        } else {
            HStack(spacing: 4) {
                ForEach(node.approvedRoutes.prefix(2), id: \.self) { route in
                    BadgePill(text: route, tone: .success, monospaced: true)
                }
                if node.approvedRoutes.count > 2 {
                    BadgePill(text: "+\(node.approvedRoutes.count - 2)", tone: .neutral)
                }
                if !node.pendingRoutes.isEmpty {
                    BadgePill(text: String(localized: "nodes.badge.pending_count", defaultValue: "\(node.pendingRoutes.count) pending"), tone: .warning)
                }
            }
        }
    }

    @ViewBuilder
    private func nodeContextActions(for node: HSNode) -> some View {
        if let ip = node.ipv4 {
            Button {
                store.copyToClipboard(ip, label: ip)
            } label: {
                Label(String(localized: "nodes.context.copy_ipv4", defaultValue: "Copy IPv4 (\(ip))"), systemImage: "doc.on.doc")
            }
        }
        if let fqdn = node.magicDNSName(baseDomain: store.effectiveMagicDNSDomain) {
            Button {
                store.copyToClipboard(fqdn, label: fqdn)
            } label: {
                Label("nodes.context.copy_magicdns", systemImage: "globe")
            }
        }
        Divider()
        Button {
            iconPickingNode = node
        } label: {
            Label("nodes.context.custom_icon", systemImage: "sparkles.rectangle.stack")
        }
        Button {
            renamingNode = node
        } label: {
            Label("nodes.context.rename", systemImage: "pencil")
        }
        Button {
            routingNode = node
        } label: {
            Label("nodes.context.routes", systemImage: "point.3.connected.trianglepath.dotted")
        }
        .disabled(!node.hasAnyRoutes)
        Button {
            taggingNode = node
        } label: {
            Label("nodes.context.tags", systemImage: "tag")
        }
        Button {
            expiringNode = node
        } label: {
            Label("nodes.context.expiry", systemImage: "clock")
        }
        if store.capabilities.supportsRemoteClientUpdate && node.online {
            Divider()
            Button {
                Task { await store.triggerClientUpdate(for: node) }
            } label: {
                Label("nodes.action.remote_update_client", systemImage: "arrow.down.circle")
            }
        }
        Divider()
        Button(role: .destructive) {
            deletingNode = node
        } label: {
            Label("nodes.context.delete", systemImage: "trash")
        }
    }

    private func toggleFilter(_ target: NodeFilter) {
        if target == .all {
            filter = .all
        } else {
            filter = (filter == target) ? .all : target
        }
    }

    private func count(for filter: NodeFilter) -> Int {
        switch filter {
        case .all: return store.nodes.count
        case .online: return store.onlineNodeCount
        case .offline: return store.offlineNodeCount
        case .pending: return store.nodesWithPendingRoutesCount
        case .expired: return store.expiredNodeCount
        }
    }

    private func numericLatency(for node: HSNode) -> Double {
        guard node.online, let ip = node.ipv4, case .measured(let ms) = store.latencies[ip] else {
            return 999_999
        }
        return ms
    }
}
