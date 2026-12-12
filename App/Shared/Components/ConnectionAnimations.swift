import SwiftUI
import HeadscaleKit

// MARK: - Live Breathing Connection Pulse Dot

/// Apple-native live status dot with a restrained concentric pulse ring for active connections.
struct LivePulseDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let color: Color
    var isActive: Bool = true
    var size: CGFloat = 8
    var pulseScale: CGFloat = 2.4

    @State private var animating = false

    var body: some View {
        ZStack {
            if isActive && !reduceMotion {
                Circle()
                    .fill(color.opacity(animating ? 0 : 0.38))
                    .frame(width: size, height: size)
                    .scaleEffect(animating ? pulseScale : 1.0)
            }
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .frame(width: size * 1.6, height: size * 1.6)
        .onAppear {
            startIfNeeded()
        }
        .onChange(of: isActive) { _, _ in
            startIfNeeded()
        }
    }

    private func startIfNeeded() {
        guard isActive && !reduceMotion else {
            animating = false
            return
        }
        animating = false
        withAnimation(AppleMotion.ambientPulse) {
            animating = true
        }
    }
}

// MARK: - Flowing Link Beam (Data / Control Plane Connection Stream)

/// Animated Apple-style connection beam with smooth flowing signal packets along a horizontal link.
struct FlowingLinkBeam: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum StateKind: Equatable {
        case idle
        case active
        case probing
        case warning
        case failed
    }

    let state: StateKind
    var dashed: Bool = false

    private var tint: Color {
        switch state {
        case .idle: return .secondary.opacity(0.35)
        case .active: return .green
        case .probing: return .accentColor
        case .warning: return .orange
        case .failed: return .red
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || state == .idle || state == .failed)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let speed: Double = state == .probing ? 1.45 : (state == .warning ? 0.55 : 0.72)

            Canvas { ctx, size in
                let midY = size.height / 2
                let start = CGPoint(x: 2, y: midY)
                let end = CGPoint(x: max(2, size.width - 2), y: midY)

                var basePath = Path()
                basePath.move(to: start)
                basePath.addLine(to: end)

                if dashed || state == .warning || state == .failed {
                    ctx.stroke(
                        basePath,
                        with: .color(tint.opacity(state == .failed ? 0.45 : 0.4)),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4])
                    )
                } else {
                    ctx.stroke(
                        basePath,
                        with: .color(tint.opacity(0.24)),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round)
                    )
                }

                guard !reduceMotion, state == .active || state == .probing || state == .warning else {
                    return
                }

                let span = max(1, end.x - start.x)
                let packetCount = state == .probing ? 3 : 2
                for i in 0..<packetCount {
                    let phase = (time * speed + Double(i) / Double(packetCount)).truncatingRemainder(dividingBy: 1.0)
                    let x = start.x + CGFloat(phase) * span
                    let alpha = sin(phase * .pi)

                    // Soft glow halo
                    let glowRect = CGRect(x: x - 6, y: midY - 6, width: 12, height: 12)
                    ctx.fill(Path(ellipseIn: glowRect), with: .color(tint.opacity(alpha * 0.25)))

                    // Crisp packet core
                    let coreRect = CGRect(x: x - 2.75, y: midY - 2.75, width: 5.5, height: 5.5)
                    ctx.fill(Path(ellipseIn: coreRect), with: .color(tint.opacity(0.35 + alpha * 0.65)))
                }
            }
        }
        .frame(height: 16)
    }
}

// MARK: - Server Connection Handshake Visual (Used in ServerEditorSheet & Live Status)

enum HandshakeVisualPhase: Equatable {
    case idle
    case probing
    case connected(generation: String, version: String?)
    case failed
}

struct ConnectionHandshakeCard: View {
    let hostLabel: String
    let phase: HandshakeVisualPhase

    private var beamState: FlowingLinkBeam.StateKind {
        switch phase {
        case .idle: return .idle
        case .probing: return .probing
        case .connected: return .active
        case .failed: return .failed
        }
    }

    private var statusTitle: String {
        switch phase {
        case .idle:
            return String(localized: "connection.handshake.idle", defaultValue: "Ready to probe control plane")
        case .probing:
            return String(localized: "connection.handshake.probing", defaultValue: "Establishing TLS handshake and probing API…")
        case .connected(let gen, let ver):
            if let ver, !ver.isEmpty {
                return String(localized: "connection.handshake.connected_version", defaultValue: "Connected · \(gen) · \(ver)")
            }
            return String(localized: "connection.handshake.connected", defaultValue: "Connected · \(gen)")
        case .failed:
            return String(localized: "connection.handshake.failed", defaultValue: "Connection or authentication failed")
        }
    }

    private var statusTint: Color {
        switch phase {
        case .idle: return .secondary
        case .probing: return .accentColor
        case .connected: return .green
        case .failed: return .red
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                endpointGlyph(
                    symbol: currentDeviceSymbol,
                    label: String(localized: "connection.local_device", defaultValue: "This Device"),
                    tint: .accentColor,
                    pulsing: phase == .probing
                )

                VStack(spacing: 3) {
                    FlowingLinkBeam(state: beamState, dashed: phase == .failed)
                    Text(
                        phase == .probing
                            ? "TLS / API"
                            : (phase == .failed
                                ? String(localized: "connection.interrupted", defaultValue: "Interrupted")
                                : "HTTPS")
                    )
                        .font(.caption2.monospaced())
                        .foregroundStyle(statusTint)
                }
                .frame(maxWidth: .infinity)

                endpointGlyph(
                    symbol: "server.rack",
                    label: hostLabel.isEmpty ? "Headscale" : hostLabel,
                    tint: statusTint,
                    pulsing: {
                        if case .connected = phase { return true }
                        return false
                    }()
                )
            }

            HStack(spacing: 6) {
                Group {
                    switch phase {
                    case .idle:
                        Image(systemName: "antenna.radiowaves.left.and.right")
                    case .probing:
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .symbolEffect(.variableColor.iterative, isActive: true)
                    case .connected:
                        Image(systemName: "checkmark.seal.fill")
                            .symbolEffect(.bounce, value: phase)
                    case .failed:
                        Image(systemName: "exclamationmark.triangle.fill")
                            .symbolEffect(.bounce, value: phase)
                    }
                }
                .foregroundStyle(statusTint)
                .font(.caption.weight(.semibold))

                Text(statusTitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(phase == .idle ? .secondary : statusTint)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 6)
        .animation(AppleMotion.smooth, value: phase)
    }

    private var currentDeviceSymbol: String {
        #if os(macOS)
        return "laptopcomputer"
        #else
        return "iphone"
        #endif
    }

    private func endpointGlyph(symbol: String, label: String, tint: Color, pulsing: Bool) -> some View {
        VStack(spacing: 5) {
            ZStack {
                if pulsing {
                    LivePulseDot(color: tint, isActive: true, size: 22, pulseScale: 1.75)
                        .opacity(0.35)
                }
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 40, height: 40)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: 88)
        }
    }
}

// MARK: - Single-Node Connection Path Diagram (Used in NodeDetailInspector)

struct NodeConnectionPathCard: View {
    let node: HSNode
    let serverName: String
    let latency: LatencyProbeResult?
    let isProbing: Bool
    var iconAssignment: NodeIconAssignment? = nil

    private var preferredDERP: HSDERPLatency? {
        node.enrichment?.derpLatencies.first(where: \.preferred) ?? node.enrichment?.derpLatencies.first
    }

    private var routeSummaryText: String? {
        if node.isExitNode {
            return node.approvedRoutes.count > 2
                ? String(localized: "connection.route.exit_and_subnet", defaultValue: "Exit + Subnets")
                : String(localized: "connection.route.exit_gateway", defaultValue: "Exit Gateway")
        }
        if !node.approvedRoutes.isEmpty {
            return String(localized: "connection.route.subnets_count", defaultValue: "\(node.approvedRoutes.count) subnets")
        }
        if !node.pendingRoutes.isEmpty {
            return String(localized: "connection.route.pending_count", defaultValue: "\(node.pendingRoutes.count) pending")
        }
        return nil
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                // Control Plane
                VStack(spacing: 4) {
                    Image(systemName: "network")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.blue)
                        .frame(width: 34, height: 34)
                        .background(Color.blue.opacity(0.12), in: Circle())
                    Text(serverName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: 70)
                }

                // Control -> Node Beam
                VStack(spacing: 2) {
                    FlowingLinkBeam(
                        state: isProbing ? .probing : (node.online ? .active : (node.isExpired() ? .failed : .idle))
                    )
                    Text(linkCaption)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(node.online ? .secondary : .tertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)

                // Target Node
                VStack(spacing: 4) {
                    ZStack(alignment: .bottomTrailing) {
                        NodeIconAvatar(
                            node: node,
                            assignment: iconAssignment,
                            size: 38
                        )
                        LivePulseDot(
                            color: node.status() == .online ? .green : (node.status() == .expired ? .red : .secondary),
                            isActive: node.status() == .online,
                            size: 7
                        )
                        .offset(x: 3, y: 3)
                    }
                    Text(node.displayName)
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                        .frame(maxWidth: 76)
                }

                // Optional Route Forwarding Branch
                if let routeSummary = routeSummaryText {
                    let hasPendingOnly = node.approvedRoutes.isEmpty && !node.pendingRoutes.isEmpty
                    VStack(spacing: 2) {
                        FlowingLinkBeam(
                            state: hasPendingOnly ? .warning : (node.online ? .active : .idle),
                            dashed: hasPendingOnly
                        )
                        Text(
                            hasPendingOnly
                                ? String(localized: "connection.forwarding.pending", defaultValue: "Pending")
                                : String(localized: "connection.forwarding.active", defaultValue: "Forwarding")
                        )
                            .font(.caption2)
                            .foregroundStyle(hasPendingOnly ? .orange : .secondary)
                    }
                    .frame(maxWidth: 62)

                    VStack(spacing: 4) {
                        Image(systemName: node.isExitNode ? "globe" : "point.3.connected.trianglepath.dotted")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(hasPendingOnly ? .orange : .teal)
                            .frame(width: 34, height: 34)
                            .background((hasPendingOnly ? Color.orange : Color.teal).opacity(0.13), in: Circle())
                        Text(routeSummary)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .frame(maxWidth: 68)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var linkCaption: String {
        if isProbing {
            return String(localized: "connection.probing_latency", defaultValue: "Probing latency…")
        }
        if !node.online {
            return node.isExpired()
                ? String(localized: "connection.key_expired", defaultValue: "Key expired")
                : String(localized: "connection.currently_offline", defaultValue: "Offline")
        }
        if case .measured(let ms) = latency {
            return ms < 10 ? String(format: "%.1f ms", ms) : String(format: "%.0f ms", ms)
        }
        if let derp = preferredDERP {
            return "\(derp.regionName) · \(String(format: "%.0fms", derp.latencyMs))"
        }
        return String(localized: "connection.mesh_online", defaultValue: "Mesh online")
    }
}

// MARK: - Animated Apple Mesh Constellation (Welcome Onboarding & Empty Hero)

struct MeshConstellationHero: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct OrbitNode {
        let angleDegrees: Double
        let radiusFactor: CGFloat
        let symbol: String
        let tint: Color
    }

    private let satellites: [OrbitNode] = [
        OrbitNode(angleDegrees: -145, radiusFactor: 0.78, symbol: "laptopcomputer", tint: .blue),
        OrbitNode(angleDegrees: -32, radiusFactor: 0.80, symbol: "iphone", tint: .teal),
        OrbitNode(angleDegrees: 38, radiusFactor: 0.76, symbol: "wifi.router", tint: .green),
        OrbitNode(angleDegrees: 142, radiusFactor: 0.78, symbol: "server.rack", tint: .indigo)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate

            GeometryReader { geo in
                let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                let maxRadius = min(geo.size.width, geo.size.height) * 0.44

                ZStack {
                    Canvas { ctx, _ in
                        // Subtle concentric Apple radar rings
                        for factor in [0.46, 0.78, 1.0] as [CGFloat] {
                            let r = maxRadius * factor
                            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                            ctx.stroke(
                                Path(ellipseIn: rect),
                                with: .color(Color.accentColor.opacity(0.09)),
                                style: StrokeStyle(lineWidth: 1, dash: factor == 1.0 ? [3, 4] : [])
                            )
                        }

                        // Soft breathing halo from center
                        let pulsePhase = (t * 0.42).truncatingRemainder(dividingBy: 1.0)
                        let pulseR = maxRadius * (0.28 + CGFloat(pulsePhase) * 0.68)
                        let pulseRect = CGRect(x: center.x - pulseR, y: center.y - pulseR, width: pulseR * 2, height: pulseR * 2)
                        ctx.stroke(
                            Path(ellipseIn: pulseRect),
                            with: .color(Color.accentColor.opacity((1 - pulsePhase) * 0.22)),
                            style: StrokeStyle(lineWidth: 1.5)
                        )

                        // Connecting lines & flowing signal dots
                        for (idx, sat) in satellites.enumerated() {
                            let pt = satellitePosition(sat, center: center, maxRadius: maxRadius, time: t, idx: idx)
                            var path = Path()
                            path.move(to: center)
                            path.addLine(to: pt)
                            ctx.stroke(path, with: .color(sat.tint.opacity(0.24)), lineWidth: 1.5)

                            if !reduceMotion {
                                let flow = (t * 0.55 + Double(idx) * 0.27).truncatingRemainder(dividingBy: 1.0)
                                let px = center.x + (pt.x - center.x) * CGFloat(flow)
                                let py = center.y + (pt.y - center.y) * CGFloat(flow)
                                let dotRect = CGRect(x: px - 2.8, y: py - 2.8, width: 5.6, height: 5.6)
                                ctx.fill(Path(ellipseIn: dotRect), with: .color(sat.tint.opacity(sin(flow * .pi) * 0.85)))
                            }
                        }
                    }

                    // Satellite device badges
                    ForEach(Array(satellites.enumerated()), id: \.offset) { idx, sat in
                        let pt = satellitePosition(sat, center: center, maxRadius: maxRadius, time: t, idx: idx)
                        Image(systemName: sat.symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(sat.tint)
                            .frame(width: 36, height: 36)
                            .background(AppleSurface.cardBackground, in: Circle())
                            .overlay(Circle().strokeBorder(sat.tint.opacity(0.22), lineWidth: 1))
                            .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
                            .position(pt)
                    }

                    // Center TailMesh Hub
                    Image(systemName: "network")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 62, height: 62)
                        .background(
                            LinearGradient(
                                colors: [Color.blue, Color.blue.opacity(0.82)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .shadow(color: Color.blue.opacity(0.28), radius: 14, y: 6)
                        .position(center)
                }
            }
        }
        .frame(width: 228, height: 228)
    }

    private func satellitePosition(_ sat: OrbitNode, center: CGPoint, maxRadius: CGFloat, time: Double, idx: Int) -> CGPoint {
        let drift = reduceMotion ? 0 : sin(time * 0.8 + Double(idx) * 1.4) * 4.5
        let rad = (sat.angleDegrees + drift) * .pi / 180
        let r = maxRadius * sat.radiusFactor
        return CGPoint(x: center.x + cos(rad) * r, y: center.y + sin(rad) * r)
    }
}
