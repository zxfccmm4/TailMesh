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

// MARK: - Widget Definition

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
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(s.healthy ? Color.green : Color.red)
                    .frame(width: 8, height: 8)
                    .widgetAccentable()
                Text(s.serverName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 2)
                Image(systemName: "network")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.blue)
                    .widgetAccentable()
            }

            Spacer(minLength: 2)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(s.onlineNodes)")
                        .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)
                    Text("/ \(s.totalNodes)")
                        .font(.subheadline.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                onlineProgressBar(online: s.onlineNodes, total: s.totalNodes)

                Text("widget.online_nodes")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 2)

            HStack(spacing: 6) {
                if s.pendingRoutes > 0 {
                    Label(
                        String(localized: "widget.pending_routes_compact", defaultValue: "\(s.pendingRoutes) pending"),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                } else {
                    Label(
                        String(localized: "widget.exit_nodes_compact", defaultValue: "\(s.exitNodes) exit"),
                        systemImage: "globe"
                    )
                        .font(.caption2)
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
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(s.healthy ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text(s.serverName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(s.onlineNodes)")
                        .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                    Text("/ \(s.totalNodes)")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                onlineProgressBar(online: s.onlineNodes, total: s.totalNodes)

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
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(s.healthy ? Color.blue.gradient : Color.red.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.serverName)
                            .font(.headline)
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
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }
            }

            HStack(spacing: 8) {
                miniStat(String(localized: "widget.stat.online", defaultValue: "Online"), value: "\(s.onlineNodes)", tint: .green)
                miniStat(String(localized: "widget.stat.total", defaultValue: "Total"), value: "\(s.totalNodes)", tint: .blue)
                miniStat(String(localized: "widget.stat.exit", defaultValue: "Exit"), value: "\(s.exitNodes)", tint: .teal)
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
                    ForEach(s.topOnlineNodes.prefix(6)) { node in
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

    private func onlineProgressBar(online: Int, total: Int) -> some View {
        let ratio = total > 0 ? CGFloat(online) / CGFloat(total) : 0
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.09))
                Capsule()
                    .fill(Color.green.gradient)
                    .frame(width: max(ratio > 0 ? 6 : 0, geo.size.width * min(1, ratio)))
                    .widgetAccentable()
            }
        }
        .frame(height: 5.5)
    }

    private func widgetNodeRow(_ node: WidgetNodeDigest) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color.green)
                .frame(width: 6, height: 6)
                .widgetAccentable()
            Text(node.name)
                .font(.caption.weight(.medium))
                .lineLimit(1)
            if node.isExitNode {
                Image(systemName: "globe")
                    .font(.caption2)
                    .foregroundStyle(.blue)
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
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
                .widgetAccentable()
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.09), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.18), lineWidth: 0.6))
    }
}
