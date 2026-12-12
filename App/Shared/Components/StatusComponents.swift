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
                        .stroke(ringColor, lineWidth: 1.5)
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

// MARK: - Apple Settings Rounded-Square Icon Badge

struct SettingsIconBadge: View {
    let systemImage: String
    let tint: Color
    var size: CGFloat = 29

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                tint.gradient,
                in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            )
    }
}

// MARK: - Apple Home / Mail Style Compact Filter Chip

struct AppleFilterChip: View {
    let title: String
    var count: Int? = nil
    var dotColor: Color? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            AppleHaptics.selection()
            action()
        } label: {
            HStack(spacing: 5) {
                if let dotColor, !isSelected {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 6, height: 6)
                }
                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                    .lineLimit(1)
                if let count {
                    Text("\(count)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(isSelected ? .white.opacity(0.85) : .secondary)
                        .contentTransition(.numericText())
                }
            }
            .foregroundStyle(isSelected ? .white : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(AppleSurface.cardBackground),
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
        .animation(AppleMotion.snappy, value: isSelected)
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
        .padding(.horizontal, 7)
        .padding(.vertical, 2.5)
        .background(tone.background, in: Capsule())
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
                        Text(formatted)
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(tone.foreground)
                    } else {
                        BadgePill(text: formatted, tone: tone, monospaced: true)
                    }
                case .timeout:
                    if compactPlain {
                        Text("common.timeout")
                            .font(.caption)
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
        .frame(height: 5)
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

    var body: some View {
        Button {
            AppleHaptics.light()
            onCopy()
            triggerCopiedFeedback()
        } label: {
            HStack(spacing: 4) {
                Text(text)
                    .font(.footnote.monospaced().monospacedDigit())
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(copied ? .green : .secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                copied ? Color.green.opacity(0.12) : AppleSurface.subtleFill,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .animation(AppleMotion.snappy, value: copied)
        }
        .buttonStyle(.plain)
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
                    .buttonStyle(.borderedProminent)
            } else {
                Button { performCopy() } label: { labelView }
                    .buttonStyle(.bordered)
            }
        }
        .controlSize(.small)
        .tint(copied ? .green : nil)
        .animation(AppleMotion.snappy, value: copied)
    }

    private var labelView: some View {
        Label(copied ? String(localized: "common.copied", defaultValue: "Copied") : title, systemImage: copied ? "checkmark" : "doc.on.doc")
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
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .symbolEffect(.bounce, value: toast.id)
            Text(toast.text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .capsule)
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
