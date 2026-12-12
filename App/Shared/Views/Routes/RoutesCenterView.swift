import SwiftUI
import HeadscaleKit

enum RouteFilter: String, CaseIterable, Identifiable {
    case all
    case pending
    case approved
    case exitNodes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return String(localized: "common.all", defaultValue: "All")
        case .pending: return String(localized: "routes.status.pending", defaultValue: "Pending")
        case .approved: return String(localized: "routes.status.approved", defaultValue: "Approved")
        case .exitNodes: return String(localized: "common.exit_node", defaultValue: "Exit Node")
        }
    }
}

struct RoutesCenterView: View {
    @Environment(AppStore.self) private var store

    @State private var filter: RouteFilter = .all
    @State private var searchText = ""
    @State private var showFullTopology = false

    private var entries: [HSRouteEntry] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.routeEntries.filter { entry in
            if !q.isEmpty {
                let hay = "\(entry.prefix) \(entry.nodeName) \(entry.userLabel) \(entry.nodeIPv4 ?? "")".lowercased()
                if !hay.contains(q) { return false }
            }
            switch filter {
            case .all: return true
            case .pending: return entry.isPending
            case .approved: return entry.isApproved
            case .exitNodes: return entry.isExitRoute
            }
        }
    }

    var body: some View {
        Group {
            #if os(macOS)
            macOSContent
            #else
            iOSContent
            #endif
        }
        .navigationTitle("nav.tab.routes")
        .searchable(text: $searchText, prompt: "routes.search.prompt")
        .sheet(isPresented: $showFullTopology) {
            FullScreenTopologySheet()
                .environment(store)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if store.pendingRouteCount > 0 {
                    Button {
                        AppleHaptics.success()
                        Task { await store.approveAllPendingRoutes() }
                    } label: {
                        Label(
                            String(localized: "routes.toolbar.approve_all", defaultValue: "Approve All (\(store.pendingRouteCount))"),
                            systemImage: "checkmark.circle.fill"
                        )
                    }
                    .disabled(store.isMutating)
                }

                Button {
                    AppleHaptics.light()
                    showFullTopology = true
                } label: {
                    Label("routes.toolbar.fullscreen_topology", systemImage: "point.3.connected.trianglepath.dotted")
                }

                Button {
                    Task { await store.refreshAll(silent: false) }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, value: store.isLoading)
                }
                .disabled(store.isLoading)
            }
        }
    }

    // MARK: - iOS Native InsetGrouped Layout + Live Interactive Route Graph

    #if os(iOS)
    private var iOSContent: some View {
        let total = store.routeEntries.count
        let approved = store.routeEntries.filter(\.isApproved).count
        let pending = store.routeEntries.filter(\.isPending).count
        let exits = store.routeEntries.filter(\.isExitRoute).count

        return List {
            // 1. Live Interactive Route Topology Map
            Section {
                RouteTopologyCard()
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
            }

            // 2. Summary Metric Tiles
            Section {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                    spacing: 12
                ) {
                    SummaryMetricTile(
                        title: String(localized: "routes.kpi.total", defaultValue: "Total Routes"),
                        value: "\(total)",
                        systemImage: "point.3.connected.trianglepath.dotted",
                        tint: .blue,
                        subtitle: String(localized: "routes.kpi.exit_routes_count", defaultValue: "\(exits) exit routes"),
                        isSelected: filter == .all
                    ) {
                        withAnimation(AppleMotion.snappy) { filter = .all }
                    }
                    SummaryMetricTile(
                        title: String(localized: "routes.status.pending", defaultValue: "Pending"),
                        value: "\(pending)",
                        systemImage: "exclamationmark.circle",
                        tint: .orange,
                        subtitle: pending > 0
                            ? String(localized: "routes.kpi.waiting_admin", defaultValue: "Awaiting admin approval")
                            : String(localized: "nodes.kpi.all_approved", defaultValue: "All approved"),
                        isSelected: filter == .pending
                    ) {
                        withAnimation(AppleMotion.snappy) {
                            filter = (filter == .pending) ? .all : .pending
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                .listRowBackground(Color.clear)
            }

            // 3. Filter Segmented Picker
            Section {
                Picker("routes.filter.label", selection: $filter) {
                    ForEach(RouteFilter.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                .listRowBackground(Color.clear)
            }

            // 4. Route Entries
            Section {
                if entries.isEmpty {
                    ContentUnavailableView(
                        store.routeEntries.isEmpty
                            ? String(localized: "routes.empty.no_routes_title", defaultValue: "No Advertised Routes")
                            : String(localized: "routes.empty.filtered_title", defaultValue: "No Routes Match Filter"),
                        systemImage: "point.3.connected.trianglepath.dotted",
                        description: Text("routes.empty.ios_desc")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(entries) { entry in
                        iOSRouteRow(entry)
                    }
                }
            } header: {
                Text(String(localized: "routes.ios_section_header", defaultValue: "\(filter.title) (\(entries.count) · \(approved) active)"))
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .navigationBarTitleDisplayMode(.large)
        .trackFloatingAICompactOnScroll(store: store)
        .animation(AppleMotion.snappy, value: filter)
        .refreshable {
            await store.refreshAll(silent: true)
        }
    }

    private func iOSRouteRow(_ entry: HSRouteEntry) -> some View {
        HStack(spacing: 12) {
            SettingsIconBadge(
                systemImage: entry.isExitRoute ? "globe" : "point.3.connected.trianglepath.dotted",
                tint: entry.isPending ? .orange : (entry.isApproved ? (entry.isExitRoute ? .blue : .green) : .gray),
                size: 32
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(entry.prefix)
                        .font(.body.monospaced().weight(.semibold))
                    BadgePill(
                        text: entry.isExitRoute
                            ? String(localized: "common.exit", defaultValue: "Exit")
                            : String(localized: "common.subnet", defaultValue: "Subnet"),
                        tone: entry.isExitRoute ? .accent : .neutral
                    )
                    if entry.isPending {
                        BadgePill(text: String(localized: "routes.badge.pending_short", defaultValue: "Pending"), tone: .warning)
                    }
                }

                HStack(spacing: 6) {
                    NodeStatusDot(status: entry.nodeOnline ? .online : .offline, animated: entry.nodeOnline && entry.isApproved)
                    Text("\(entry.nodeName) · \(entry.userLabel)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { entry.isApproved },
                set: { next in
                    AppleHaptics.medium()
                    Task { await store.toggleRoute(entry, approved: next) }
                }
            ))
            .labelsHidden()
            .tint(.green)
            .disabled(store.isMutating)
        }
        .padding(.vertical, 3)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                store.copyToClipboard(entry.prefix, label: entry.prefix)
            } label: {
                Label("routes.action.copy_prefix", systemImage: "doc.on.doc")
            }
            .tint(.blue)
        }
    }
    #endif

    // MARK: - macOS Topology + Table Layout

    #if os(macOS)
    private var macOSContent: some View {
        let total = store.routeEntries.count
        let approved = store.routeEntries.filter(\.isApproved).count
        let pending = store.routeEntries.filter(\.isPending).count
        let exits = store.routeEntries.filter(\.isExitRoute).count

        return VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 14) {
                    RouteTopologyCard()

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 260), spacing: 10)], spacing: 10) {
                        SummaryMetricTile(
                            title: String(localized: "routes.kpi.total", defaultValue: "Total Routes"),
                            value: "\(total)",
                            systemImage: "point.3.connected.trianglepath.dotted",
                            tint: .blue,
                            subtitle: String(localized: "routes.kpi.total_mac_subtitle", defaultValue: "All advertised & approved routes"),
                            isSelected: filter == .all
                        ) {
                            withAnimation(AppleMotion.snappy) { filter = .all }
                        }
                        SummaryMetricTile(
                            title: String(localized: "routes.status.pending", defaultValue: "Pending"),
                            value: "\(pending)",
                            systemImage: "exclamationmark.circle",
                            tint: .orange,
                            subtitle: pending > 0
                                ? String(localized: "routes.kpi.waiting_admin", defaultValue: "Awaiting admin approval")
                                : String(localized: "nodes.kpi.all_approved", defaultValue: "All approved"),
                            isSelected: filter == .pending
                        ) {
                            withAnimation(AppleMotion.snappy) { filter = .pending }
                        }
                        SummaryMetricTile(
                            title: String(localized: "routes.status.approved", defaultValue: "Approved"),
                            value: "\(approved)",
                            systemImage: "checkmark.seal",
                            tint: .green,
                            subtitle: String(localized: "routes.kpi.approved_subtitle", defaultValue: "Currently active routes"),
                            isSelected: filter == .approved
                        ) {
                            withAnimation(AppleMotion.snappy) { filter = .approved }
                        }
                        SummaryMetricTile(
                            title: String(localized: "routes.kpi.exit_routes", defaultValue: "Exit Node Routes"),
                            value: "\(exits)",
                            systemImage: "globe",
                            tint: .teal,
                            subtitle: String(localized: "routes.kpi.exit_routes_subtitle", defaultValue: "0.0.0.0/0 and ::/0"),
                            isSelected: filter == .exitNodes
                        ) {
                            withAnimation(AppleMotion.snappy) { filter = .exitNodes }
                        }
                    }

                    HStack {
                        Picker("common.filter", selection: $filter) {
                            ForEach(RouteFilter.allCases) { item in
                                Text("\(item.title) (\(count(for: item)))").tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 420)
                        Spacer()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .frame(maxHeight: 450)

            Divider()

            if entries.isEmpty {
                ContentUnavailableView(
                    store.routeEntries.isEmpty
                        ? String(localized: "routes.empty.no_routes_title", defaultValue: "No Advertised Routes")
                        : String(localized: "routes.empty.filtered_title", defaultValue: "No Routes Match Filter"),
                    systemImage: "point.3.connected.trianglepath.dotted",
                    description: Text(
                        store.routeEntries.isEmpty
                            ? String(localized: "routes.empty.mac_desc", defaultValue: "Routes advertised with --advertise-routes or --advertise-exit-node will appear here.")
                            : String(localized: "routes.empty.filtered_desc", defaultValue: "Switch filters or clear your search to try again.")
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(entries) {
                    TableColumn("routes.col.prefix") { entry in
                        HStack(spacing: 8) {
                            Text(entry.prefix)
                                .font(.body.monospaced().weight(.semibold))
                            BadgePill(
                                text: entry.isExitRoute
                                    ? String(localized: "common.exit_node", defaultValue: "Exit Node")
                                    : String(localized: "routes.badge.subnet_route", defaultValue: "Subnet Route"),
                                tone: entry.isExitRoute ? .accent : .neutral
                            )
                        }
                    }
                    .width(min: 180, ideal: 230)

                    TableColumn("routes.col.node") { entry in
                        HStack(spacing: 8) {
                            NodeStatusDot(status: entry.nodeOnline ? .online : .offline, animated: entry.nodeOnline && entry.isApproved)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.nodeName)
                                    .font(.callout.weight(.medium))
                                if let ip = entry.nodeIPv4 {
                                    Text(ip)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .width(min: 150, ideal: 200)

                    TableColumn("nodes.col.user") { entry in
                        Text(entry.userLabel)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 80, ideal: 110)

                    TableColumn("nodes.col.status") { entry in
                        BadgePill(
                            text: entry.isApproved
                                ? String(localized: "routes.status.approved", defaultValue: "Approved")
                                : String(localized: "routes.status.pending", defaultValue: "Pending"),
                            tone: entry.isApproved ? .success : .warning
                        )
                    }
                    .width(min: 76, ideal: 90)

                    TableColumn("routes.col.enable_forwarding") { entry in
                        Toggle("", isOn: Binding(
                            get: { entry.isApproved },
                            set: { next in
                                Task { await store.toggleRoute(entry, approved: next) }
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .disabled(store.isMutating)
                    }
                    .width(min: 72, ideal: 84)
                }
            }
        }
    }
    #endif

    private func count(for filter: RouteFilter) -> Int {
        switch filter {
        case .all: return store.routeEntries.count
        case .pending: return store.routeEntries.filter(\.isPending).count
        case .approved: return store.routeEntries.filter(\.isApproved).count
        case .exitNodes: return store.routeEntries.filter(\.isExitRoute).count
        }
    }
}
