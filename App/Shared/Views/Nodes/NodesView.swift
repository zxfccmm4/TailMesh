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
        case .online: return .green
        case .offline: return .secondary
        case .pending: return .orange
        case .expired: return .red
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
            iOSAppleNativeContent
            #endif
        }
        .navigationTitle("nav.tab.nodes")
        .navigationSubtitle(navigationSubtitleText)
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

    // MARK: - iOS 26 Sculpted Mesh Dashboard + Liquid Glass Filter Rail + 120Hz List

    #if os(iOS)
    private var iOSAppleNativeContent: some View {
        List {
            // 1. Sculpted Mesh Health & Telemetry Hero Card
            if let ov = store.overview {
                Section {
                    iOSMeshHeroCard(overview: ov)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                }
            }

            // 2. Liquid Glass Horizontal Filter Rail
            Section {
                GlassFilterRail {
                    ForEach(NodeFilter.allCases) { item in
                        let itemCount = count(for: item)
                        if item == .all || item == .online || item == .offline || itemCount > 0 || filter == item {
                            AppleFilterChip(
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
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                .listRowBackground(Color.clear)
            }

            // 3. Crisp Node List (Static Status Dots, Native Push Navigation)
            Section {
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
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(filteredNodes) { node in
                        NavigationLink(value: node.id) {
                            iOSNativeNodeRow(node)
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            if let ip = node.ipv4 {
                                Button {
                                    store.copyToClipboard(ip, label: ip)
                                } label: {
                                    Label("common.copy_ip", systemImage: "doc.on.doc")
                                }
                                .tint(.blue)
                            }
                            if node.hasAnyRoutes {
                                Button {
                                    routingNode = node
                                } label: {
                                    Label("nav.tab.routes", systemImage: "point.3.connected.trianglepath.dotted")
                                }
                                .tint(.orange)
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                deletingNode = node
                            } label: {
                                Label("common.delete", systemImage: "trash")
                            }
                            Button {
                                expiringNode = node
                            } label: {
                                Label("nodes.field.expiry", systemImage: "clock")
                            }
                            .tint(.orange)
                        }
                        .contextMenu {
                            nodeContextActions(for: node)
                        }
                    }
                }
            } header: {
                HStack {
                    Text(String(localized: "common.section_count", defaultValue: "\(filter.title) (\(filteredNodes.count))"))
                    Spacer()
                    if sortOrder != .status {
                        Text(sortOrder.title)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.tertiary)
                            .textCase(nil)
                    }
                }
            } footer: {
                if let updated = store.lastUpdatedAt {
                    Text(
                        String(
                            localized: "nodes.ios_footer",
                            defaultValue: "Updated \(updated.formatted(date: .omitted, time: .shortened)) · Swipe right to copy IP, left to manage expiry or delete"
                        )
                    )
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .navigationBarTitleDisplayMode(.large)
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

                AssistantToolbarButton(assistant: assistantController.manager) {
                    store.presentAssistantSheet = true
                }
            }

            ToolbarSpacer(.fixed, placement: .topBarTrailing)

            ToolbarItem(placement: .topBarTrailing) {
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

    private func iOSMeshHeroCard(overview ov: HSServerOverview) -> some View {
        let heroTint: Color = store.isProbingLatency ? .blue : (ov.healthy ? .green : .red)
        let hasTelemetryPills = averageLatencyMs != nil || store.exitNodeCount > 0 || store.pendingRouteCount > 0 || ov.version?.displayVersion != nil

        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 13) {
                MeshAvailabilityRing(
                    online: store.onlineNodeCount,
                    total: store.nodes.count,
                    healthy: ov.healthy,
                    size: 48,
                    lineWidth: 5
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        ControlPlaneLiveDot(
                            color: heroTint,
                            isActive: ov.healthy || store.isLoading || store.isProbingLatency,
                            size: 7.5
                        )
                        Text(
                            store.isProbingLatency
                                ? String(localized: "nodes.status.probing_latencies", defaultValue: "Probing node latencies…")
                                : (ov.healthy
                                    ? String(localized: "nodes.status.control_plane_healthy", defaultValue: "Control plane running normally")
                                    : String(localized: "nodes.status.control_plane_unhealthy", defaultValue: "Control plane connection issue"))
                        )
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    }

                    Text(
                        [
                            ov.capabilities.generation.rawValue,
                            ov.version?.displayVersion,
                            store.effectiveMagicDNSDomain
                        ]
                        .compactMap { $0 }
                        .filter { !$0.isEmpty }
                        .joined(separator: " · ")
                    )
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    AppleHaptics.light()
                    Task { await store.probeLatencies() }
                } label: {
                    Image(systemName: "waveform.path.ecg")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .symbolEffect(.variableColor.iterative, isActive: store.isProbingLatency)
                        .frame(width: 36, height: 36)
                        .glassEffect(.regular.tint(.accentColor.opacity(0.14)).interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .disabled(store.isProbingLatency || store.nodes.isEmpty)
                .accessibilityLabel("menu.probe_latency")
            }

            if hasTelemetryPills {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        if let avg = averageLatencyMs {
                            let formatted = avg < 10 ? String(format: "%.1f ms", avg) : String(format: "%.0f ms", avg)
                            BadgePill(
                                text: formatted,
                                tone: avg < 45 ? .success : (avg < 120 ? .accent : .warning),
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

                        if store.pendingRouteCount > 0 {
                            Button {
                                AppleHaptics.selection()
                                toggleFilter(.pending)
                            } label: {
                                BadgePill(
                                    text: String(localized: "nodes.badge.pending_count", defaultValue: "\(store.pendingRouteCount) pending"),
                                    tone: .warning,
                                    icon: "exclamationmark.circle.fill"
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if store.isProbingLatency || store.isLoading {
                InlineActivityBar()
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .tailMeshCard(cornerRadius: AppleRadius.hero, tint: ov.healthy ? nil : .red)
    }

    private func iOSNativeNodeRow(_ node: HSNode) -> some View {
        let isOffline = !node.online && !node.isExpired()

        return HStack(spacing: 11) {
            ZStack(alignment: .bottomTrailing) {
                NodeIconAvatar(
                    node: node,
                    assignment: store.nodeIconAssignment(for: node),
                    size: 38
                )
                .opacity(isOffline ? 0.68 : 1.0)

                NodeStatusDot(
                    status: node.status(),
                    size: 9.5,
                    ringColor: AppleSurface.cardBackground
                )
                .offset(x: 2, y: 2)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(node.displayName)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(isOffline ? .secondary : .primary)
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
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .layoutPriority(1)

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 3) {
                if let ip = node.ipv4 {
                    Text(ip)
                        .font(.footnote.monospaced().monospacedDigit())
                        .foregroundStyle(isOffline ? .secondary : .primary)
                        .lineLimit(1)
                        .fixedSize()
                }
                iOSStatusCaption(for: node)
                    .fixedSize()
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func iOSStatusCaption(for node: HSNode) -> some View {
        if node.isExpired() {
            Text("common.expired")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.red)
        } else if node.online {
            if let ip = node.ipv4, case .measured(let ms) = store.latencies[ip] {
                let formatted = ms < 10 ? String(format: "%.1f ms", ms) : String(format: "%.0f ms", ms)
                let color: Color = ms < 45 ? .green : (ms < 120 ? Color.accentColor : .orange)
                HStack(spacing: 4) {
                    Circle()
                        .fill(color)
                        .frame(width: 5.5, height: 5.5)
                    Text(formatted)
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(color)
                }
            } else {
                Text("common.online")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.green)
            }
        } else {
            Text(TimeDisplay.relative(node.lastSeen))
                .font(.caption)
                .foregroundStyle(.tertiary)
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

    // MARK: - macOS 26 Tahoe Native Workspace (Airy Glass Filter Strip + Full-Bleed Table + Inspector)

    #if os(macOS)
    private var macOSContent: some View {
        VStack(spacing: 0) {
            // Airy macOS 26 Tahoe Liquid Glass filter & live telemetry strip
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    GlassFilterRail(spacing: 7) {
                        ForEach(NodeFilter.allCases) { item in
                            let itemCount = count(for: item)
                            if item == .all || item == .online || item == .offline || itemCount > 0 || filter == item {
                                AppleFilterChip(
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

                    Spacer(minLength: 8)

                    HStack(spacing: 10) {
                        if let avg = averageLatencyMs {
                            let formatted = avg < 10 ? String(format: "%.1f ms", avg) : String(format: "%.0f ms", avg)
                            BadgePill(
                                text: formatted,
                                tone: avg < 45 ? .success : (avg < 120 ? .accent : .warning),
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

                        HStack(spacing: 7) {
                            MeshAvailabilityBar(
                                online: store.onlineNodeCount,
                                total: store.nodes.count,
                                healthy: store.overview?.healthy ?? true,
                                height: 5
                            )
                            .frame(width: 44)

                            Text(String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online"))
                                .font(.caption.monospacedDigit().weight(.medium))
                                .foregroundStyle(.secondary)
                                .contentTransition(.numericText())
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)

                if store.isLoading || store.isProbingLatency {
                    InlineActivityBar()
                        .padding(.horizontal, 16)
                        .padding(.bottom, 6)
                }
            }

            Divider()
                .opacity(0.6)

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
                                .opacity(isOffline ? 0.68 : 1.0)
                                NodeStatusDot(
                                    status: node.status(),
                                    size: 8.5,
                                    ringColor: AppleSurface.cardBackground
                                )
                                .offset(x: 2, y: 2)
                            }

                            VStack(alignment: .leading, spacing: 2.5) {
                                HStack(spacing: 6) {
                                    Text(node.displayName)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(isOffline ? .secondary : .primary)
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
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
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
                            Text("—").foregroundStyle(.tertiary)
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
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .width(min: 70, ideal: 95)

                    TableColumn("nodes.col.routes") { node in
                        routeSummaryCell(for: node)
                    }
                    .width(min: 130, ideal: 185)

                    TableColumn("nodes.col.status") { node in
                        Text(node.online ? String(localized: "common.online", defaultValue: "Online") : TimeDisplay.relative(node.lastSeen))
                            .font(.caption.weight(node.online ? .medium : .regular))
                            .foregroundStyle(node.online ? .green : .secondary)
                    }
                    .width(min: 76, ideal: 96)

                    TableColumn("nodes.col.actions") { node in
                        HStack(spacing: 6) {
                            Button("nav.tab.routes") { routingNode = node }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(node.pendingRoutes.isEmpty ? nil : .orange)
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

            Divider()
                .opacity(0.5)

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
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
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
                .foregroundStyle(.tertiary)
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
