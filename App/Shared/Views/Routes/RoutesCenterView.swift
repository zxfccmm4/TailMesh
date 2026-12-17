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
        case .pending: return SlackWater.sunAmber
        case .approved: return SlackWater.healthyGreen
        case .exitNodes: return SlackWater.blue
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
        #if os(macOS)
        .navigationSubtitle(navigationSubtitleText)
        #endif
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

    // MARK: - Slack Water Actionable Pending Approval Banner

    private var pendingRoutesActionBanner: some View {
        let pendingSummary = store.routeEntries
            .filter(\.isPending)
            .prefix(2)
            .map { "\($0.prefix) · \($0.nodeName)" }
            .joined(separator: ", ")

        return HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(SlackWater.sunAmber)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "menubar.pending_routes_banner", defaultValue: "\(store.pendingRouteCount) pending routes"))
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(SlackWater.ink)
                if !pendingSummary.isEmpty {
                    Text(pendingSummary)
                        .font(SlackType.monoMicro)
                        .foregroundStyle(SlackWater.secondary)
                        .lineLimit(1)
                }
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

    // MARK: - iOS Slack Water Layout (Warm Paper Canvas + Marine Topology Card + Crisp Route Table)

    #if os(iOS)
    private var iOSContent: some View {
        let approved = store.routeEntries.filter(\.isApproved).count

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 1. Marine Topology Chart Card
                RouteTopologyCard()

                // 2. Actionable Pending Approval Banner
                if store.pendingRouteCount > 0 {
                    pendingRoutesActionBanner
                }

                // 3. Flat Instrument Filter Rail
                SlackFilterRail(spacing: 6) {
                    ForEach(RouteFilter.allCases) { item in
                        SlackFilterChip(
                            title: item.title,
                            count: count(for: item),
                            dotColor: item.dotColor,
                            isSelected: filter == item
                        ) {
                            filter = (filter == item && item != .all) ? .all : item
                        }
                    }
                }

                // 4. Section Header
                Text(String(localized: "routes.ios_section_header", defaultValue: "\(filter.title) (\(entries.count) · \(approved) active)"))
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(SlackWater.text)
                    .padding(.horizontal, 2)

                // 5. Pure White 18pt Route Table Card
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
                    .slackCard()
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                            if idx > 0 {
                                SlackHairline(leadingInset: 36)
                            }
                            iOSRouteRow(entry)
                        }
                    }
                    .slackCard()
                }
            }
            .padding(.horizontal, SlackSpacing.screenMargin)
            .padding(.top, 10)
            .padding(.bottom, 40)
        }
        .background(SlackWater.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await store.refreshAll(silent: true)
        }
    }

    private func iOSRouteRow(_ entry: HSRouteEntry) -> some View {
        HStack(spacing: 12) {
            SlackTriangleMarker(
                direction: entry.isPending ? .down : .up,
                color: entry.isPending
                    ? SlackWater.lowRed
                    : (entry.isApproved ? SlackWater.highBlue : SlackWater.tertiary),
                size: 9
            )
            .frame(width: 14)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.prefix)
                        .font(.system(size: 15, weight: .semibold, design: .monospaced).monospacedDigit())
                        .foregroundStyle(SlackWater.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.86)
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
                        .font(.system(size: 13))
                        .foregroundStyle(SlackWater.secondary)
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
            .tint(SlackWater.blue)
            .disabled(store.isMutating)
        }
        .padding(.horizontal, 14)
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

    // MARK: - macOS Collapsible Marine Topology + Filter Rail + Table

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
                SlackFilterRail(spacing: 6) {
                    ForEach(RouteFilter.allCases) { item in
                        SlackFilterChip(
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
                    .foregroundStyle(SlackWater.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(SlackWater.canvas)

            SlackHairline()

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
                .background(SlackWater.canvas)
            } else {
                Table(entries) {
                    TableColumn("routes.col.prefix") { entry in
                        HStack(spacing: 8) {
                            SlackTriangleMarker(
                                direction: entry.isPending ? .down : .up,
                                color: entry.isPending ? SlackWater.lowRed : (entry.isApproved ? SlackWater.highBlue : SlackWater.tertiary),
                                size: 8.5
                            )
                            Text(entry.prefix)
                                .font(.body.monospaced().weight(.semibold))
                                .foregroundStyle(SlackWater.ink)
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
                                    .foregroundStyle(SlackWater.ink)
                                if let ip = entry.nodeIPv4 {
                                    Text(ip)
                                        .font(SlackType.monoMicro)
                                        .foregroundStyle(SlackWater.secondary)
                                }
                            }
                        }
                    }
                    .width(min: 150, ideal: 200)

                    TableColumn("nodes.col.user") { entry in
                        Text(entry.userLabel)
                            .font(.callout)
                            .foregroundStyle(SlackWater.secondary)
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
                        .tint(SlackWater.blue)
                        .disabled(store.isMutating)
                    }
                    .width(min: 72, ideal: 84)
                }
            }
        }
        .background(SlackWater.canvas)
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
