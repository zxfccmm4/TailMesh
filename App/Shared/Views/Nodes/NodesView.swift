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
    @Namespace private var zoomNamespace

    @State private var searchText = ""
    @State private var filter: NodeFilter = .all
    @State private var sortOrder: NodeSortOrder = .status
    @State private var selectedNodeID: HSNode.ID?
    @State private var showInspector = false
    @State private var iosDetailNode: HSNode?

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
        .sheet(item: $iosDetailNode) { node in
            NavigationStack {
                NodeDetailInspector(
                    node: store.nodes.first(where: { $0.id == node.id }) ?? node,
                    onCustomizeIcon: { target in
                        iosDetailNode = nil
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(180))
                            iconPickingNode = target
                        }
                    },
                    onRename: { renamingNode = $0 },
                    onRoutes: { routingNode = $0 },
                    onTags: { taggingNode = $0 },
                    onExpiry: { expiringNode = $0 },
                    onDelete: {
                        iosDetailNode = nil
                        deletingNode = $0
                    }
                )
                .environment(store)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("common.done") { iosDetailNode = nil }
                    }
                }
            }
            .zoomNavigationTransition(sourceID: node.id, in: zoomNamespace)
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

    // MARK: - iOS Pure Apple HIG List (Reminders / Home / Settings Language)

    #if os(iOS)
    private var iOSAppleNativeContent: some View {
        List {
            // 1. Apple Reminders / Home 2x2 Summary Grid
            Section {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)
                    ],
                    spacing: 12
                ) {
                    SummaryMetricTile(
                        title: String(localized: "nodes.kpi.online", defaultValue: "Online Nodes"),
                        value: "\(store.onlineNodeCount)",
                        systemImage: "circle.inset.filled",
                        tint: .green,
                        subtitle: String(localized: "nodes.kpi.offline_count", defaultValue: "\(store.offlineNodeCount) offline"),
                        isSelected: filter == .online
                    ) {
                        toggleFilter(.online)
                    }

                    SummaryMetricTile(
                        title: String(localized: "nodes.kpi.all", defaultValue: "All Nodes"),
                        value: "\(store.nodes.count)",
                        systemImage: "server.rack",
                        tint: .blue,
                        subtitle: String(localized: "nodes.kpi.exit_count", defaultValue: "\(store.exitNodeCount) exit nodes"),
                        isSelected: filter == .all
                    ) {
                        withAnimation(.snappy) { filter = .all }
                    }

                    SummaryMetricTile(
                        title: String(localized: "nodes.filter.pending", defaultValue: "Pending Routes"),
                        value: "\(store.pendingRouteCount)",
                        systemImage: "point.3.connected.trianglepath.dotted",
                        tint: .orange,
                        subtitle: store.pendingRouteCount > 0
                            ? String(localized: "nodes.kpi.pending_tap_filter", defaultValue: "Tap to filter")
                            : String(localized: "nodes.kpi.all_approved", defaultValue: "All approved"),
                        isSelected: filter == .pending
                    ) {
                        toggleFilter(.pending)
                    }

                    SummaryMetricTile(
                        title: String(localized: "common.expired", defaultValue: "Expired"),
                        value: "\(store.expiredNodeCount)",
                        systemImage: "clock.badge.exclamationmark",
                        tint: .red,
                        subtitle: store.expiredNodeCount > 0
                            ? String(localized: "nodes.kpi.reauth_needed", defaultValue: "Re-auth required")
                            : String(localized: "nodes.kpi.all_valid", defaultValue: "All valid"),
                        isSelected: filter == .expired
                    ) {
                        toggleFilter(.expired)
                    }
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                .listRowBackground(Color.clear)
            }

            // 2. Live Control-Plane Connection Status Strip
            if let ov = store.overview {
                Section {
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            LivePulseDot(
                                color: store.isLoading || store.isProbingLatency ? .blue : (ov.healthy ? .green : .red),
                                isActive: ov.healthy || store.isLoading || store.isProbingLatency,
                                size: 9,
                                pulseScale: 2.3
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(
                                    store.isProbingLatency
                                        ? String(localized: "nodes.status.probing_latencies", defaultValue: "Probing node latencies…")
                                        : (ov.healthy
                                            ? String(localized: "nodes.status.control_plane_healthy", defaultValue: "Control plane running normally")
                                            : String(localized: "nodes.status.control_plane_unhealthy", defaultValue: "Control plane connection issue"))
                                )
                                .font(.subheadline.weight(.medium))
                                .contentTransition(.interpolate)

                                if let domain = store.effectiveMagicDNSDomain {
                                    Text(domain)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            if let ver = ov.version?.displayVersion {
                                BadgePill(text: ver, tone: .neutral, monospaced: true)
                            }

                            Button {
                                AppleHaptics.light()
                                Task { await store.probeLatencies() }
                            } label: {
                                Image(systemName: "waveform.path.ecg")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                                    .symbolEffect(.variableColor.iterative, isActive: store.isProbingLatency)
                                    .frame(width: 30, height: 30)
                                    .background(Color.accentColor.opacity(0.11), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(store.isProbingLatency || store.nodes.isEmpty)
                            .accessibilityLabel("menu.probe_latency")
                        }

                        if store.isProbingLatency || store.isLoading {
                            FlowingLinkBeam(state: .probing)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.vertical, 2)
                    .animation(AppleMotion.smooth, value: store.isProbingLatency)
                    .animation(AppleMotion.smooth, value: store.isLoading)
                }
            }

            // 3. Filter & Node List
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
                        Button {
                            iosDetailNode = node
                        } label: {
                            iOSNativeNodeRow(node)
                        }
                        .tint(.primary)
                        .zoomTransitionSource(id: node.id, in: zoomNamespace)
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
                    Menu {
                        Picker("common.filter_status", selection: $filter) {
                            ForEach(NodeFilter.allCases) { item in
                                Text(String(localized: "common.section_count", defaultValue: "\(item.title) (\(count(for: item)))")).tag(item)
                            }
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text("common.filter")
                            Image(systemName: "line.3.horizontal.decrease.circle")
                        }
                        .font(.caption.weight(.medium))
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
        .navigationBarTitleDisplayMode(.large)
        .trackFloatingAICompactOnScroll(store: store)
        .animation(AppleMotion.snappy, value: filter)
        .animation(AppleMotion.snappy, value: sortOrder)
        .refreshable {
            await store.refreshAll(silent: true)
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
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
                        store.presentAssistantSheet = true
                    } label: {
                        Label("menu.ai_assistant", systemImage: "sparkles")
                    }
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

    private func iOSNativeNodeRow(_ node: HSNode) -> some View {
        HStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                NodeIconAvatar(
                    node: node,
                    assignment: store.nodeIconAssignment(for: node),
                    size: 32
                )
                NodeStatusDot(status: node.status(), animated: node.online)
                    .offset(x: 3, y: 3)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(node.displayName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if node.isExitNode {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                    } else if !node.pendingRoutes.isEmpty {
                        BadgePill(text: String(localized: "nodes.badge.pending_count", defaultValue: "\(node.pendingRoutes.count) pending"), tone: .warning)
                    }
                }

                Text(iOSSubtitle(for: node))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 3) {
                if let ip = node.ipv4 {
                    Text(ip)
                        .font(.subheadline.monospaced().monospacedDigit())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                iOSStatusCaption(for: node)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private func iOSStatusCaption(for node: HSNode) -> some View {
        if node.isExpired() {
            Text("common.expired")
                .font(.caption)
                .foregroundStyle(.red)
        } else if node.online {
            if let ip = node.ipv4, case .measured(let ms) = store.latencies[ip] {
                let formatted = ms < 10 ? String(format: "%.1f ms", ms) : String(format: "%.0f ms", ms)
                Text(formatted)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(ms < 60 ? .green : .orange)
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
        var parts: [String] = ["#\(node.id)"]
        if let os = node.enrichment?.osDisplayName, !os.isEmpty {
            parts.append(os)
        }
        parts.append(node.userLabel)
        if let firstTag = node.tags.first {
            parts.append(firstTag)
        }
        return parts.joined(separator: " · ")
    }
    #endif

    // MARK: - macOS Native HIG Workspace

    #if os(macOS)
    private var macOSContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 165, maximum: 260), spacing: 10)], spacing: 10) {
                    SummaryMetricTile(
                        title: String(localized: "nodes.kpi.total", defaultValue: "Total Nodes"),
                        value: "\(store.nodes.count)",
                        systemImage: "server.rack",
                        tint: .blue,
                        subtitle: String(localized: "nodes.kpi.exit_count", defaultValue: "\(store.exitNodeCount) exit nodes"),
                        isSelected: filter == .all
                    ) { filter = .all }

                    SummaryMetricTile(
                        title: String(localized: "nodes.kpi.online", defaultValue: "Online Nodes"),
                        value: "\(store.onlineNodeCount)",
                        systemImage: "circle.inset.filled",
                        tint: .green,
                        subtitle: String(localized: "nodes.kpi.offline_count", defaultValue: "\(store.offlineNodeCount) offline"),
                        isSelected: filter == .online
                    ) { filter = .online }

                    SummaryMetricTile(
                        title: String(localized: "nodes.filter.pending", defaultValue: "Pending Routes"),
                        value: "\(store.pendingRouteCount)",
                        systemImage: "point.3.connected.trianglepath.dotted",
                        tint: .orange,
                        subtitle: store.pendingRouteCount > 0
                            ? String(localized: "nodes.kpi.pending_tap_filter", defaultValue: "Tap to filter")
                            : String(localized: "nodes.kpi.all_approved", defaultValue: "All approved"),
                        isSelected: filter == .pending
                    ) { filter = .pending }

                    SummaryMetricTile(
                        title: String(localized: "common.expired", defaultValue: "Expired"),
                        value: "\(store.expiredNodeCount)",
                        systemImage: "clock.badge.exclamationmark",
                        tint: .red,
                        subtitle: store.expiredNodeCount > 0
                            ? String(localized: "nodes.kpi.reauth_needed", defaultValue: "Re-auth required")
                            : String(localized: "nodes.kpi.all_valid", defaultValue: "All valid"),
                        isSelected: filter == .expired
                    ) { filter = .expired }
                }

                HStack {
                    Picker("common.filter", selection: $filter) {
                        ForEach(NodeFilter.allCases) { item in
                            Text("\(item.title) (\(count(for: item)))").tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 480)
                    Spacer()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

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
                            NodeStatusDot(status: node.status(), animated: node.online)
                            NodeIconAvatar(
                                node: node,
                                assignment: store.nodeIconAssignment(for: node),
                                size: 30
                            )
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
                                    ForEach(node.tags.prefix(2), id: \.self) { tag in
                                        BadgePill(text: tag, tone: .neutral, monospaced: true)
                                    }
                                }
                                HStack(spacing: 6) {
                                    Text("#\(node.id)")
                                    if !node.name.isEmpty && node.name != node.displayName {
                                        Text("· \(node.name)")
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
                            isProbing: store.isProbingLatency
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
                    store.activeSection = .assistant
                } label: {
                    Label("nodes.toolbar.ai_analysis", systemImage: "sparkles")
                }

                Button {
                    store.presentIconPackManagerSheet = true
                } label: {
                    Label("nodes.toolbar.icon_packs", systemImage: "photo.stack")
                }

                Button {
                    store.presentAuthRegistrationSheet = true
                } label: {
                    Label("nodes.toolbar.register_approve", systemImage: "person.badge.key")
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
                    if store.isLoading {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("common.refresh", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(store.isLoading)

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
                .inspectorColumnWidth(min: 300, ideal: 340, max: 420)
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
        withAnimation(.snappy) {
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
