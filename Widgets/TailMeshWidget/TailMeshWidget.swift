import HeadscaleKit
import SwiftUI
import WidgetKit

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

// MARK: - Widget Definition (Authentic iOS 26 / macOS 26 Adaptive WidgetKit)

struct TailMeshStatusWidget: Widget {
    let kind: String = "TailMeshStatusWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TailMeshTimelineProvider()) { entry in
            TailMeshWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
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

    // MARK: Small

    private var smallView: some View {
        let s = entry.summary
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(s.healthy ? Color.green : Color.red)
                    .frame(width: 7, height: 7)
                    .widgetAccentable()
                Text(s.serverName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Image(systemName: "network")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .widgetAccentable()
            }

            Spacer(minLength: 2)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(s.onlineNodes)")
                        .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)
                    Text("/ \(s.totalNodes)")
                        .font(.system(size: 15, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Text("widget.online_nodes")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            availabilityBar(online: s.onlineNodes, total: s.totalNodes, healthy: s.healthy)

            HStack(spacing: 6) {
                if s.pendingRoutes > 0 {
                    Label(
                        String(localized: "widget.pending_routes_compact", defaultValue: "\(s.pendingRoutes) pending"),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.orange)
                    .widgetAccentable()
                    .lineLimit(1)
                } else {
                    Label(
                        String(localized: "widget.exit_nodes_compact", defaultValue: "\(s.exitNodes) exit"),
                        systemImage: "globe"
                    )
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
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
                        .fill(s.healthy ? Color.green : Color.red)
                        .frame(width: 7, height: 7)
                        .widgetAccentable()
                    Text(s.serverName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(s.onlineNodes)")
                        .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)
                    Text("/ \(s.totalNodes)")
                        .font(.system(size: 15, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                availabilityBar(online: s.onlineNodes, total: s.totalNodes, healthy: s.healthy)

                Text(String(localized: "widget.online_and_exit", defaultValue: "Online · \(s.exitNodes) exit"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Spacer(minLength: 2)

                if s.pendingRoutes > 0 {
                    Label(
                        String(localized: "widget.pending_routes_count", defaultValue: "\(s.pendingRoutes) pending routes"),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.orange)
                    .widgetAccentable()
                } else {
                    Text(s.updatedAt, style: .time)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: 138, maxHeight: .infinity, alignment: .leading)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("widget.online_devices")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)

                if s.topOnlineNodes.isEmpty {
                    Spacer()
                    Text("widget.no_online_nodes")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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

    // MARK: Large

    private var largeView: some View {
        let s = entry.summary
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "network")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(s.healthy ? Color.accentColor : Color.red, in: Circle())
                        .widgetAccentable()

                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.serverName)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text(s.serverHost)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if let version = s.version {
                    Text(version)
                        .font(.caption2.monospaced().weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.quaternary, in: Capsule())
                }
            }

            HStack(spacing: 8) {
                miniStat(String(localized: "widget.stat.online", defaultValue: "Online"), value: "\(s.onlineNodes)", tint: .green)
                miniStat(String(localized: "widget.stat.total", defaultValue: "Total"), value: "\(s.totalNodes)", tint: .primary)
                miniStat(String(localized: "widget.stat.exit", defaultValue: "Exit"), value: "\(s.exitNodes)", tint: .blue)
                miniStat(String(localized: "widget.stat.pending_routes", defaultValue: "Pending"), value: "\(s.pendingRoutes)", tint: s.pendingRoutes > 0 ? .orange : .secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 7) {
                Text("widget.online_nodes")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)

                if s.topOnlineNodes.isEmpty {
                    Text("widget.no_online_nodes_currently")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                } else {
                    ForEach(s.topOnlineNodes.prefix(5)) { node in
                        widgetNodeRow(node)
                    }
                }
            }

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
            .font(.caption2)
            .foregroundStyle(.tertiary)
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
                .font(.system(.headline, design: .rounded).monospacedDigit())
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

    private func availabilityBar(online: Int, total: Int, healthy: Bool) -> some View {
        let ratio = total > 0 ? min(1.0, max(0.0, CGFloat(online) / CGFloat(total))) : 0
        let tint: Color = !healthy ? .red : (ratio >= 0.7 ? .green : (ratio >= 0.35 ? .orange : .secondary))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.quaternary)
                Capsule()
                    .fill(tint)
                    .frame(width: ratio > 0 ? max(5, geo.size.width * ratio) : 0)
                    .widgetAccentable()
            }
        }
        .frame(height: 5)
    }

    private func widgetNodeRow(_ node: WidgetNodeDigest) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color.green)
                .frame(width: 6, height: 6)
                .widgetAccentable()
            Text(node.name)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
            if node.isExitNode {
                Image(systemName: "globe")
                    .font(.caption2)
                    .foregroundStyle(Color.accentColor)
                    .widgetAccentable()
            }
            Spacer(minLength: 4)
            if let ip = node.ipv4 {
                Text(ip)
                    .font(.caption2.monospaced().monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private func miniStat(_ label: String, value: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(tint)
                .widgetAccentable()
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
