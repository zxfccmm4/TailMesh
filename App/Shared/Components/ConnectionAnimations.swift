import SwiftUI
import HeadscaleKit

// MARK: - Single-Point GPU-Native Control Plane Live Indicator

/// Calm, layout-isolated status glyph powered by native GPU `.symbolEffect(.breathe.plain)`.
/// Strictly reserved for single-point Control Plane headers (never inside scrolling list/table rows).
struct ControlPlaneLiveDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let color: Color
    var isActive: Bool = true
    var size: CGFloat = 9

    var body: some View {
        ZStack {
            if isActive {
                Circle()
                    .fill(color.opacity(0.22))
                    .frame(width: size * 1.9, height: size * 1.9)
            }
            Image(systemName: "circle.fill")
                .font(.system(size: size))
                .foregroundStyle(color)
                .symbolEffect(.breathe.plain, options: .repeating, isActive: isActive && !reduceMotion)
        }
        .frame(width: size * 1.9, height: size * 1.9)
        .accessibilityHidden(true)
    }
}

// MARK: - Native Indeterminate Activity Strip (Zero TimelineView Overhead)

struct InlineActivityBar: View {
    var tint: Color = .accentColor

    var body: some View {
        ProgressView()
            .progressViewStyle(.linear)
            .tint(tint)
            .controlSize(.mini)
    }
}

// MARK: - Calm Vector Connection Line (Static at Rest, Native Symbol Effect While Probing)

struct ConnectionLinkLine: View {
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
        case .idle: return .secondary.opacity(0.38)
        case .active: return .green
        case .probing: return .accentColor
        case .warning: return .orange
        case .failed: return .red
        }
    }

    var body: some View {
        ZStack {
            GeometryReader { geo in
                let midY = geo.size.height / 2
                let path = Path { p in
                    p.move(to: CGPoint(x: 3, y: midY))
                    p.addLine(to: CGPoint(x: max(3, geo.size.width - 3), y: midY))
                }

                if state == .active || state == .probing {
                    path.stroke(
                        tint.opacity(0.18),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                }

                path.stroke(
                    tint.opacity(state == .active ? 0.72 : 0.45),
                    style: StrokeStyle(
                        lineWidth: 2,
                        lineCap: .round,
                        dash: (dashed || state == .warning || state == .failed) ? [4, 4] : []
                    )
                )
            }

            if state == .probing {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .symbolEffect(.variableColor.iterative, isActive: true)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(AppleSurface.cardBackground, in: Capsule())
            } else if state == .active {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
                    .overlay(Circle().stroke(AppleSurface.cardBackground, lineWidth: 1.5))
            } else if state == .failed {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.red)
                    .padding(3.5)
                    .background(AppleSurface.cardBackground, in: Circle())
            }
        }
        .frame(height: 18)
    }
}

// MARK: - Server Connection Handshake Visual (Used in ServerEditorSheet)

enum HandshakeVisualPhase: Equatable {
    case idle
    case probing
    case connected(generation: String, version: String?)
    case failed
}

struct ConnectionHandshakeCard: View {
    let hostLabel: String
    let phase: HandshakeVisualPhase

    private var lineState: ConnectionLinkLine.StateKind {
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
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                endpointGlyph(
                    symbol: currentDeviceSymbol,
                    label: String(localized: "connection.local_device", defaultValue: "This Device"),
                    tint: .accentColor,
                    active: phase == .probing
                )

                VStack(spacing: 4) {
                    ConnectionLinkLine(state: lineState, dashed: phase == .failed)
                    Text(
                        phase == .probing
                            ? "TLS / API"
                            : (phase == .failed
                                ? String(localized: "connection.interrupted", defaultValue: "Interrupted")
                                : "HTTPS")
                    )
                    .font(.caption2.monospaced().weight(.medium))
                    .foregroundStyle(statusTint)
                }
                .frame(maxWidth: .infinity)

                endpointGlyph(
                    symbol: "server.rack",
                    label: hostLabel.isEmpty ? "Headscale" : hostLabel,
                    tint: statusTint,
                    active: false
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
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(statusTint.opacity(phase == .idle ? 0.08 : 0.12), in: Capsule())
        }
        .padding(.vertical, 8)
        .animation(AppleMotion.smooth, value: phase)
    }

    private var currentDeviceSymbol: String {
        #if os(macOS)
        return "laptopcomputer"
        #else
        return "iphone"
        #endif
    }

    private func endpointGlyph(symbol: String, label: String, tint: Color, active: Bool) -> some View {
        VStack(spacing: 6) {
            let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .symbolEffect(.pulse, isActive: active)
                .frame(width: 44, height: 44)
                .background(tint.opacity(0.12), in: shape)
                .overlay(shape.strokeBorder(tint.opacity(0.24), lineWidth: 0.65))

            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: 92)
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
        HStack(spacing: 8) {
            // Control Plane
            VStack(spacing: 5) {
                SettingsIconBadge(systemImage: "network", tint: .blue, size: 36)
                Text(serverName)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: 74)
            }

            // Control -> Node Link
            VStack(spacing: 3) {
                ConnectionLinkLine(
                    state: isProbing ? .probing : (node.online ? .active : (node.isExpired() ? .failed : .idle))
                )
                Text(linkCaption)
                    .font(.caption2.monospacedDigit().weight(.medium))
                    .foregroundStyle(node.online ? .secondary : .tertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)

            // Target Node
            VStack(spacing: 5) {
                ZStack(alignment: .bottomTrailing) {
                    NodeIconAvatar(
                        node: node,
                        assignment: iconAssignment,
                        size: 40
                    )
                    NodeStatusDot(
                        status: node.status(),
                        size: 9,
                        ringColor: AppleSurface.cardBackground
                    )
                    .offset(x: 2, y: 2)
                }
                Text(node.displayName)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: 80)
            }

            // Optional Route Forwarding Branch
            if let routeSummary = routeSummaryText {
                let hasPendingOnly = node.approvedRoutes.isEmpty && !node.pendingRoutes.isEmpty
                VStack(spacing: 3) {
                    ConnectionLinkLine(
                        state: hasPendingOnly ? .warning : (node.online ? .active : .idle),
                        dashed: hasPendingOnly
                    )
                    Text(
                        hasPendingOnly
                            ? String(localized: "connection.forwarding.pending", defaultValue: "Pending")
                            : String(localized: "connection.forwarding.active", defaultValue: "Forwarding")
                    )
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(hasPendingOnly ? .orange : .secondary)
                    .lineLimit(1)
                }
                .frame(maxWidth: 66)

                VStack(spacing: 5) {
                    SettingsIconBadge(
                        systemImage: node.isExitNode ? "globe" : "point.3.connected.trianglepath.dotted",
                        tint: hasPendingOnly ? .orange : .teal,
                        size: 36
                    )
                    Text(routeSummary)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: 74)
                }
            }
        }
        .padding(.vertical, 6)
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

// MARK: - Sculpted Apple Setup Mesh Emblem (Welcome Onboarding)

struct MeshEmblemHero: View {
    @Environment(\.colorScheme) private var colorScheme

    private struct Satellite {
        let angleDegrees: Double
        let radiusFactor: CGFloat
        let symbol: String
        let tint: Color
    }

    private let satellites: [Satellite] = [
        Satellite(angleDegrees: -140, radiusFactor: 0.80, symbol: "laptopcomputer", tint: .blue),
        Satellite(angleDegrees: -32, radiusFactor: 0.82, symbol: "iphone", tint: .teal),
        Satellite(angleDegrees: 34, radiusFactor: 0.80, symbol: "wifi.router", tint: .green),
        Satellite(angleDegrees: 146, radiusFactor: 0.80, symbol: "server.rack", tint: .indigo)
    ]

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let maxRadius = min(geo.size.width, geo.size.height) * 0.44

            ZStack {
                // Soft ambient optical glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.pink.opacity(colorScheme == .dark ? 0.24 : 0.12),
                                Color.accentColor.opacity(colorScheme == .dark ? 0.14 : 0.06),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 16,
                            endRadius: maxRadius * 1.15
                        )
                    )
                    .frame(width: maxRadius * 2.2, height: maxRadius * 2.2)
                    .position(center)

                Canvas { ctx, _ in
                    for factor in [0.54, 0.80, 1.0] as [CGFloat] {
                        let r = maxRadius * factor
                        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                        ctx.stroke(
                            Path(ellipseIn: rect),
                            with: .color(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.06)),
                            style: StrokeStyle(lineWidth: 1, dash: factor == 1.0 ? [3, 5] : [])
                        )
                    }

                    for sat in satellites {
                        let pt = position(for: sat, center: center, maxRadius: maxRadius)
                        var path = Path()
                        path.move(to: center)
                        path.addLine(to: pt)
                        ctx.stroke(path, with: .color(sat.tint.opacity(0.28)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    }
                }

                ForEach(Array(satellites.enumerated()), id: \.offset) { _, sat in
                    let pt = position(for: sat, center: center, maxRadius: maxRadius)
                    Image(systemName: sat.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(sat.tint)
                        .frame(width: 38, height: 38)
                        .glassEffect(.regular, in: .circle)
                        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                        .position(pt)
                }

                // Authentic TailMesh AppLogo centerpiece
                Image("AppLogo")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: 78, height: 78)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.35), .white.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.50 : 0.24), radius: 18, y: 8)
                    .position(center)
            }
        }
        .frame(width: 240, height: 240)
    }

    private func position(for sat: Satellite, center: CGPoint, maxRadius: CGFloat) -> CGPoint {
        let rad = sat.angleDegrees * .pi / 180
        let r = maxRadius * sat.radiusFactor
        return CGPoint(x: center.x + cos(rad) * r, y: center.y + sin(rad) * r)
    }
}
