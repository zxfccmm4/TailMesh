import SwiftUI
import HeadscaleKit

// MARK: - Single-Point GPU-Native Control Plane Live Indicator

struct ControlPlaneLiveDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let color: Color
    var isActive: Bool = true
    var size: CGFloat = 8

    var body: some View {
        ZStack {
            if isActive {
                Circle()
                    .fill(color.opacity(0.20))
                    .frame(width: size * 1.85, height: size * 1.85)
            }
            Image(systemName: "circle.fill")
                .font(.system(size: size))
                .foregroundStyle(color)
                .symbolEffect(.breathe.plain, options: .repeating, isActive: isActive && !reduceMotion)
        }
        .frame(width: size * 1.85, height: size * 1.85)
        .accessibilityHidden(true)
    }
}

// MARK: - Native Indeterminate Activity Strip

struct InlineActivityBar: View {
    var tint: Color = .accentColor

    var body: some View {
        ProgressView()
            .progressViewStyle(.linear)
            .tint(tint)
            .controlSize(.mini)
    }
}

// MARK: - Clean Apple Connection Link Line (AirPort Utility Inspired)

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

                path.stroke(
                    tint.opacity(state == .active ? 0.78 : 0.48),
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

// MARK: - Server Connection Handshake Visual (ServerEditorSheet)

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
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .symbolEffect(.pulse, isActive: active)
                .frame(width: 44, height: 44)
                .background(tint.opacity(0.12), in: Circle())

            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: 92)
        }
    }
}

// MARK: - Single-Node Connection Path Diagram (NodeDetailInspector)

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
            VStack(spacing: 5) {
                AppleSymbolCircle(systemImage: "network", tint: .blue, size: 38)
                Text(serverName)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                    .frame(maxWidth: 84)
            }

            VStack(spacing: 3) {
                ConnectionLinkLine(
                    state: isProbing ? .probing : (node.online ? .active : (node.isExpired() ? .failed : .idle))
                )
                Text(linkCaption)
                    .font(.caption2.monospacedDigit().weight(.medium))
                    .foregroundStyle(node.online ? .primary : .tertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)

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
                    .minimumScaleFactor(0.82)
                    .frame(maxWidth: 88)
            }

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
                .frame(maxWidth: 64)

                VStack(spacing: 5) {
                    AppleSymbolCircle(
                        systemImage: node.isExitNode ? "globe" : "point.3.connected.trianglepath.dotted",
                        tint: hasPendingOnly ? .orange : .teal,
                        size: 38
                    )
                    Text(routeSummary)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .frame(maxWidth: 84)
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
