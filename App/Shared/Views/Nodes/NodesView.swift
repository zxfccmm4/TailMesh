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

    // MARK: - iOS 26 Content-First Native List (Zero Per-Row Animations, 120Hz Smooth)

    #if os(iOS)
    private var iOSAppleNativeContent: some View {
        List {
            // 1. Compact Control-Plane Health Strip (Single GPU Breathe Dot)
            if let ov = store.overview {
                Section {
                    VStack(spacing: 8) {
                        HStack(spacing: 11) {
                            ControlPlaneLiveDot(
                                color: store.isLoading || store.isProbingLatency ? .blue : (ov.healthy ? .green : .red),
                                isActive: ov.healthy || store.isLoading || store.isProbingLatency,
                                size: 9
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(
                                    store.isProbingLatency
                                        ? String(localized: "nodes.status.probing_latencies", defaultValue: "Probing node latencies…")
                                        : (ov.healthy
                                            ? String(localized: "nodes.status.control_plane_healthy", defaultValue: "Control plane running normally")
                                            : String(localized: "nodes.status.control_plane_unhealthy", defaultValue: "Control plane connection issue"))
                                )
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)

                                Text(healthStripSubtitle)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 6)

                            Button {
                                AppleHaptics.light()
                                Task { await store.probeLatencies() }
                            } label: {
                                Image(systemName: "waveform.path.ecg")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                                    .symbolEffect(.variableColor.iterative, isActive: store.isProbingLatency)
                                    .frame(width: 32, height: 32)
                                    .background(Color.accentColor.opacity(0.11), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(store.isProbingLatency || store.nodes.isEmpty)
                            .accessibilityLabel("menu.probe_latency")
                        }

                        if store.isProbingLatency || store.isLoading {
                            InlineActivityBar()
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            // 2. Single Horizontal Filter Chip Rail (Apple Home / Mail iOS 26 Style)
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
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
                    .padding(.horizontal, 1)
                }
                .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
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
                            .font(.caption2)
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

    private var healthStripSubtitle: String {
        var parts = [
            String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online")
        ]
        if let domain = store.effectiveMagicDNSDomain, !domain.isEmpty {
            parts.append(domain)
        } else if let ver = store.overview?.version?.displayVersion {
            parts.append(ver)
        }
        return parts.joined(separator: " · ")
    }

    private func iOSNativeNodeRow(_ node: HSNode) -> some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                NodeIconAvatar(
                    node: node,
                    assignment: store.nodeIconAssignment(for: node),
                    size: 36
                )
                NodeStatusDot(
                    status: node.status(),
                    size: 9,
                    ringColor: AppleSurface.cardBackground
                )
                .offset(x: 2, y: 2)
            }

            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 6) {
                    Text(node.displayName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if !node.pendingRoutes.isEmpty {
                        BadgePill(
                            text: String(localized: "nodes.badge.pending_count", defaultValue: "\(node.pendingRoutes.count) pending"),
                            tone: .warning
                        )
                    } else if node.isExitNode {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                    }
                }

                Text(iOSSubtitle(for: node))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 2.5) {
                if let ip = node.ipv4 {
                    Text(ip)
                        .font(.subheadline.monospaced().monospacedDigit())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                iOSStatusCaption(for: node)
            }
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private func iOSStatusCaption(for node: HSNode) -> some View {
        if node.isExpired() {
            Text("common.expired")
                .font(.caption.weight(.medium))
                .foregroundStyle(.red)
        } else if node.online {
            if let ip = node.ipv4, case .measured(let ms) = store.latencies[ip] {
                let formatted = ms < 10 ? String(format: "%.1f ms", ms) : String(format: "%.0f ms", ms)
                Text(formatted)
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(ms < 45 ? .green : (ms < 120 ? Color.accentColor : .orange))
            } else {
                Text("common.online")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        } else {
            Text(TimeDisplay.relative(node.lastSeen))
                .font(.caption)
                .foregroundStyle(.secondary)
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

    // MARK: - macOS 26 Tahoe Native Workspace (Compact Filter Strip + Full-Bleed Table + Inspector)

    #if os(macOS)
    private var macOSContent: some View {
        VStack(spacing: 0) {
            // Compact single-row filter & live summary bar (frees +130pt vs legacy 4-KPI-card grid)
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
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
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 10) {
                        if store.exitNodeCount > 0 {
                            Label(
                                String(localized: "nodes.kpi.exit_count", defaultValue: "\(store.exitNodeCount) exit nodes"),
                                systemImage: "globe"
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }

                        Text(String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online"))
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if store.isLoading || store.isProbingLatency {
                    InlineActivityBar()
                        .padding(.horizontal, 16)
                        .padding(.bottom, 6)
                }
            }
            .background(.bar)

            Divider()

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
                        HStack(spacing: 10) {
                            ZStack(alignment: .bottomTrailing) {
                                NodeIconAvatar(
                                    node: node,
                                    assignment: store.nodeIconAssignment(for: node),
                                    size: 30
                                )
                                NodeStatusDot(
                                    status: node.status(),
                                    size: 8,
                                    ringColor: AppleSurface.cardBackground
                                )
                                .offset(x: 2, y: 2)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(node.displayName)
                                        .font(.body.weight(.semibold))
                                        .lineLimit(1)
                                    if node.isExitNode {
                                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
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
                        .padding(.vertical, 3)
                    }
                    .width(min: 220, ideal: 290)

                    TableColumn("IPv4") { node in
                        if let ip = node.ipv4 {
                            CopyableIPButton(text: ip) {
                                store.copyToClipboard(ip, label: ip)
                            }
                        } else {
                            Text("—").foregroundStyle(.tertiary)
                        }
                    }
                    .width(min: 118, ideal: 138)

                    TableColumn("nodes.col.latency") { node in
                        LatencyBadge(
                            online: node.online,
                            result: node.ipv4.flatMap { store.latencies[$0] },
                            isProbing: store.isProbingLatency,
                            compactPlain: true
                        )
                    }
                    .width(min: 72, ideal: 84)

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
                            .font(.caption)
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
            .background(.bar)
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
                .inspectorColumnWidth(min: 310, ideal: 348, max: 420)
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
