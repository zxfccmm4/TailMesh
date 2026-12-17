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

    private var navigationSubtitleText: String {
        let approved = store.routeEntries.filter(\.isApproved).count
        return String(localized: "routes.ios_section_header", defaultValue: "\(filter.title) (\(entries.count) · \(approved) active)")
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
        .navigationSubtitle(navigationSubtitleText)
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

    // MARK: - Pending Approval Callout Banner

    private var pendingRoutesActionBanner: some View {
        let pendingSummary = store.routeEntries
            .filter(\.isPending)
            .prefix(2)
            .map { "\($0.prefix) · \($0.nodeName)" }
            .joined(separator: ", ")

        return HStack(spacing: 12) {
            AppleSymbolCircle(systemImage: "exclamationmark.triangle.fill", tint: .orange, size: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "menubar.pending_routes_banner", defaultValue: "\(store.pendingRouteCount) pending routes"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                if !pendingSummary.isEmpty {
                    Text(pendingSummary)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            Button("menubar.approve_all") {
                AppleHaptics.success()
                Task { await store.approveAllPendingRoutes() }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.orange)
            .disabled(store.isMutating)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .appleCard(cornerRadius: AppleRadius.tile, background: Color.orange.opacity(0.11))
    }

    // MARK: - iOS Apple HIG Layout

    #if os(iOS)
    private var iOSContent: some View {
        let approved = store.routeEntries.filter(\.isApproved).count

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 1. Live Mesh & Route Topology Card
                RouteTopologyCard()

                // 2. Actionable Pending Approval Callout
                if store.pendingRouteCount > 0 {
                    pendingRoutesActionBanner
                }

                // 3. Content-Layer Filter Pills
                AppleFilterRail(spacing: 8) {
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

                // 4. Section Header + Grouped Route List Card
                VStack(alignment: .leading, spacing: 8) {
                    Text(String(localized: "routes.ios_section_header", defaultValue: "\(filter.title) (\(entries.count) · \(approved) active)"))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)

                    if entries.isEmpty {
                        ContentUnavailableView(
                            store.routeEntries.isEmpty
                                ? String(localized: "routes.empty.no_routes_title", defaultValue: "No Advertised Routes")
                                : String(localized: "routes.empty.filtered_title", defaultValue: "No Routes Match Filter"),
                            systemImage: "point.3.connected.trianglepath.dotted",
                            description: Text("routes.empty.ios_desc")
                        )
                        .padding(.vertical, 28)
                        .frame(maxWidth: .infinity)
                        .appleCard()
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                                if idx > 0 {
                                    AppleDivider(leadingInset: 62)
                                }
                                iOSRouteRow(entry)
                            }
                        }
                        .appleCard()
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .background(AppleSurface.groupedBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.large)
        .refreshable {
            await store.refreshAll(silent: true)
        }
    }

    private func iOSRouteRow(_ entry: HSRouteEntry) -> some View {
        let iconTint: Color = entry.isPending
            ? .orange
            : (entry.isApproved ? (entry.isExitRoute ? .blue : .green) : .secondary)

        return HStack(spacing: 12) {
            AppleSymbolCircle(
                systemImage: entry.isExitRoute ? "globe" : "point.3.connected.trianglepath.dotted",
                tint: iconTint,
                size: 34
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.prefix)
                        .font(.body.monospaced().monospacedDigit().weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                        .layoutPriority(1)
                    if entry.isPending {
                        BadgePill(text: String(localized: "routes.badge.pending_short", defaultValue: "Pending"), tone: .warning)
                            .fixedSize()
                    } else if entry.isExitRoute {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                            .fixedSize()
                    }
                }

                HStack(spacing: 6) {
                    NodeStatusDot(status: entry.nodeOnline ? .online : .offline, size: 6.5)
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
            .disabled(store.isMutating)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contextMenu {
            Button {
                store.copyToClipboard(entry.prefix, label: entry.prefix)
            } label: {
                Label("routes.action.copy_prefix", systemImage: "doc.on.doc")
            }
        }
    }
    #endif

    // MARK: - macOS Collapsible Topology + Filter Rail + Table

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
            }

            if store.pendingRouteCount > 0 {
                pendingRoutesActionBanner
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            HStack(spacing: 10) {
                AppleFilterRail(spacing: 6) {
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

                Spacer()

                Text(String(localized: "routes.ios_section_header", defaultValue: "\(filter.title) (\(entries.count) · \(approved) active)"))
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)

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
                            Image(systemName: entry.isExitRoute ? "globe" : "point.3.connected.trianglepath.dotted")
                                .font(.callout)
                                .foregroundStyle(entry.isPending ? .orange : (entry.isApproved ? .blue : .secondary))
                            Text(entry.prefix)
                                .font(.body.monospaced().weight(.semibold))
                            if entry.isExitRoute {
                                BadgePill(
                                    text: String(localized: "common.exit", defaultValue: "Exit"),
                                    tone: .accent
                                )
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .width(min: 190, ideal: 240)

                    TableColumn("routes.col.node") { entry in
                        HStack(spacing: 8) {
                            NodeStatusDot(status: entry.nodeOnline ? .online : .offline, size: 7.5)
                            VStack(alignment: .leading, spacing: 1.5) {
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
                    .width(min: 76, ideal: 92)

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
        .animation(AppleMotion.smooth, value: store.pendingRouteCount)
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
