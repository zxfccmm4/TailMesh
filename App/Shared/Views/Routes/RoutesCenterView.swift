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

    var dotColor: Color? {
        switch self {
        case .all: return nil
        case .pending: return .orange
        case .approved: return .green
        case .exitNodes: return .blue
        }
    }
}

struct RoutesCenterView: View {
    @Environment(AppStore.self) private var store
    @Environment(TailMeshAssistantController.self) private var assistantController

    @State private var filter: RouteFilter = .all
    @State private var searchText = ""
    @State private var showFullTopology = false
    #if os(macOS)
    @State private var showInlineTopology = true
    #endif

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
            #if os(iOS)
            ToolbarItemGroup(placement: .topBarTrailing) {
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

                AssistantToolbarButton(assistant: assistantController.manager) {
                    store.presentAssistantSheet = true
                }
            }

            ToolbarSpacer(.fixed, placement: .topBarTrailing)

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await store.refreshAll(silent: false) }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, value: store.isLoading)
                }
                .disabled(store.isLoading)
            }
            #else
            ToolbarItemGroup(placement: .primaryAction) {
                if store.pendingRouteCount > 0 {
                    Button {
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
                    withAnimation(AppleMotion.smooth) {
                        showInlineTopology.toggle()
                    }
                } label: {
                    Label("routes.topology.card_title", systemImage: showInlineTopology ? "rectangle.topthird.inset.filled" : "rectangle")
                }

                Button {
                    showFullTopology = true
                } label: {
                    Label("routes.toolbar.fullscreen_topology", systemImage: "arrow.up.left.and.arrow.down.right")
                }
            }

            ToolbarSpacer(.fixed, placement: .primaryAction)

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task { await store.refreshAll(silent: false) }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, value: store.isLoading)
                }
                .disabled(store.isLoading)

                AssistantToolbarButton(assistant: assistantController.manager) {
                    store.activeSection = .assistant
                }
            }
            #endif
        }
    }

    // MARK: - iOS 26 Native InsetGrouped Layout (Calm Static Preview + Single Filter Rail)

    #if os(iOS)
    private var iOSContent: some View {
        let approved = store.routeEntries.filter(\.isApproved).count

        return List {
            // 1. Calm Static Vector Topology Preview (Zero background TimelineView)
            Section {
                RouteTopologyCard()
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
            }

            // 2. Single Filter Chip Rail (Replaces redundant KPI tiles + Segmented picker)
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(RouteFilter.allCases) { item in
                            AppleFilterChip(
                                title: item.title,
                                count: count(for: item),
                                dotColor: item.dotColor,
                                isSelected: filter == item
                            ) {
                                filter = (filter == item && item != .all) ? .all : item
                            }
                        }
                    }
                    .padding(.horizontal, 1)
                }
                .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                .listRowBackground(Color.clear)
            }

            // 3. Clean Route Entries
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
        .scrollEdgeEffectStyle(.soft, for: .all)
        .navigationBarTitleDisplayMode(.large)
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

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.prefix)
                        .font(.body.monospaced().weight(.semibold))
                        .lineLimit(1)
                    if entry.isPending {
                        BadgePill(text: String(localized: "routes.badge.pending_short", defaultValue: "Pending"), tone: .warning)
                    } else if entry.isExitRoute {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                    }
                }

                HStack(spacing: 6) {
                    NodeStatusDot(status: entry.nodeOnline ? .online : .offline, size: 7)
                    Text("\(entry.nodeName) · \(entry.userLabel)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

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

    // MARK: - macOS 26 Tahoe Collapsible Topology + Compact Filter Bar + Table

    #if os(macOS)
    private var macOSContent: some View {
        let approved = store.routeEntries.filter(\.isApproved).count

        return VStack(spacing: 0) {
            if showInlineTopology {
                RouteTopologyCard()
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))

                Divider()
            }

            HStack(spacing: 8) {
                ForEach(RouteFilter.allCases) { item in
                    AppleFilterChip(
                        title: item.title,
                        count: count(for: item),
                        dotColor: item.dotColor,
                        isSelected: filter == item
                    ) {
                        filter = (filter == item && item != .all) ? .all : item
                    }
                }

                Spacer()

                Text(String(localized: "routes.ios_section_header", defaultValue: "\(filter.title) (\(entries.count) · \(approved) active)"))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)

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
                            if entry.isExitRoute {
                                BadgePill(
                                    text: String(localized: "common.exit", defaultValue: "Exit"),
                                    tone: .accent
                                )
                            }
                        }
                    }
                    .width(min: 180, ideal: 230)

                    TableColumn("routes.col.node") { entry in
                        HStack(spacing: 8) {
                            NodeStatusDot(status: entry.nodeOnline ? .online : .offline, size: 7)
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
