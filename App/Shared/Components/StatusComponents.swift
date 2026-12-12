import SwiftUI
import HeadscaleKit

// MARK: - Server Badge Color (Apple System Palette)

extension ServerBadgeColor {
    var swiftUIColor: Color {
        switch self {
        case .blue: return .blue
        case .teal: return .teal
        case .green: return .green
        case .orange: return .orange
        case .purple: return .purple
        case .pink: return .pink
        }
    }
}

// MARK: - Crisp Static Semantic Status Dot (120Hz List-Safe)

/// Pure static semantic status indicator. Zero infinite animations, zero cell reuse drift.
struct NodeStatusDot: View {
    let status: HSNodeStatus
    var size: CGFloat = 8
    var ringColor: Color? = nil

    private var color: Color {
        switch status {
        case .online: return .green
        case .offline: return .secondary.opacity(0.45)
        case .expired: return .red
        }
    }

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .overlay {
                if let ringColor {
                    Circle()
                        .stroke(ringColor, lineWidth: 1.75)
                }
            }
            .accessibilityLabel(
                status == .online
                    ? String(localized: "common.online", defaultValue: "Online")
                    : (status == .expired
                        ? String(localized: "common.expired", defaultValue: "Expired")
                        : String(localized: "common.offline", defaultValue: "Offline"))
            )
    }
}

// MARK: - Apple Settings iOS 26 / macOS 26 Rounded-Square Icon Badge

struct SettingsIconBadge: View {
    let systemImage: String
    let tint: Color
    var size: CGFloat = 29

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
        Image(systemName: systemImage)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.14), radius: 1, y: 0.5)
            .frame(width: size, height: size)
            .background {
                shape.fill(tint.gradient)
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.32), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.65
                )
            }
            .shadow(color: tint.opacity(0.20), radius: 4, y: 2)
    }
}

/// Refined Apple Intelligence-inspired iridescent squircle badge for AI Assistant surfaces.
struct AIIconBadge: View {
    var size: CGFloat = 32

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
        Image(systemName: "sparkles")
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background {
                shape.fill(AppleSurface.aiIridescentGradient)
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.42), .white.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
            }
            .shadow(color: Color.purple.opacity(0.28), radius: 6, y: 2)
    }
}

// MARK: - Deterministic Apple Palette User Monogram Avatar

struct UserMonogramAvatar: View {
    let name: String
    var size: CGFloat = 36

    private static let palette: [Color] = [
        .blue, .teal, .indigo, .purple, .pink, .orange, .mint, .cyan
    ]

    private var tint: Color {
        var hash: UInt64 = 5381
        for byte in name.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return Self.palette[Int(hash % UInt64(Self.palette.count))]
    }

    private var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "?" }
        return String(first).uppercased()
    }

    var body: some View {
        Circle()
            .fill(tint.gradient)
            .frame(width: size, height: size)
            .overlay {
                Text(initial)
                    .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .overlay {
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.32), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.7
                    )
            }
            .shadow(color: tint.opacity(0.22), radius: 4, y: 2)
    }
}

// MARK: - iOS 26 / macOS 26 Liquid Glass Filter Rail & Interactive Chip

struct GlassFilterRail<Content: View>: View {
    var spacing: CGFloat = 7
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: spacing) {
                HStack(spacing: spacing) {
                    content()
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 3)
            }
        }
        .scrollClipDisabled()
    }
}

struct AppleFilterChip: View {
    let title: String
    var count: Int? = nil
    var dotColor: Color? = nil
    let isSelected: Bool
    let action: () -> Void

    private var selectedGlassTint: Color {
        dotColor ?? Color.accentColor
    }

    var body: some View {
        Button {
            AppleHaptics.selection()
            action()
        } label: {
            HStack(spacing: 4.5) {
                if let dotColor, !isSelected {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 6, height: 6)
                }
                Text(title)
                    .font(.footnote.weight(isSelected ? .semibold : .medium))
                    .lineLimit(1)
                if let count {
                    Text("\(count)")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(isSelected ? .white.opacity(0.92) : .secondary)
                        .contentTransition(.numericText())
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 1)
                        .background(
                            isSelected ? Color.white.opacity(0.20) : AppleSurface.subtleFill,
                            in: Capsule()
                        )
                }
            }
            .fixedSize()
            .foregroundStyle(isSelected ? .white : .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6.5)
            .glassEffect(
                isSelected
                    ? .regular.tint(selectedGlassTint).interactive()
                    : .regular.interactive(),
                in: .capsule
            )
        }
        .buttonStyle(.plain)
        .animation(AppleMotion.snappy, value: isSelected)
    }
}

// MARK: - Precision Mesh Availability Ring & Capsule Progress Bar

struct MeshAvailabilityRing: View {
    let online: Int
    let total: Int
    var healthy: Bool = true
    var size: CGFloat = 50
    var lineWidth: CGFloat = 5

    private var ratio: Double {
        guard total > 0 else { return healthy ? 1.0 : 0.0 }
        return min(1.0, max(0.0, Double(online) / Double(total)))
    }

    private var ringColor: Color {
        if !healthy { return .red }
        if total == 0 { return .blue }
        if ratio >= 0.7 { return .green }
        if ratio >= 0.35 { return .orange }
        return .red
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(ringColor.opacity(0.16), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: max(ratio > 0 ? 0.04 : 0, ratio))
                .stroke(
                    ringColor.gradient,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(AppleMotion.smooth, value: ratio)

            VStack(spacing: -1) {
                Text("\(online)")
                    .font(.system(size: size * 0.31, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                if total > 0 {
                    Text("/\(total)")
                        .font(.system(size: size * 0.17, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "menubar.online_ratio", defaultValue: "\(online)/\(total) online"))
    }
}

struct MeshAvailabilityBar: View {
    let online: Int
    let total: Int
    var healthy: Bool = true
    var height: CGFloat = 5

    private var ratio: CGFloat {
        guard total > 0 else { return 0 }
        return min(1.0, max(0.0, CGFloat(online) / CGFloat(total)))
    }

    private var tint: Color {
        if !healthy { return .red }
        if ratio >= 0.7 { return .green }
        if ratio >= 0.35 { return .orange }
        return .secondary
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppleSurface.subtleFill)
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: ratio > 0 ? max(height, geo.size.width * ratio) : 0)
                    .animation(AppleMotion.smooth, value: ratio)
            }
        }
        .frame(height: height)
    }
}

// MARK: - Responsive Wrapping Flow Layout for Route & ACL Tag Pills

struct FlowTagLayout: Layout {
    var horizontalSpacing: CGFloat = 6
    var verticalSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxUsedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            maxUsedWidth = max(maxUsedWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(
            width: maxWidth.isFinite ? maxWidth : maxUsedWidth,
            height: currentY + rowHeight
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(size)
            )
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Sculpted Monospace Code / Secret Surface Card

struct CodeSurfaceCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let content: String
    var blurred: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: AppleRadius.control, style: .continuous)
        Text(content)
            .font(.caption.monospaced())
            .foregroundStyle(.primary)
            .textSelection(.enabled)
            .blur(radius: blurred ? 5.5 : 0)
            .opacity(blurred ? 0.72 : 1.0)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape.fill(AppleSurface.subtleFill)
            }
            .overlay {
                shape.strokeBorder(
                    Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06),
                    lineWidth: 0.65
                )
            }
            .animation(AppleMotion.snappy, value: blurred)
    }
}

// MARK: - Native Apple Capsule Badge

enum BadgeTone {
    case neutral
    case accent
    case success
    case warning
    case danger

    var foreground: Color {
        switch self {
        case .neutral: return .secondary
        case .accent: return .accentColor
        case .success: return .green
        case .warning: return .orange
        case .danger: return .red
        }
    }

    var background: Color {
        switch self {
        case .neutral: return AppleSurface.subtleFill
        case .accent: return Color.accentColor.opacity(0.12)
        case .success: return Color.green.opacity(0.13)
        case .warning: return Color.orange.opacity(0.14)
        case .danger: return Color.red.opacity(0.13)
        }
    }

    var stroke: Color {
        switch self {
        case .neutral: return Color.primary.opacity(0.06)
        case .accent: return Color.accentColor.opacity(0.20)
        case .success: return Color.green.opacity(0.22)
        case .warning: return Color.orange.opacity(0.25)
        case .danger: return Color.red.opacity(0.22)
        }
    }
}

struct BadgePill: View {
    let text: String
    var tone: BadgeTone = .neutral
    var icon: String? = nil
    var monospaced: Bool = false

    var body: some View {
        HStack(spacing: 3.5) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .font(monospaced ? .caption2.monospaced().monospacedDigit().weight(.medium) : .caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tone.foreground)
        .padding(.horizontal, 7.5)
        .padding(.vertical, 3)
        .background(tone.background, in: Capsule())
        .overlay(Capsule().strokeBorder(tone.stroke, lineWidth: 0.5))
    }
}

// MARK: - Latency Readout & Bar

struct LatencyBadge: View {
    let online: Bool
    let result: LatencyProbeResult?
    let isProbing: Bool
    var compactPlain: Bool = false

    var body: some View {
        Group {
            if !online {
                Text("—")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.tertiary)
            } else if let result {
                switch result {
                case .measured(let ms):
                    let tone: BadgeTone = ms < 45 ? .success : (ms < 120 ? .accent : .warning)
                    let formatted = ms < 10 ? String(format: "%.1f ms", ms) : String(format: "%.0f ms", ms)
                    if compactPlain {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(tone.foreground)
                                .frame(width: 5.5, height: 5.5)
                            Text(formatted)
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(tone.foreground)
                        }
                    } else {
                        BadgePill(text: formatted, tone: tone, monospaced: true)
                    }
                case .timeout:
                    if compactPlain {
                        Text("common.timeout")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.orange)
                    } else {
                        BadgePill(text: String(localized: "common.timeout", defaultValue: "Timeout"), tone: .warning)
                    }
                }
            } else if isProbing {
                HStack(spacing: 4) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.caption2)
                        .foregroundStyle(Color.accentColor)
                        .symbolEffect(.pulse.byLayer, isActive: true)
                    if !compactPlain {
                        Text("common.probing")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Text("—")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

struct LatencyQualityBar: View {
    let latencyMs: Double
    var maxScaleMs: Double = 220

    private var ratio: CGFloat {
        CGFloat(min(1.0, max(0.08, latencyMs / maxScaleMs)))
    }

    private var tint: Color {
        if latencyMs < 45 { return .green }
        if latencyMs < 110 { return .blue }
        if latencyMs < 180 { return .orange }
        return .red
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppleSurface.subtleFill)
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: max(8, geo.size.width * ratio))
            }
        }
        .frame(height: 5.5)
    }
}

// MARK: - Native SF Symbol OS Icon

struct OSPlatformIcon: View {
    let os: String?
    let distro: String?

    private var symbolName: String {
        let lowerDistro = (distro ?? "").lowercased()
        if lowerDistro.contains("openwrt") || lowerDistro.contains("istore") {
            return "wifi.router"
        }
        switch (os ?? "").lowercased() {
        case "ios": return "iphone"
        case "ipados": return "ipad"
        case "macos": return "laptopcomputer"
        case "tvos": return "appletv"
        case "windows": return "desktopcomputer"
        case "android": return "smartphone"
        case "linux": return "server.rack"
        default: return "network"
        }
    }

    var body: some View {
        Image(systemName: symbolName)
            .font(.body)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.secondary)
            .frame(width: 24)
    }
}

// MARK: - Copyable Monospace IP Button & Animated Copy Confirmation

struct CopyableIPButton: View {
    let text: String
    let onCopy: () -> Void

    @State private var copied = false
    @State private var isHovered = false

    var body: some View {
        Button {
            AppleHaptics.light()
            onCopy()
            triggerCopiedFeedback()
        } label: {
            HStack(spacing: 4.5) {
                Text(text)
                    .font(.footnote.monospaced().monospacedDigit())
                    .foregroundStyle(copied ? .green : .primary)
                    .lineLimit(1)
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(copied ? .green : .secondary)
                    .opacity(copied || isHovered ? 1.0 : 0.72)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, 8.5)
            .padding(.vertical, 4)
            .background(
                copied
                    ? Color.green.opacity(0.13)
                    : (isHovered ? Color.accentColor.opacity(0.10) : AppleSurface.subtleFill),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    copied ? Color.green.opacity(0.30) : Color.primary.opacity(0.06),
                    lineWidth: 0.5
                )
            )
            .animation(AppleMotion.snappy, value: copied)
            .animation(AppleMotion.snappy, value: isHovered)
        }
        .buttonStyle(.plain)
        #if os(macOS)
        .onHover { isHovered = $0 }
        #endif
        .help(String(localized: "common.click_to_copy", defaultValue: "Click to copy \(text)"))
    }

    private func triggerCopiedFeedback() {
        copied = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.4))
            copied = false
        }
    }
}

/// Reusable animated copy button (morphs from copy icon to green checkmark on tap).
struct AnimatedCopyButton: View {
    let title: String
    var prominent: Bool = false
    let action: () -> Void

    @State private var copied = false

    var body: some View {
        Group {
            if prominent {
                Button { performCopy() } label: { labelView }
                    .buttonStyle(.glassProminent)
            } else {
                Button { performCopy() } label: { labelView }
                    .buttonStyle(.glass)
            }
        }
        .controlSize(.small)
        .tint(copied ? .green : nil)
        .animation(AppleMotion.snappy, value: copied)
    }

    private var labelView: some View {
        Label(
            copied ? String(localized: "common.copied", defaultValue: "Copied") : title,
            systemImage: copied ? "checkmark" : "doc.on.doc"
        )
        .contentTransition(.symbolEffect(.replace))
    }

    private func performCopy() {
        AppleHaptics.light()
        action()
        copied = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}

// MARK: - Native OS 26 Liquid Glass Toast Capsule

struct ToastBannerView: View {
    let toast: ToastMessage

    private var icon: String {
        switch toast.kind {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
        }
    }

    private var tint: Color {
        switch toast.kind {
        case .success: return .green
        case .error: return .red
        case .info: return .accentColor
        }
    }

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .symbolEffect(.bounce, value: toast.id)
                .frame(width: 24, height: 24)
                .background(tint.opacity(0.14), in: Circle())

            Text(toast.text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(2)
        }
        .padding(.leading, 10)
        .padding(.trailing, 16)
        .padding(.vertical, 9)
        .glassEffect(.regular.tint(tint.opacity(0.08)), in: .capsule)
        .shadow(color: .black.opacity(0.10), radius: 14, y: 6)
        .padding(.horizontal, 16)
    }
}

// MARK: - Relative Time Formatter

enum TimeDisplay {
    static func relative(_ date: Date?) -> String {
        guard let date else { return "—" }
        let seconds = max(0, Int(Date().timeIntervalSince(date)))
        if seconds < 60 {
            return String(localized: "time.just_now", defaultValue: "Just now")
        }
        if seconds < 3600 {
            let minutes = seconds / 60
            return String(localized: "time.minutes_ago", defaultValue: "\(minutes) minutes ago")
        }
        if seconds < 86400 {
            let hours = seconds / 3600
            return String(localized: "time.hours_ago", defaultValue: "\(hours) hours ago")
        }
        if seconds < 2_592_000 {
            let days = seconds / 86400
            return String(localized: "time.days_ago", defaultValue: "\(days) days ago")
        }
        let months = seconds / 2_592_000
        return String(localized: "time.months_ago", defaultValue: "\(months) months ago")
    }

    static func absolute(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}
