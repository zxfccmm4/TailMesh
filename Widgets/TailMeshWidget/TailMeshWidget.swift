import HeadscaleKit
import SwiftUI
import WidgetKit
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Slack Water Widget Palette (Exact DESIGN.md Tokens)

private enum WidgetSlack {
    static func adaptive(light: UInt32, dark: UInt32, opacity: Double = 1.0) -> Color {
        #if os(iOS)
        return Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: opacity
            )
        })
        #elseif os(macOS)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: opacity
            )
        })
        #endif
    }

    static let canvas = adaptive(light: 0xF4F4F1, dark: 0x0B1118)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x16202B)
    static let ink = adaptive(light: 0x0E0F11, dark: 0xF2F4F6)
    static let secondary = adaptive(light: 0x74777D, dark: 0x8D97A2)
    static let tertiary = adaptive(light: 0xA9ACB1, dark: 0x5D6772)
    static let hairline = adaptive(light: 0xE2E2DE, dark: 0x25313D)
    static let blue = adaptive(light: 0x2C86E0, dark: 0x4A9DF0)
    static let curve = adaptive(light: 0x1D4FA6, dark: 0x6FA8F5)
    static let fillTop = adaptive(light: 0xA8CDEA, dark: 0x1C4A77)
    static let fillBottom = adaptive(light: 0xCFE3F2, dark: 0x12304F)
    static let nowRed = adaptive(light: 0xE4493B, dark: 0xF05A4C)
    static let healthyGreen = adaptive(light: 0x238A55, dark: 0x4BD08A)
    static let sunAmber = adaptive(light: 0xD98B16, dark: 0xF4A72A)
    static let navyTop = Color(red: 13 / 255, green: 59 / 255, blue: 99 / 255)
    static let navyBottom = Color(red: 9 / 255, green: 44 / 255, blue: 76 / 255)
    static let navyGlyph = Color(red: 124 / 255, green: 196 / 255, blue: 244 / 255)
}

// MARK: - Timeline Entry & Provider

struct TailMeshWidgetEntry: TimelineEntry {
    let date: Date
    let summary: TailMeshWidgetSummary
    let isPlaceholder: Bool
}

struct TailMeshTimelineProvider: TimelineProvider {
    private let summaryStore = WidgetSummaryStore()

    func placeholder(in context: Context) -> TailMeshWidgetEntry {
        TailMeshWidgetEntry(date: Date(), summary: .placeholder, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (TailMeshWidgetEntry) -> Void) {
        if let saved = summaryStore.load() {
            completion(TailMeshWidgetEntry(date: Date(), summary: saved, isPlaceholder: false))
        } else {
            completion(TailMeshWidgetEntry(date: Date(), summary: .placeholder, isPlaceholder: true))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TailMeshWidgetEntry>) -> Void) {
        let now = Date()
        let entry: TailMeshWidgetEntry
        if let saved = summaryStore.load() {
            entry = TailMeshWidgetEntry(date: now, summary: saved, isPlaceholder: false)
        } else {
            entry = TailMeshWidgetEntry(date: now, summary: .placeholder, isPlaceholder: true)
        }
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

// MARK: - Widget Definition

struct TailMeshStatusWidget: Widget {
    let kind: String = "TailMeshStatusWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TailMeshTimelineProvider()) { entry in
            TailMeshWidgetEntryView(entry: entry)
                .containerBackground(WidgetSlack.canvas, for: .widget)
        }
        .configurationDisplayName("widget.display_name")
        .description("widget.description")
        .supportedFamilies(supportedFamilies)
    }

    private var supportedFamilies: [WidgetFamily] {
        #if os(iOS)
        return [.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular]
        #else
        return [.systemSmall, .systemMedium, .systemLarge]
        #endif
    }
}

@main
struct TailMeshWidgetBundle: WidgetBundle {
    var body: some Widget {
        TailMeshStatusWidget()
    }
}

// MARK: - Views

private struct TailMeshWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TailMeshWidgetEntry

    private var deepLinkURL: URL? {
        let target = entry.summary.pendingRoutes > 0 ? "routes" : "nodes"
        return URL(string: "\(TailMeshSharedIdentifiers.urlScheme)://\(target)")
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            case .systemLarge:
                largeView
            #if os(iOS)
            case .accessoryCircular:
                accessoryCircularView
            case .accessoryRectangular:
                accessoryRectangularView
            #endif
            default:
                smallView
            }
        }
        .widgetURL(deepLinkURL)
    }

    // MARK: Small (Slack Water Paper + Giant Neutral Figure + Mini Tide Wave)

    private var smallView: some View {
        let s = entry.summary
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(s.healthy ? WidgetSlack.healthyGreen : WidgetSlack.nowRed)
                    .frame(width: 7, height: 7)
                    .widgetAccentable()
                Text(s.serverName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WidgetSlack.ink)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Image(systemName: "network")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WidgetSlack.blue)
                    .widgetAccentable()
            }

            Spacer(minLength: 2)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(s.onlineNodes)")
                        .font(.system(size: 36, weight: .medium).monospacedDigit())
                        .tracking(-1)
                        .foregroundStyle(WidgetSlack.ink)
                    Text("/ \(s.totalNodes)")
                        .font(.system(size: 15, weight: .regular).monospacedDigit())
                        .foregroundStyle(WidgetSlack.secondary)
                }

                Text("widget.online_nodes")
                    .font(.system(size: 11))
                    .foregroundStyle(WidgetSlack.secondary)
            }

            miniWaveAccent(ratio: s.totalNodes > 0 ? Double(s.onlineNodes) / Double(s.totalNodes) : 0.7)
                .frame(height: 24)

            HStack(spacing: 6) {
                if s.pendingRoutes > 0 {
                    Label(
                        String(localized: "widget.pending_routes_compact", defaultValue: "\(s.pendingRoutes) pending"),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WidgetSlack.sunAmber)
                    .lineLimit(1)
                } else {
                    Label(
                        String(localized: "widget.exit_nodes_compact", defaultValue: "\(s.exitNodes) exit"),
                        systemImage: "globe"
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WidgetSlack.secondary)
                    .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: Medium

    private var mediumView: some View {
        let s = entry.summary
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(s.healthy ? WidgetSlack.healthyGreen : WidgetSlack.nowRed)
                        .frame(width: 7, height: 7)
                    Text(s.serverName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(WidgetSlack.ink)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(s.onlineNodes)")
                        .font(.system(size: 34, weight: .medium).monospacedDigit())
                        .tracking(-1)
                        .foregroundStyle(WidgetSlack.ink)
                    Text("/ \(s.totalNodes)")
                        .font(.system(size: 15, weight: .regular).monospacedDigit())
                        .foregroundStyle(WidgetSlack.secondary)
                }

                miniWaveAccent(ratio: s.totalNodes > 0 ? Double(s.onlineNodes) / Double(s.totalNodes) : 0.7)
                    .frame(height: 22)

                Text(String(localized: "widget.online_and_exit", defaultValue: "Online · \(s.exitNodes) exit"))
                    .font(.system(size: 11))
                    .foregroundStyle(WidgetSlack.secondary)

                Spacer(minLength: 2)

                if s.pendingRoutes > 0 {
                    Label(
                        String(localized: "widget.pending_routes_count", defaultValue: "\(s.pendingRoutes) pending routes"),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WidgetSlack.sunAmber)
                } else {
                    Text(s.updatedAt, style: .time)
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(WidgetSlack.tertiary)
                }
            }
            .frame(maxWidth: 138, maxHeight: .infinity, alignment: .leading)

            Rectangle()
                .fill(WidgetSlack.hairline)
                .frame(width: 0.5)

            VStack(alignment: .leading, spacing: 6) {
                Text("widget.online_devices")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WidgetSlack.secondary)

                if s.topOnlineNodes.isEmpty {
                    Spacer()
                    Text("widget.no_online_nodes")
                        .font(.caption)
                        .foregroundStyle(WidgetSlack.secondary)
                    Spacer()
                } else {
                    ForEach(s.topOnlineNodes.prefix(3)) { node in
                        widgetNodeRow(node)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    // MARK: Large (Navy Header Slab + 4-Part Hairline Strip + Crisp White Table)

    private var largeView: some View {
        let s = entry.summary
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(s.healthy ? WidgetSlack.navyGlyph : WidgetSlack.nowRed)
                        .frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.serverName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(s.serverHost)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.66))
                            .lineLimit(1)
                    }
                }
                Spacer()
                if let version = s.version {
                    Text(version)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(WidgetSlack.navyGlyph)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                LinearGradient(colors: [WidgetSlack.navyTop, WidgetSlack.navyBottom], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
            )

            // 4-Part Hairline Strip
            HStack(spacing: 0) {
                miniStat(String(localized: "widget.stat.online", defaultValue: "Online"), value: "\(s.onlineNodes)", tint: WidgetSlack.healthyGreen)
                Rectangle().fill(WidgetSlack.hairline).frame(width: 0.5, height: 26)
                miniStat(String(localized: "widget.stat.total", defaultValue: "Total"), value: "\(s.totalNodes)", tint: WidgetSlack.ink)
                Rectangle().fill(WidgetSlack.hairline).frame(width: 0.5, height: 26)
                miniStat(String(localized: "widget.stat.exit", defaultValue: "Exit"), value: "\(s.exitNodes)", tint: WidgetSlack.blue)
                Rectangle().fill(WidgetSlack.hairline).frame(width: 0.5, height: 26)
                miniStat(String(localized: "widget.stat.pending_routes", defaultValue: "Pending"), value: "\(s.pendingRoutes)", tint: s.pendingRoutes > 0 ? WidgetSlack.nowRed : WidgetSlack.secondary)
            }
            .padding(.vertical, 6)
            .background(WidgetSlack.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(WidgetSlack.hairline, lineWidth: 0.5)
            )

            VStack(alignment: .leading, spacing: 6) {
                Text("widget.online_nodes")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WidgetSlack.secondary)

                if s.topOnlineNodes.isEmpty {
                    Text("widget.no_online_nodes_currently")
                        .font(.caption)
                        .foregroundStyle(WidgetSlack.secondary)
                        .padding(.vertical, 12)
                } else {
                    ForEach(s.topOnlineNodes.prefix(5)) { node in
                        widgetNodeRow(node)
                    }
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WidgetSlack.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(WidgetSlack.hairline, lineWidth: 0.5)
            )

            Spacer(minLength: 0)

            HStack {
                Text(
                    entry.isPlaceholder
                        ? String(localized: "widget.placeholder_hint", defaultValue: "Open TailMesh to sync live data")
                        : String(localized: "widget.control_plane", defaultValue: "TailMesh Control Plane")
                )
                Spacer()
                Text(
                    String(
                        localized: "widget.updated_at",
                        defaultValue: "Updated \(s.updatedAt.formatted(date: .omitted, time: .shortened))"
                    )
                )
            }
            .font(.system(size: 10))
            .foregroundStyle(WidgetSlack.tertiary)
        }
    }

    // MARK: iOS Lock Screen Accessories

    #if os(iOS)
    private var accessoryCircularView: some View {
        let s = entry.summary
        let total = max(1, s.totalNodes)
        return Gauge(value: Double(s.onlineNodes), in: 0...Double(total)) {
            Image(systemName: "network")
        } currentValueLabel: {
            Text("\(s.onlineNodes)")
                .font(.system(.headline).monospacedDigit())
        }
        .gaugeStyle(.accessoryCircular)
    }

    private var accessoryRectangularView: some View {
        let s = entry.summary
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "network")
                Text(s.serverName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            Text(String(localized: "widget.lockscreen.nodes_online", defaultValue: "\(s.onlineNodes)/\(s.totalNodes) nodes online"))
                .font(.caption2.monospacedDigit())
            Text(
                s.pendingRoutes > 0
                    ? String(localized: "widget.pending_routes_count", defaultValue: "\(s.pendingRoutes) pending routes")
                    : String(localized: "widget.lockscreen.exit_nodes", defaultValue: "\(s.exitNodes) exit nodes")
            )
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    #endif

    // MARK: Components

    private func miniWaveAccent(ratio: Double) -> some View {
        let clamped = min(1.0, max(0.15, ratio))
        return Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let pts: [CGPoint] = (0...24).map { i in
                let t = Double(i) / 24.0
                let wave = 0.5 + 0.34 * sin(t * .pi * 2.2 - 0.6) * clamped
                return CGPoint(x: w * CGFloat(t), y: h * CGFloat(1.0 - wave))
            }
            var fill = Path()
            fill.move(to: CGPoint(x: 0, y: h))
            for pt in pts { fill.addLine(to: pt) }
            fill.addLine(to: CGPoint(x: w, y: h))
            fill.closeSubpath()
            ctx.fill(
                fill,
                with: .linearGradient(
                    Gradient(colors: [WidgetSlack.fillTop, WidgetSlack.fillBottom]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: h)
                )
            )
            var stroke = Path()
            stroke.move(to: pts[0])
            for pt in pts.dropFirst() { stroke.addLine(to: pt) }
            ctx.stroke(stroke, with: .color(WidgetSlack.curve), style: StrokeStyle(lineWidth: 2, lineCap: .round))

            let nowPt = pts[14]
            ctx.fill(Path(ellipseIn: CGRect(x: nowPt.x - 4, y: nowPt.y - 4, width: 8, height: 8)), with: .color(WidgetSlack.canvas))
            ctx.fill(Path(ellipseIn: CGRect(x: nowPt.x - 2.6, y: nowPt.y - 2.6, width: 5.2, height: 5.2)), with: .color(WidgetSlack.nowRed))
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func widgetNodeRow(_ node: WidgetNodeDigest) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(WidgetSlack.healthyGreen)
                .frame(width: 6, height: 6)
                .widgetAccentable()
            Text(node.name)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WidgetSlack.ink)
                .lineLimit(1)
            if node.isExitNode {
                Image(systemName: "globe")
                    .font(.system(size: 10))
                    .foregroundStyle(WidgetSlack.blue)
            }
            Spacer(minLength: 4)
            if let ip = node.ipv4 {
                Text(ip)
                    .font(.system(size: 11, design: .monospaced).monospacedDigit())
                    .foregroundStyle(WidgetSlack.secondary)
                    .lineLimit(1)
            }
        }
    }

    private func miniStat(_ label: String, value: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .semibold).monospacedDigit())
                .foregroundStyle(tint)
                .widgetAccentable()
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(WidgetSlack.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
