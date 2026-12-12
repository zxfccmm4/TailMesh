import SwiftUI
import HeadscaleKit

// MARK: - Topology Display Scope

enum TopologyScope: String, CaseIterable, Identifiable {
    case routes
    case online
    case all

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .routes: return String(localized: "nav.tab.routes", defaultValue: "Routes")
        case .online: return String(localized: "common.online", defaultValue: "Online")
        case .all: return String(localized: "common.all", defaultValue: "All")
        }
    }

    var fullTitle: String {
        switch self {
        case .routes: return String(localized: "routes.topology.scope.routes_full", defaultValue: "Route Topology")
        case .online: return String(localized: "routes.topology.scope.online_full", defaultValue: "Online Mesh")
        case .all: return String(localized: "nodes.kpi.all", defaultValue: "All Nodes")
        }
    }
}

// MARK: - Topology Graph Models

private enum TopologySelection: Equatable {
    case hub
    case node(String)
    case destination(String)
}

private struct TopologyDestination: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let isExit: Bool
    let isApproved: Bool
    let isPending: Bool
    let gatewayNodeID: String
    let gatewayOnline: Bool
    let routeEntries: [HSRouteEntry]
}

// MARK: - Calm Static Inline Route Topology Preview Card (Zero Background CPU)

struct RouteTopologyCard: View {
    private enum ZoomSource: Hashable {
        case topologyCard
    }

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var zoomNamespace

    @State private var scope: TopologyScope = .routes
    @State private var selection: TopologySelection?
    @State private var showFullScreen = false

    private var effectiveScope: TopologyScope {
        if scope == .routes && store.routeEntries.isEmpty {
            return .online
        }
        return scope
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header Strip
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    ControlPlaneLiveDot(
                        color: store.overview?.healthy == false ? Color.red : Color.green,
                        isActive: store.overview?.healthy != false,
                        size: 7.5
                    )
                    Text("routes.topology.card_title")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                Picker("common.view", selection: $scope) {
                    ForEach(TopologyScope.allCases) { item in
                        Text(item.shortTitle).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 162)
                .controlSize(.mini)

                Button {
                    AppleHaptics.light()
                    showFullScreen = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 30, height: 30)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .help("routes.topology.fullscreen_help")
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 9)

            // Crisp Concentric Static Vector Canvas (Zero 30fps TimelineView in scrolling lists)
            let innerRadius = AppleRadius.concentric(outer: AppleRadius.hero, inset: 10, minimum: 12)
            let canvasShape = RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
            TailnetTopologyCanvas(
                scope: effectiveScope,
                compact: true,
                interactiveTransform: false,
                animateFlows: false,
                selection: $selection
            )
            .frame(height: 280)
            .background {
                ZStack {
                    canvasShape.fill(AppleSurface.groupedBackground.opacity(colorScheme == .dark ? 0.65 : 0.58))
                    RadialGradient(
                        colors: [
                            Color.accentColor.opacity(colorScheme == .dark ? 0.10 : 0.05),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: 210
                    )
                }
            }
            .overlay {
                canvasShape.strokeBorder(
                    Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05),
                    lineWidth: 0.6
                )
            }
            .clipShape(canvasShape)
            .padding(.horizontal, 10)

            // Selected Element Quick Bar or Legend
            if let selection {
                TopologySelectionBar(
                    selection: selection,
                    onClose: {
                        withAnimation(AppleMotion.snappy) { self.selection = nil }
                    }
                )
                .padding(.horizontal, 10)
                .padding(.top, 9)
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                topologyLegend
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }
        }
        .tailMeshCard(cornerRadius: AppleRadius.hero)
        .zoomTransitionSource(id: ZoomSource.topologyCard, in: zoomNamespace, cornerRadius: AppleRadius.hero)
        .animation(AppleMotion.smooth, value: selection)
        .animation(AppleMotion.snappy, value: scope)
        .onAppear {
            #if DEBUG
            if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "--topology-scope"),
               ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
                switch ProcessInfo.processInfo.arguments[idx + 1].lowercased() {
                case "routes": scope = .routes
                case "online": scope = .online
                case "all": scope = .all
                default: break
                }
            }
            #endif
        }
        .sheet(isPresented: $showFullScreen) {
            FullScreenTopologySheet(initialScope: effectiveScope)
                .environment(store)
                .zoomNavigationTransition(sourceID: ZoomSource.topologyCard, in: zoomNamespace)
        }
    }

    private var topologyLegend: some View {
        HStack(spacing: 12) {
            legendItem(color: .green, dashed: false, label: String(localized: "routes.topology.legend.forwarded", defaultValue: "Forwarded"))
            legendItem(color: .orange, dashed: true, label: String(localized: "routes.status.pending", defaultValue: "Pending"))
            legendItem(color: .blue, dashed: false, label: String(localized: "routes.topology.legend.online_mesh", defaultValue: "Online Mesh"))
            Spacer()
            Text("routes.topology.tap_to_inspect")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
    }

    private func legendItem(color: Color, dashed: Bool, label: String) -> some View {
        HStack(spacing: 5) {
            if dashed {
                HStack(spacing: 2) {
                    Capsule().fill(color).frame(width: 5, height: 2)
                    Capsule().fill(color).frame(width: 5, height: 2)
                }
            } else {
                Capsule().fill(color).frame(width: 12, height: 2.5)
            }
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

// MARK: - Full-Screen Interactive Topology Sheet (iOS 26 GlassEffectContainer HUD)

struct FullScreenTopologySheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var glassNamespace

    @State private var scope: TopologyScope
    @State private var selection: TopologySelection?
    @State private var zoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero

    init(initialScope: TopologyScope = .routes) {
        _scope = State(initialValue: initialScope)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                TailnetTopologyCanvas(
                    scope: scope,
                    compact: false,
                    interactiveTransform: true,
                    animateFlows: true,
                    externalScale: $zoomScale,
                    externalOffset: $panOffset,
                    selection: $selection
                )
                .background {
                    ZStack {
                        AppleSurface.groupedBackground
                        RadialGradient(
                            colors: [
                                Color.accentColor.opacity(colorScheme == .dark ? 0.14 : 0.06),
                                Color.teal.opacity(colorScheme == .dark ? 0.06 : 0.03),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 20,
                            endRadius: 420
                        )
                    }
                    .ignoresSafeArea()
                }

                // Single OS 26 GlassEffectContainer floating HUD (Apple Maps style)
                GlassEffectContainer(spacing: 12) {
                    VStack(spacing: 10) {
                        if let selection {
                            TopologySelectionBar(
                                selection: selection,
                                usesClearSurface: true,
                                onClose: {
                                    withAnimation(AppleMotion.snappy) { self.selection = nil }
                                }
                            )
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .glassEffectID("topology-inspector", in: glassNamespace)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }

                        HStack(spacing: 10) {
                            Picker("routes.topology.mode_picker", selection: $scope) {
                                ForEach(TopologyScope.allCases) { item in
                                    Text(item.shortTitle).tag(item)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 210)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .glassEffect(.regular, in: .capsule)
                            .glassEffectID("topology-scope", in: glassNamespace)

                            Spacer()

                            HStack(spacing: 2) {
                                Button {
                                    AppleHaptics.selection()
                                    withAnimation(AppleMotion.snappy) {
                                        zoomScale = max(0.65, zoomScale - 0.2)
                                    }
                                } label: {
                                    Image(systemName: "minus")
                                        .font(.caption.weight(.semibold))
                                        .frame(width: 30, height: 30)
                                }

                                Button {
                                    AppleHaptics.light()
                                    withAnimation(AppleMotion.smooth) {
                                        zoomScale = 1.0
                                        panOffset = .zero
                                    }
                                } label: {
                                    Text("\(Int(round(zoomScale * 100)))%")
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .frame(minWidth: 42, minHeight: 30)
                                }

                                Button {
                                    AppleHaptics.selection()
                                    withAnimation(AppleMotion.snappy) {
                                        zoomScale = min(2.4, zoomScale + 0.2)
                                    }
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.caption.weight(.semibold))
                                        .frame(width: 30, height: 30)
                                }
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .glassEffect(.regular.interactive(), in: .capsule)
                            .glassEffectID("topology-zoom", in: glassNamespace)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
                }
            }
            .animation(AppleMotion.smooth, value: selection)
            .animation(AppleMotion.snappy, value: scope)
            .navigationTitle("routes.topology.fullscreen_title")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await store.probeLatencies() }
                    } label: {
                        Label("common.probing", systemImage: "waveform.path.ecg")
                            .symbolEffect(.variableColor.iterative, isActive: store.isProbingLatency)
                    }
                    .disabled(store.isProbingLatency || store.nodes.isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 820, idealWidth: 960, minHeight: 580, idealHeight: 660)
        #endif
    }
}

// MARK: - Core Port-Anchored Topology Canvas

private struct TailnetTopologyCanvas: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    let scope: TopologyScope
    let compact: Bool
    let interactiveTransform: Bool
    let animateFlows: Bool
    var externalScale: Binding<CGFloat>? = nil
    var externalOffset: Binding<CGSize>? = nil
    @Binding var selection: TopologySelection?

    @State private var localScale: CGFloat = 1.0
    @State private var gestureScale: CGFloat = 1.0
    @State private var localOffset: CGSize = .zero
    @State private var gestureDrag: CGSize = .zero

    private var hubDiameter: CGFloat { compact ? 42 : 52 }
    private var peerIconSize: CGFloat { compact ? 32 : 40 }
    private var gatewayIconSize: CGFloat { compact ? 36 : 44 }
    private var destinationWidth: CGFloat { compact ? 124 : 152 }
    private var overflowWidth: CGFloat { 48 }

    private var shouldAnimate: Bool {
        animateFlows && !reduceMotion && scenePhase == .active
    }

    private var activeScale: CGFloat {
        (externalScale?.wrappedValue ?? localScale) * gestureScale
    }

    private var activeOffset: CGSize {
        let base = externalOffset?.wrappedValue ?? localOffset
        return CGSize(width: base.width + gestureDrag.width, height: base.height + gestureDrag.height)
    }

    private var destinations: [TopologyDestination] {
        let byNode = Dictionary(grouping: store.routeEntries, by: \.nodeID)
        var result: [TopologyDestination] = []

        for (nodeID, entries) in byNode.sorted(by: { $0.key < $1.key }) {
            let exitEntries = entries.filter(\.isExitRoute)
            if !exitEntries.isEmpty {
                let anyApproved = exitEntries.contains(where: \.isApproved)
                let anyPending = exitEntries.contains(where: \.isPending)
                result.append(
                    TopologyDestination(
                        id: "exit-\(nodeID)",
                        title: String(localized: "routes.topology.internet_exit", defaultValue: "Internet Exit"),
                        subtitle: exitEntries.map(\.prefix).joined(separator: " · "),
                        isExit: true,
                        isApproved: anyApproved,
                        isPending: anyPending,
                        gatewayNodeID: nodeID,
                        gatewayOnline: exitEntries.first?.nodeOnline ?? false,
                        routeEntries: exitEntries
                    )
                )
            }

            for sub in entries.filter({ !$0.isExitRoute }) {
                result.append(
                    TopologyDestination(
                        id: "sub-\(nodeID)-\(sub.prefix)",
                        title: sub.prefix,
                        subtitle: String(localized: "routes.topology.subnet_forwarding", defaultValue: "Subnet"),
                        isExit: false,
                        isApproved: sub.isApproved,
                        isPending: sub.isPending,
                        gatewayNodeID: nodeID,
                        gatewayOnline: sub.nodeOnline,
                        routeEntries: [sub]
                    )
                )
            }
        }
        return result
    }

    private var gatewayNodes: [HSNode] {
        let gatewayIDs = Set(destinations.map(\.gatewayNodeID))
        return store.nodes
            .filter { gatewayIDs.contains($0.id) }
            .sorted { a, b in
                if a.online != b.online { return a.online }
                return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            }
    }

    private var visiblePeers: [HSNode] {
        let gatewayIDs = Set(gatewayNodes.map(\.id))
        let base: [HSNode]
        switch scope {
        case .routes:
            base = store.nodes.filter { !gatewayIDs.contains($0.id) && $0.online }
        case .online:
            base = store.nodes.filter { $0.online }
        case .all:
            base = store.nodes
        }

        let sorted = base.sorted { a, b in
            if a.online != b.online { return a.online }
            return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
        }
        let maxCount: Int
        if compact {
            maxCount = scope == .routes ? 3 : 6
        } else {
            maxCount = scope == .all ? 16 : 12
        }
        return Array(sorted.prefix(maxCount))
    }

    private var hiddenPeerOverflowCount: Int {
        let gatewayIDs = Set(gatewayNodes.map(\.id))
        let total: Int
        switch scope {
        case .routes:
            total = store.nodes.filter { !gatewayIDs.contains($0.id) && $0.online }.count
        case .online:
            total = store.nodes.filter { $0.online }.count
        case .all:
            total = store.nodes.count
        }
        return max(0, total - visiblePeers.count)
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let layout = computeLayout(in: size)

            ZStack {
                // 1. Subtle Apple engineering dot grid + tap-to-deselect background
                Canvas { ctx, canvasSize in
                    let spacing: CGFloat = 20
                    let dotColor = Color.primary.opacity(0.05)
                    var x: CGFloat = spacing / 2
                    while x < canvasSize.width {
                        var y: CGFloat = spacing / 2
                        while y < canvasSize.height {
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: x - 0.7, y: y - 0.7, width: 1.4, height: 1.4)),
                                with: .color(dotColor)
                            )
                            y += spacing
                        }
                        x += spacing
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if selection != nil {
                        withAnimation(AppleMotion.snappy) { selection = nil }
                    }
                }

                // 2. Subtle Column Stage Headers in Layered Route Mode
                if layout.isLayered {
                    ForEach(layout.columnHeaders, id: \.title) { header in
                        Text(header.title)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .position(x: header.x, y: 14)
                    }
                }

                // 3. Port-to-Port Cubic Bézier Wires (Static in compact cards; smooth GPU flow only in full screen)
                if shouldAnimate {
                    TimelineView(.animation(paused: !shouldAnimate)) { context in
                        let time = context.date.timeIntervalSinceReferenceDate
                        wiresCanvas(layout: layout, time: time, drawPackets: true)
                    }
                    .allowsHitTesting(false)
                } else {
                    wiresCanvas(layout: layout, time: 0, drawPackets: false)
                        .allowsHitTesting(false)
                }

                // 4. Hub Icon
                hubAnchoredView(labelAbove: layout.isLayered)
                    .position(layout.hubPoint)

                // 5. Peer & Gateway Icons
                ForEach(layout.nodePositions, id: \.node.id) { item in
                    nodeAnchoredView(item.node, isGateway: item.isGateway)
                        .position(item.point)
                }

                // 6. Overflow Cluster Pill
                if let overflowPt = layout.overflowPoint, hiddenPeerOverflowCount > 0 {
                    Text(String(localized: "routes.topology.overflow_count", defaultValue: "+\(hiddenPeerOverflowCount)"))
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: overflowWidth, height: 22)
                        .background(AppleSurface.cardBackground, in: Capsule())
                        .position(overflowPt)
                }

                // 7. Uniform Destination Cards
                ForEach(layout.destinationPositions, id: \.destination.id) { item in
                    destinationCardView(item.destination)
                        .position(item.point)
                }
            }
            .scaleEffect(activeScale)
            .offset(activeOffset)
            .gesture(interactiveTransform ? combinedGestures : nil)
        }
    }

    private func wiresCanvas(layout: ComputedLayout, time: Double, drawPackets: Bool) -> some View {
        Canvas { ctx, _ in
            // Concentric ambient rings in radial modes
            if !layout.isLayered {
                let rx = layout.radialRadiusX
                let ry = layout.radialRadiusY
                for factor in [0.52, 1.0] as [CGFloat] {
                    let rect = CGRect(
                        x: layout.hubPoint.x - rx * factor,
                        y: layout.hubPoint.y - ry * factor,
                        width: rx * factor * 2,
                        height: ry * factor * 2
                    )
                    ctx.stroke(
                        Path(ellipseIn: rect),
                        with: .color(Color.primary.opacity(0.055)),
                        style: StrokeStyle(lineWidth: 1, dash: factor == 1.0 ? [3, 5] : [])
                    )
                }
            }

            // Draw each exact port-to-port wire
            for (idx, edge) in layout.edges.enumerated() {
                let highlighted = isEdgeHighlighted(edge)
                let alphaScale: Double = highlighted ? 1.0 : 0.18
                let wire = cubicPath(for: edge)

                if edge.dashed {
                    ctx.stroke(
                        wire,
                        with: .color(edge.color.opacity(0.60 * alphaScale)),
                        style: StrokeStyle(lineWidth: highlighted ? 1.9 : 1.3, lineCap: .round, dash: [4.5, 4])
                    )
                } else {
                    if highlighted {
                        ctx.stroke(
                            wire,
                            with: .color(edge.color.opacity(0.14 * alphaScale)),
                            style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                        )
                    }
                    ctx.stroke(
                        wire,
                        with: .color(edge.color.opacity(0.48 * alphaScale)),
                        style: StrokeStyle(lineWidth: highlighted ? 2.0 : 1.3, lineCap: .round)
                    )
                }

                let portR: CGFloat = highlighted ? 2.2 : 1.6
                for pt in [edge.from, edge.to] {
                    let portRect = CGRect(x: pt.x - portR, y: pt.y - portR, width: portR * 2, height: portR * 2)
                    ctx.fill(Path(ellipseIn: portRect), with: .color(edge.color.opacity(0.60 * alphaScale)))
                }

                if drawPackets && edge.animated && highlighted {
                    let speed = edge.fast ? 0.62 : 0.42
                    let t = (time * speed + Double(idx) * 0.23).truncatingRemainder(dividingBy: 1.0)
                    let pt = pointOnCubic(for: edge, t: CGFloat(t))
                    let fade = sin(t * .pi)

                    let halo = CGRect(x: pt.x - 4.5, y: pt.y - 4.5, width: 9.0, height: 9.0)
                    ctx.fill(Path(ellipseIn: halo), with: .color(edge.color.opacity(fade * 0.22)))

                    let core = CGRect(x: pt.x - 2.2, y: pt.y - 2.2, width: 4.4, height: 4.4)
                    ctx.fill(Path(ellipseIn: core), with: .color(edge.color.opacity(0.45 + fade * 0.55)))
                }
            }
        }
    }

    // MARK: - Interactive Gestures

    private var combinedGestures: some Gesture {
        SimultaneousGesture(
            DragGesture()
                .onChanged { value in
                    gestureDrag = value.translation
                }
                .onEnded { value in
                    let base = externalOffset?.wrappedValue ?? localOffset
                    let next = CGSize(width: base.width + value.translation.width, height: base.height + value.translation.height)
                    if let externalOffset {
                        externalOffset.wrappedValue = next
                    } else {
                        localOffset = next
                    }
                    gestureDrag = .zero
                },
            MagnifyGesture()
                .onChanged { value in
                    gestureScale = value.magnification
                }
                .onEnded { value in
                    let base = externalScale?.wrappedValue ?? localScale
                    let clamped = min(2.4, max(0.65, base * value.magnification))
                    if let externalScale {
                        externalScale.wrappedValue = clamped
                    } else {
                        localScale = clamped
                    }
                    gestureScale = 1.0
                }
        )
    }

    // MARK: - Strictly Icon-Centered Node Views

    private func hubAnchoredView(labelAbove: Bool) -> some View {
        let isSelected = selection == .hub
        let healthy = store.overview?.healthy != false
        let baseColor: Color = healthy ? .blue : .red

        return Button {
            AppleHaptics.selection()
            withAnimation(AppleMotion.snappy) {
                selection = isSelected ? nil : .hub
            }
        } label: {
            ZStack {
                Circle()
                    .fill(baseColor.opacity(0.14))
                    .frame(width: hubDiameter + 12, height: hubDiameter + 12)

                Circle()
                    .fill(baseColor.gradient)
                    .frame(width: hubDiameter, height: hubDiameter)
                    .overlay {
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.42), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: baseColor.opacity(0.30), radius: 10, y: 4)

                Image(systemName: "network")
                    .font(.system(size: compact ? 18 : 22, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .overlay {
                if isSelected {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.95), lineWidth: 2)
                        .padding(2)
                }
            }
            .frame(width: hubDiameter, height: hubDiameter)
            .overlay(alignment: labelAbove ? .bottom : .top) {
                Text(store.selectedProfile?.name ?? "Headscale")
                    .font(.system(size: compact ? 10 : 11, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(
                        labelAbove ? Color.clear : AppleSurface.cardBackground.opacity(0.88),
                        in: Capsule()
                    )
                    .frame(width: compact ? 96 : 128)
                    .fixedSize(horizontal: false, vertical: true)
                    .offset(y: labelAbove ? -(hubDiameter + 6) : (hubDiameter + 4))
            }
            .scaleEffect(isSelected ? 1.07 : 1.0)
        }
        .buttonStyle(.plain)
    }

    private func nodeAnchoredView(_ node: HSNode, isGateway: Bool) -> some View {
        let isSelected = selection == .node(node.id)
        let isDimmed = selection != nil && !isNodeRelatedToSelection(node.id)
        let iconSize = isGateway ? gatewayIconSize : peerIconSize
        let cornerRadius = isGateway ? max(7, iconSize * 0.27) : iconSize / 2
        let tint: Color = isGateway
            ? (node.pendingRoutes.isEmpty ? .teal : .orange)
            : (node.online ? .blue : .secondary)

        return Button {
            AppleHaptics.selection()
            withAnimation(AppleMotion.snappy) {
                selection = isSelected ? nil : .node(node.id)
            }
        } label: {
            ZStack(alignment: .bottomTrailing) {
                NodeIconAvatar(
                    node: node,
                    assignment: store.nodeIconAssignment(for: node),
                    size: iconSize,
                    circular: !isGateway
                )
                .overlay {
                    if isSelected || isGateway {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                isSelected ? tint : tint.opacity(0.42),
                                lineWidth: isSelected ? 2 : 1.1
                            )
                    }
                }
                .shadow(color: .black.opacity(isSelected ? 0.14 : 0.05), radius: isSelected ? 8 : 4, y: 2)

                NodeStatusDot(
                    status: node.status(),
                    size: 8,
                    ringColor: AppleSurface.cardBackground
                )
                .offset(x: 2, y: 2)
            }
            .frame(width: iconSize, height: iconSize)
            .overlay(alignment: .top) {
                VStack(spacing: 1.5) {
                    Text(node.displayName)
                        .font(.system(size: compact ? 9.5 : 11, weight: isGateway || isSelected ? .semibold : .medium))
                        .foregroundStyle(node.online ? .primary : .secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(AppleSurface.cardBackground.opacity(0.84), in: Capsule())
                        .frame(width: compact ? (isGateway ? 78 : 68) : 112)

                    if let ip = node.ipv4, case .measured(let ms) = store.latencies[ip], node.online {
                        Text(ms < 10 ? String(format: "%.1fms", ms) : String(format: "%.0fms", ms))
                            .font(.system(size: 9, weight: .semibold).monospacedDigit())
                            .foregroundStyle(ms < 50 ? .green : (ms < 140 ? .blue : .orange))
                    }
                }
                .fixedSize()
                .offset(y: iconSize + 4)
            }
            .opacity(isDimmed ? 0.32 : 1.0)
            .scaleEffect(isSelected ? 1.08 : 1.0)
        }
        .buttonStyle(.plain)
    }

    private func destinationCardView(_ dest: TopologyDestination) -> some View {
        let isSelected = selection == .destination(dest.id)
        let isDimmed = selection != nil && !isDestinationRelatedToSelection(dest)
        let tint: Color = dest.isPending ? .orange : (dest.isApproved ? (dest.isExit ? .blue : .green) : .secondary)

        return Button {
            AppleHaptics.selection()
            withAnimation(AppleMotion.snappy) {
                selection = isSelected ? nil : .destination(dest.id)
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: dest.isExit ? "globe" : "point.3.connected.trianglepath.dotted")
                    .font(.system(size: compact ? 10.5 : 13, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: compact ? 20 : 26, height: compact ? 20 : 26)
                    .background(tint.opacity(0.13), in: Circle())

                VStack(alignment: .leading, spacing: 1) {
                    Text(dest.title)
                        .font(.system(size: compact ? (dest.isExit ? 10.5 : 9.5) : 11, weight: .semibold, design: dest.isExit ? .default : .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(
                        dest.isPending
                            ? String(localized: "routes.status.pending", defaultValue: "Pending")
                            : (dest.isApproved
                                ? String(localized: "routes.topology.legend.forwarded", defaultValue: "Forwarded")
                                : String(localized: "common.disabled", defaultValue: "Disabled"))
                    )
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(tint)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 6)
            .frame(width: destinationWidth)
            .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? tint : tint.opacity(0.28), lineWidth: isSelected ? 1.8 : 0.8)
            )
            .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
            .opacity(isDimmed ? 0.32 : 1.0)
            .scaleEffect(isSelected ? 1.06 : 1.0)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Selection Highlight Helpers

    private func isNodeRelatedToSelection(_ nodeID: String) -> Bool {
        switch selection {
        case .none, .hub:
            return true
        case .node(let id):
            return id == nodeID
        case .destination(let destID):
            return destinations.first(where: { $0.id == destID })?.gatewayNodeID == nodeID
        }
    }

    private func isDestinationRelatedToSelection(_ dest: TopologyDestination) -> Bool {
        switch selection {
        case .none, .hub:
            return true
        case .node(let id):
            return dest.gatewayNodeID == id
        case .destination(let destID):
            return dest.id == destID
        }
    }

    private func isEdgeHighlighted(_ edge: TopologyEdge) -> Bool {
        guard let selection else { return true }
        switch selection {
        case .hub:
            return edge.involvesHub
        case .node(let id):
            return edge.nodeIDs.contains(id)
        case .destination(let destID):
            return edge.destinationID == destID
        }
    }

    // MARK: - Exact Port-to-Port Layout Engine

    private struct ColumnHeader {
        let title: String
        let x: CGFloat
    }

    private struct PositionedNode {
        let node: HSNode
        let point: CGPoint
        let isGateway: Bool
    }

    private struct PositionedDestination {
        let destination: TopologyDestination
        let point: CGPoint
    }

    private struct TopologyEdge {
        let from: CGPoint
        let to: CGPoint
        let c1: CGPoint
        let c2: CGPoint
        let color: Color
        let dashed: Bool
        let animated: Bool
        let fast: Bool
        let involvesHub: Bool
        let nodeIDs: Set<String>
        let destinationID: String?
    }

    private struct ComputedLayout {
        let isLayered: Bool
        let columnHeaders: [ColumnHeader]
        let hubPoint: CGPoint
        let radialRadiusX: CGFloat
        let radialRadiusY: CGFloat
        let nodePositions: [PositionedNode]
        let destinationPositions: [PositionedDestination]
        let overflowPoint: CGPoint?
        let edges: [TopologyEdge]
    }

    private func computeLayout(in size: CGSize) -> ComputedLayout {
        let w = max(240, size.width)
        let h = max(210, size.height)

        if scope == .routes && !gatewayNodes.isEmpty {
            return computeLayeredRouteLayout(w: w, h: h)
        } else {
            return computeRadialMeshLayout(w: w, h: h)
        }
    }

    private func computeLayeredRouteLayout(w: CGFloat, h: CGFloat) -> ComputedLayout {
        let peerX = max(36, w * 0.115)
        let destX = w - destinationWidth / 2 - 10
        let midSpan = max(84, (destX - destinationWidth / 2) - (peerX + peerIconSize / 2))
        let hubX = peerX + peerIconSize / 2 + midSpan * 0.36
        let gwX = peerX + peerIconSize / 2 + midSpan * 0.74

        let topMargin: CGFloat = 44
        let bottomMargin: CGFloat = 50
        let midY = topMargin + (h - topMargin - bottomMargin) * 0.5
        let hubPoint = CGPoint(x: hubX, y: midY)

        var nodePositions: [PositionedNode] = []
        var destinationPositions: [PositionedDestination] = []
        var edges: [TopologyEdge] = []
        var overflowPoint: CGPoint? = nil

        let hubR = hubDiameter / 2
        let peerR = peerIconSize / 2
        let gwR = gatewayIconSize / 2
        let destHalfW = destinationWidth / 2

        let peers = visiblePeers
        let peerSlots = peers.count + (hiddenPeerOverflowCount > 0 ? 1 : 0)
        for (i, peer) in peers.enumerated() {
            let y = verticalSlot(index: i, total: peerSlots, top: topMargin, bottom: h - bottomMargin)
            let pt = CGPoint(x: peerX, y: y)
            nodePositions.append(PositionedNode(node: peer, point: pt, isGateway: false))

            let from = CGPoint(x: pt.x + peerR + 4, y: pt.y)
            let to = CGPoint(x: hubPoint.x - hubR - 4, y: hubPoint.y)
            edges.append(
                makeHorizontalSCurve(
                    from: from,
                    to: to,
                    color: .blue,
                    dashed: false,
                    animated: peer.online,
                    fast: false,
                    involvesHub: true,
                    nodeIDs: [peer.id],
                    destinationID: nil
                )
            )
        }

        if hiddenPeerOverflowCount > 0 {
            let y = verticalSlot(index: peers.count, total: peerSlots, top: topMargin, bottom: h - bottomMargin)
            let pt = CGPoint(x: peerX, y: y)
            overflowPoint = pt

            let from = CGPoint(x: pt.x + overflowWidth / 2 + 4, y: pt.y)
            let to = CGPoint(x: hubPoint.x - hubR - 4, y: hubPoint.y)
            edges.append(
                makeHorizontalSCurve(
                    from: from,
                    to: to,
                    color: .blue,
                    dashed: true,
                    animated: false,
                    fast: false,
                    involvesHub: true,
                    nodeIDs: [],
                    destinationID: nil
                )
            )
        }

        let gateways = gatewayNodes
        var gatewayMap: [String: CGPoint] = [:]
        for (i, gw) in gateways.enumerated() {
            let y = verticalSlot(index: i, total: gateways.count, top: topMargin + 14, bottom: h - bottomMargin - 14)
            let pt = CGPoint(x: gwX, y: y)
            gatewayMap[gw.id] = pt
            nodePositions.append(PositionedNode(node: gw, point: pt, isGateway: true))

            let from = CGPoint(x: hubPoint.x + hubR + 4, y: hubPoint.y)
            let to = CGPoint(x: pt.x - gwR - 4, y: pt.y)
            edges.append(
                makeHorizontalSCurve(
                    from: from,
                    to: to,
                    color: gw.online ? .teal : .secondary,
                    dashed: !gw.online,
                    animated: gw.online,
                    fast: true,
                    involvesHub: true,
                    nodeIDs: [gw.id],
                    destinationID: nil
                )
            )
        }

        let dests = Array(destinations.prefix(compact ? 4 : 10))
        let destTop = dests.count <= 2 ? topMargin + 20 : topMargin + 4
        let destBottom = dests.count <= 2 ? h - bottomMargin - 16 : h - bottomMargin - 4
        for (i, dest) in dests.enumerated() {
            let y = verticalSlot(index: i, total: dests.count, top: destTop, bottom: destBottom)
            let pt = CGPoint(x: destX, y: y)
            destinationPositions.append(PositionedDestination(destination: dest, point: pt))

            if let gwPt = gatewayMap[dest.gatewayNodeID] {
                let from = CGPoint(x: gwPt.x + gwR + 4, y: gwPt.y)
                let to = CGPoint(x: pt.x - destHalfW - 4, y: pt.y)
                let edgeColor: Color = dest.isPending ? .orange : (dest.isApproved ? (dest.isExit ? .blue : .green) : .secondary)
                edges.append(
                    makeHorizontalSCurve(
                        from: from,
                        to: to,
                        color: edgeColor,
                        dashed: dest.isPending || !dest.isApproved || !dest.gatewayOnline,
                        animated: dest.gatewayOnline && (dest.isApproved || dest.isPending),
                        fast: dest.isApproved && dest.gatewayOnline,
                        involvesHub: false,
                        nodeIDs: [dest.gatewayNodeID],
                        destinationID: dest.id
                    )
                )
            }
        }

        let headers = [
            ColumnHeader(title: String(localized: "routes.topology.col.online_peers", defaultValue: "Online Peers"), x: peerX),
            ColumnHeader(title: String(localized: "nav.sidebar.control_plane", defaultValue: "Control Plane"), x: hubX),
            ColumnHeader(title: String(localized: "routes.topology.col.gateways", defaultValue: "Gateways"), x: gwX),
            ColumnHeader(title: String(localized: "routes.topology.col.destinations", defaultValue: "Destinations"), x: destX)
        ]

        return ComputedLayout(
            isLayered: true,
            columnHeaders: headers,
            hubPoint: hubPoint,
            radialRadiusX: 0,
            radialRadiusY: 0,
            nodePositions: nodePositions,
            destinationPositions: destinationPositions,
            overflowPoint: overflowPoint,
            edges: edges
        )
    }

    private func computeRadialMeshLayout(w: CGFloat, h: CGFloat) -> ComputedLayout {
        let center = CGPoint(x: w * 0.5, y: h * 0.47)
        let rx = min(w * 0.36, compact ? 128 : 230)
        let ry = min(h * 0.34, compact ? 84 : 185)

        let gatewayIDs = Set(gatewayNodes.map(\.id))
        let nodes = visiblePeers
        var nodePositions: [PositionedNode] = []
        var edges: [TopologyEdge] = []

        let hubR = hubDiameter / 2
        let sectorOffset = Double.pi / Double(max(1, nodes.count))

        for (i, node) in nodes.enumerated() {
            let angle = -Double.pi / 2 + sectorOffset + (2 * Double.pi * Double(i)) / Double(max(1, nodes.count))
            let pt = CGPoint(
                x: center.x + CGFloat(cos(angle)) * rx,
                y: center.y + CGFloat(sin(angle)) * ry
            )
            let isGW = gatewayIDs.contains(node.id)
            let nodeR = (isGW ? gatewayIconSize : peerIconSize) / 2
            nodePositions.append(PositionedNode(node: node, point: pt, isGateway: isGW))

            let dx = pt.x - center.x
            let dy = pt.y - center.y
            let dist = max(1, hypot(dx, dy))
            let ux = dx / dist
            let uy = dy / dist

            let from = CGPoint(x: center.x + ux * (hubR + 4), y: center.y + uy * (hubR + 4))
            let to = CGPoint(x: pt.x - ux * (nodeR + 4), y: pt.y - uy * (nodeR + 4))
            let mid = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
            let bend: CGFloat = (i % 2 == 0) ? 10 : -10
            let ctrl = CGPoint(x: mid.x - uy * bend, y: mid.y + ux * bend)

            edges.append(
                TopologyEdge(
                    from: from,
                    to: to,
                    c1: ctrl,
                    c2: ctrl,
                    color: isGW ? .teal : (node.online ? .blue : .secondary),
                    dashed: !node.online,
                    animated: node.online,
                    fast: isGW && node.online,
                    involvesHub: true,
                    nodeIDs: [node.id],
                    destinationID: nil
                )
            )
        }

        let overflowPt: CGPoint? = hiddenPeerOverflowCount > 0
            ? CGPoint(x: w - 36, y: h - 18)
            : nil

        return ComputedLayout(
            isLayered: false,
            columnHeaders: [],
            hubPoint: center,
            radialRadiusX: rx,
            radialRadiusY: ry,
            nodePositions: nodePositions,
            destinationPositions: [],
            overflowPoint: overflowPt,
            edges: edges
        )
    }

    // MARK: - Cubic Bézier Math Helpers

    private func makeHorizontalSCurve(
        from: CGPoint,
        to: CGPoint,
        color: Color,
        dashed: Bool,
        animated: Bool,
        fast: Bool,
        involvesHub: Bool,
        nodeIDs: Set<String>,
        destinationID: String?
    ) -> TopologyEdge {
        let handle = max(18, abs(to.x - from.x) * 0.52)
        let c1 = CGPoint(x: from.x + handle, y: from.y)
        let c2 = CGPoint(x: to.x - handle, y: to.y)
        return TopologyEdge(
            from: from,
            to: to,
            c1: c1,
            c2: c2,
            color: color,
            dashed: dashed,
            animated: animated,
            fast: fast,
            involvesHub: involvesHub,
            nodeIDs: nodeIDs,
            destinationID: destinationID
        )
    }

    private func verticalSlot(index: Int, total: Int, top: CGFloat, bottom: CGFloat) -> CGFloat {
        guard total > 1 else { return (top + bottom) / 2 }
        let usable = max(20, bottom - top)
        return top + usable * CGFloat(index) / CGFloat(total - 1)
    }

    private func cubicPath(for edge: TopologyEdge) -> Path {
        var path = Path()
        path.move(to: edge.from)
        path.addCurve(to: edge.to, control1: edge.c1, control2: edge.c2)
        return path
    }

    private func pointOnCubic(for edge: TopologyEdge, t: CGFloat) -> CGPoint {
        let u = 1 - t
        let uu = u * u
        let uuu = uu * u
        let tt = t * t
        let ttt = tt * t

        let x = uuu * edge.from.x + 3 * uu * t * edge.c1.x + 3 * u * tt * edge.c2.x + ttt * edge.to.x
        let y = uuu * edge.from.y + 3 * uu * t * edge.c1.y + 3 * u * tt * edge.c2.y + ttt * edge.to.y
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Selection Inspector Bar (Inline Actions on Topology)

private struct TopologySelectionBar: View {
    @Environment(AppStore.self) private var store

    let selection: TopologySelection
    var usesClearSurface: Bool = false
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            switch selection {
            case .hub:
                hubSummary
            case .node(let id):
                if let node = store.nodes.first(where: { $0.id == id }) {
                    nodeSummary(node)
                }
            case .destination(let destID):
                destinationSummary(destID: destID)
            }

            Spacer(minLength: 4)

            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.body)
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, usesClearSurface ? 0 : 12)
        .padding(.vertical, usesClearSurface ? 0 : 9)
        .background(
            usesClearSurface ? AnyShapeStyle(Color.clear) : AnyShapeStyle(AppleSurface.subtleFill),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
    }

    private var hubSummary: some View {
        HStack(spacing: 8) {
            Image(systemName: "network")
                .foregroundStyle(.blue)
            VStack(alignment: .leading, spacing: 1) {
                Text(store.selectedProfile?.name ?? String(localized: "system.section.control_plane", defaultValue: "Headscale Control Plane"))
                    .font(.caption.weight(.semibold))
                Text(
                    String(
                        localized: "routes.topology.hub_summary",
                        defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online · \(store.routeEntries.count) routes"
                    )
                )
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
    }

    private func nodeSummary(_ node: HSNode) -> some View {
        HStack(spacing: 8) {
            NodeIconAvatar(
                node: node,
                assignment: store.nodeIconAssignment(for: node),
                size: 32
            )
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(node.displayName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    BadgePill(
                        text: node.online
                            ? String(localized: "common.online", defaultValue: "Online")
                            : String(localized: "common.offline", defaultValue: "Offline"),
                        tone: node.online ? .success : .neutral
                    )
                    if node.isExitNode {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                    }
                }
                HStack(spacing: 6) {
                    if let ip = node.ipv4 {
                        Text(ip)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    if !node.approvedRoutes.isEmpty {
                        Text(String(localized: "routes.topology.forwarded_count", defaultValue: "Forwarded \(node.approvedRoutes.count)"))
                            .font(.caption2)
                            .foregroundStyle(.green)
                    }
                    if !node.pendingRoutes.isEmpty {
                        Text(String(localized: "routes.topology.pending_count", defaultValue: "Pending \(node.pendingRoutes.count)"))
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }

            Spacer(minLength: 4)

            if let ip = node.ipv4 {
                AnimatedCopyButton(title: "IP") {
                    store.copyToClipboard(ip, label: ip)
                }
            }
        }
    }

    @ViewBuilder
    private func destinationSummary(destID: String) -> some View {
        let matchedEntries: [HSRouteEntry] = {
            if destID.hasPrefix("exit-") {
                let nodeID = String(destID.dropFirst(5))
                return store.routeEntries.filter { $0.nodeID == nodeID && $0.isExitRoute }
            } else if destID.hasPrefix("sub-") {
                let rest = String(destID.dropFirst(4))
                return store.routeEntries.filter { "\($0.nodeID)-\($0.prefix)" == rest }
            }
            return []
        }()

        if let first = matchedEntries.first {
            let allApproved = matchedEntries.allSatisfy(\.isApproved)
            HStack(spacing: 8) {
                Image(systemName: first.isExitRoute ? "globe" : "point.3.connected.trianglepath.dotted")
                    .foregroundStyle(allApproved ? .green : .orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text(
                        first.isExitRoute
                            ? String(
                                localized: "routes.topology.internet_exit_prefixes",
                                defaultValue: "Internet Exit (\(matchedEntries.map(\.prefix).joined(separator: ", ")))"
                            )
                            : first.prefix
                    )
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    Text(
                        allApproved
                            ? String(localized: "routes.topology.via_approved", defaultValue: "Via \(first.nodeName) · Approved")
                            : String(localized: "routes.topology.via_pending", defaultValue: "Via \(first.nodeName) · Pending")
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Button(
                    allApproved
                        ? String(localized: "common.disable", defaultValue: "Disable")
                        : String(localized: "auth.approve", defaultValue: "Approve")
                ) {
                    AppleHaptics.medium()
                    Task {
                        for entry in matchedEntries {
                            await store.toggleRoute(entry, approved: !allApproved)
                        }
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(allApproved ? .secondary : .green)
                .controlSize(.mini)
                .disabled(store.isMutating)
            }
        }
    }
}
