import SwiftUI
import HeadscaleKit

// MARK: - Server Badge Color (Calibrated to Slack Water Marine Palette)

extension ServerBadgeColor {
    var swiftUIColor: Color {
        switch self {
        case .blue: return SlackWater.blue
        case .teal: return SlackWater.curve
        case .green: return SlackWater.healthyGreen
        case .orange: return SlackWater.sunAmber
        case .purple: return SlackWater.windViolet
        case .pink: return SlackWater.lowRed
        }
    }
}

// MARK: - Slack Water Precision Triangle Marker (9pt High ▲ / Low ▼)

struct SlackTriangleMarker: View {
    enum Direction {
        case up
        case down
    }

    let direction: Direction
    let color: Color
    var size: CGFloat = 8.5

    var body: some View {
        TriangleShape(pointingUp: direction == .up)
            .fill(color)
            .frame(width: size, height: size * 0.86)
            .accessibilityHidden(true)
    }
}

private struct TriangleShape: Shape {
    let pointingUp: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if pointingUp {
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Slack Water Red "Now" Marker (White Ring + Red Core)

struct SlackNowDot: View {
    var coreSize: CGFloat = 8
    var ringWidth: CGFloat = 2
    var color: Color = SlackWater.nowRed

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: coreSize, height: coreSize)
            .overlay {
                Circle()
                    .stroke(SlackWater.surface, lineWidth: ringWidth)
            }
            .shadow(color: color.opacity(0.28), radius: 3, y: 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Crisp Static Semantic Status Dot (120Hz List-Safe)

struct NodeStatusDot: View {
    let status: HSNodeStatus
    var size: CGFloat = 8
    var ringColor: Color? = nil

    private var color: Color {
        switch status {
        case .online: return SlackWater.healthyGreen
        case .offline: return SlackWater.tertiary
        case .expired: return SlackWater.nowRed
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

// MARK: - Clean Monochrome Lead Glyph (Replaces Rainbow SettingsIconBadge)

struct SlackRowGlyph: View {
    let systemImage: String
    var color: Color = SlackWater.secondary
    var size: CGFloat = 17
    var frameWidth: CGFloat = 24

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size, weight: .regular))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(color)
            .frame(width: frameWidth, alignment: .center)
            .accessibilityHidden(true)
    }
}

// MARK: - Slack Water Direction / Status Circle (42pt Pale Blue Circle)

struct SlackStatusCircle: View {
    let systemImage: String
    var iconColor: Color = SlackWater.blue
    var fillColor: Color = SlackWater.blueTint
    var size: CGFloat = 42

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(iconColor)
            .frame(width: size, height: size)
            .background(fillColor, in: Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - Restrained Marine Monogram Avatar (Zero Random Rainbow Gradients)

struct UserMonogramAvatar: View {
    let name: String
    var size: CGFloat = 34

    private var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "?" }
        return String(first).uppercased()
    }

    var body: some View {
        Circle()
            .fill(SlackWater.blueTint)
            .frame(width: size, height: size)
            .overlay {
                Text(initial)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(SlackWater.curve)
            }
            .overlay {
                Circle()
                    .strokeBorder(SlackWater.hairline, lineWidth: 0.5)
            }
    }
}

// MARK: - Slack Water Compact Filter Rail & Flat Instrument Chips (7pt Radius)

struct SlackFilterRail<Content: View>: View {
    var spacing: CGFloat = 6
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: spacing) {
                content()
            }
            .padding(.horizontal, 1)
            .padding(.vertical, 2)
        }
    }
}

struct SlackFilterChip: View {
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
                if let dotColor {
                    Circle()
                        .fill(isSelected ? SlackWater.blue : dotColor)
                        .frame(width: 6, height: 6)
                }
                Text(title)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                if let count {
                    Text("\(count)")
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular).monospacedDigit())
                        .foregroundStyle(isSelected ? SlackWater.curve : SlackWater.tertiary)
                        .contentTransition(.numericText())
                }
            }
            .fixedSize()
            .foregroundStyle(isSelected ? SlackWater.curve : SlackWater.secondary)
            .padding(.horizontal, 11)
            .frame(minHeight: 34)
            .background(
                isSelected ? SlackWater.blueTint : SlackWater.surface,
                in: RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous)
                    .strokeBorder(
                        isSelected ? SlackWater.blue.opacity(0.28) : SlackWater.hairline,
                        lineWidth: 0.5
                    )
            }
        }
        .buttonStyle(SlackQuietButtonStyle())
        .animation(AppleMotion.snappy, value: isSelected)
    }
}

// MARK: - Slack Water Segmented Control (9pt Paper Track + White Lifted Thumb)

struct SlackSegmentedControl<Item: Hashable & Identifiable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 3) {
            ForEach(items) { item in
                let active = selection == item
                Button {
                    AppleHaptics.selection()
                    withAnimation(AppleMotion.snappy) {
                        selection = item
                    }
                } label: {
                    Text(title(item))
                        .font(.system(size: 13.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? SlackWater.ink : SlackWater.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 32)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous)
                                    .fill(SlackWater.surface)
                                    .shadow(
                                        color: colorScheme == .dark ? .black.opacity(0.25) : .black.opacity(0.08),
                                        radius: 3,
                                        y: 1
                                    )
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(SlackWater.controlFill, in: RoundedRectangle(cornerRadius: SlackRadius.control, style: .continuous))
    }
}

// MARK: - Slack Water 5pt Data Chip (High Contrast Ink on Mint / Sky / Soft Coral)

enum BadgeTone {
    case neutral
    case accent
    case success
    case warning
    case danger

    var foreground: Color {
        switch self {
        case .neutral: return SlackWater.secondary
        case .accent: return SlackWater.ink
        case .success: return SlackWater.ink
        case .warning: return Color.adaptive(light: 0x7A4B00, dark: 0xFFD080)
        case .danger: return Color.adaptive(light: 0x9E261C, dark: 0xFFAAA2)
        }
    }

    var background: Color {
        switch self {
        case .neutral: return SlackWater.controlFill
        case .accent: return SlackWater.swellChip
        case .success: return SlackWater.windChip
        case .warning: return SlackWater.sunAmber.opacity(0.20)
        case .danger: return SlackWater.lowRed.opacity(0.16)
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
                    .font(.system(size: 10, weight: .semibold))
            }
            Text(text)
                .font(
                    monospaced
                        ? .system(size: 11.5, weight: .medium, design: .monospaced).monospacedDigit()
                        : .system(size: 11.5, weight: .semibold)
                )
                .lineLimit(1)
        }
        .foregroundStyle(tone.foreground)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(tone.background, in: RoundedRectangle(cornerRadius: SlackRadius.chip, style: .continuous))
    }
}

// MARK: - Precision Availability Bar (Flat Marine Wash)

struct MeshAvailabilityBar: View {
    let online: Int
    let total: Int
    var healthy: Bool = true
    var height: CGFloat = 4
    var onDarkSurface: Bool = false

    private var ratio: CGFloat {
        guard total > 0 else { return 0 }
        return min(1.0, max(0.0, CGFloat(online) / CGFloat(total)))
    }

    private var fillColor: Color {
        if !healthy { return SlackWater.nowRed }
        if onDarkSurface { return SlackWater.navyGlyph }
        if ratio >= 0.7 { return SlackWater.blue }
        if ratio >= 0.35 { return SlackWater.sunAmber }
        return SlackWater.lowRed
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(onDarkSurface ? Color.white.opacity(0.16) : SlackWater.controlFill)
                Capsule()
                    .fill(fillColor)
                    .frame(width: ratio > 0 ? max(height, geo.size.width * ratio) : 0)
                    .animation(AppleMotion.smooth, value: ratio)
            }
        }
        .frame(height: height)
    }
}

// MARK: - Signature Edge-to-Edge Slack Water Telemetry Curve (Nodes & Onboarding Cover)

struct MeshTelemetryWaveView: View {
    struct TelemetryPoint: Identifiable {
        let id: String
        let label: String
        let valueMs: Double?
        let isOnline: Bool
    }

    @Environment(\.colorScheme) private var colorScheme

    let points: [TelemetryPoint]
    let onlineCount: Int
    let totalCount: Int
    let averageLatencyMs: Double?
    let healthy: Bool
    let statusCaption: String
    var height: CGFloat = 224
    var axisLabels: [String] = []

    /// Builds normalized 0.18...0.88 curve heights from real node latencies (or live online distribution).
    private var samples: [Double] {
        let measured = points.compactMap(\.valueMs)
        if measured.count >= 2 {
            let minV = max(1, measured.min() ?? 1)
            let maxV = max(minV + 10, measured.max() ?? 100)
            // Higher curve = lower latency / healthier signal; cosine-smoothed across nodes
            return measured.prefix(12).map { ms in
                let norm = 1.0 - min(1.0, max(0.0, (ms - minV) / (maxV - minV)))
                return 0.28 + norm * 0.54
            }
        }
        // When latencies aren't probed yet, reflect real online ratio gently as a calm tide profile
        let base = totalCount > 0 ? (0.34 + 0.40 * Double(onlineCount) / Double(totalCount)) : 0.62
        let amp = healthy ? 0.16 : 0.08
        return [
            max(0.22, base - amp * 0.35),
            min(0.84, base + amp * 0.85),
            max(0.24, base - amp * 0.55),
            min(0.86, base + amp),
            max(0.22, base - amp * 0.85),
            min(0.80, base + amp * 0.40)
        ]
    }

    private var highlightIndex: Int {
        let count = samples.count
        guard count > 2 else { return 0 }
        return max(1, min(count - 2, Int(round(Double(count - 1) * 0.56))))
    }

    private var peakIndex: Int {
        samples.enumerated().max(by: { $0.element < $1.element })?.offset ?? 0
    }

    private var troughIndex: Int {
        samples.enumerated().min(by: { $0.element < $1.element })?.offset ?? 0
    }

    private var peakValueLabel: String? {
        let measured = points.compactMap(\.valueMs)
        if let best = measured.min() {
            return formatMs(best)
        }
        return totalCount > 0 ? "\(onlineCount) \(String(localized: "common.online", defaultValue: "Online"))" : nil
    }

    private var troughValueLabel: String? {
        let measured = points.compactMap(\.valueMs)
        if measured.count >= 2, let worst = measured.max() {
            return formatMs(worst)
        }
        let offline = max(0, totalCount - onlineCount)
        if totalCount > 0 && offline > 0 {
            return "\(offline) \(String(localized: "common.offline", defaultValue: "Offline"))"
        }
        return nil
    }

    private var nowFigureLabel: String {
        if let avg = averageLatencyMs {
            return formatMs(avg)
        }
        if totalCount > 0 {
            return "\(onlineCount)/\(totalCount)"
        }
        return healthy
            ? String(localized: "common.online", defaultValue: "Online")
            : String(localized: "common.offline", defaultValue: "Offline")
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let topPad: CGFloat = 52
            let bottomPad: CGFloat = 68 // reserves room for fill + axis cleanly above 18pt sheet overlap
            let plotH = max(40, h - topPad - bottomPad)
            let pts = interpolatedPoints(width: w, topPad: topPad, plotH: plotH)
            let nowFraction = Double(highlightIndex) / Double(max(1, samples.count - 1))
            let nowIdx = min(pts.count - 1, max(0, Int(round(Double(pts.count - 1) * nowFraction))))
            let nowPt = pts.isEmpty ? CGPoint(x: w * 0.56, y: topPad + plotH * 0.45) : pts[nowIdx]
            let peakPt = samplePoint(at: peakIndex, width: w, topPad: topPad, plotH: plotH)
            let troughPt = samplePoint(at: troughIndex, width: w, topPad: topPad, plotH: plotH)

            ZStack {
                Canvas { ctx, size in
                    guard pts.count >= 2 else { return }

                    // 1. Edge-to-edge pale sea-blue wash fill underneath curve
                    var fillPath = Path()
                    fillPath.move(to: CGPoint(x: 0, y: size.height))
                    fillPath.addLine(to: pts[0])
                    for pt in pts.dropFirst() {
                        fillPath.addLine(to: pt)
                    }
                    fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
                    fillPath.closeSubpath()

                    ctx.fill(
                        fillPath,
                        with: .linearGradient(
                            Gradient(colors: [SlackWater.fillTop, SlackWater.fillBottom]),
                            startPoint: CGPoint(x: 0, y: topPad),
                            endPoint: CGPoint(x: 0, y: size.height)
                        )
                    )

                    // 2. Subtle dashed baseline axis safely above the overlapping sheet
                    let axisY = size.height - 40
                    var axisPath = Path()
                    axisPath.move(to: CGPoint(x: 0, y: axisY))
                    axisPath.addLine(to: CGPoint(x: size.width, y: axisY))
                    ctx.stroke(
                        axisPath,
                        with: .color(SlackWater.curve.opacity(colorScheme == .dark ? 0.30 : 0.22)),
                        style: StrokeStyle(lineWidth: 0.75, dash: [2.5, 4])
                    )

                    // Small axis tick marks
                    let tickCount = max(2, axisLabels.count)
                    for i in 0..<tickCount {
                        let tx = tickCount == 1
                            ? size.width / 2
                            : 18 + (size.width - 36) * CGFloat(i) / CGFloat(tickCount - 1)
                        var tick = Path()
                        tick.move(to: CGPoint(x: tx, y: axisY))
                        tick.addLine(to: CGPoint(x: tx, y: axisY + 5))
                        ctx.stroke(tick, with: .color(SlackWater.curve.opacity(0.32)), lineWidth: 0.75)
                    }

                    // 3. Past / left segment stroke (lighter marine blue)
                    var pastPath = Path()
                    pastPath.move(to: pts[0])
                    for idx in 1...nowIdx {
                        pastPath.addLine(to: pts[idx])
                    }
                    ctx.stroke(
                        pastPath,
                        with: .color(SlackWater.curvePast),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                    )

                    // 4. Active / right segment stroke (deep saturated marine blue)
                    var livePath = Path()
                    livePath.move(to: pts[nowIdx])
                    if nowIdx + 1 < pts.count {
                        for idx in (nowIdx + 1)..<pts.count {
                            livePath.addLine(to: pts[idx])
                        }
                    }
                    ctx.stroke(
                        livePath,
                        with: .color(SlackWater.curve),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                    )

                    // 5. Extreme dots (5pt radius)
                    if peakIndex != highlightIndex {
                        let dotColor = peakIndex < highlightIndex ? SlackWater.curvePast : SlackWater.curve
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: peakPt.x - 4.5, y: peakPt.y - 4.5, width: 9, height: 9)),
                            with: .color(dotColor)
                        )
                    }
                    if troughIndex != highlightIndex && troughIndex != peakIndex {
                        let dotColor = troughIndex < highlightIndex ? SlackWater.curvePast : SlackWater.curve
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: troughPt.x - 4.5, y: troughPt.y - 4.5, width: 9, height: 9)),
                            with: .color(dotColor)
                        )
                    }
                }

                // Peak annotation
                if let peakText = peakValueLabel, peakIndex != highlightIndex {
                    let clampedX = min(max(44, peakPt.x), w - 44)
                    Text(peakText)
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundStyle(SlackWater.ink)
                        .position(x: clampedX, y: max(18, peakPt.y - 18))
                }

                // Trough annotation
                if let troughText = troughValueLabel, troughIndex != highlightIndex, troughIndex != peakIndex {
                    let clampedX = min(max(48, troughPt.x), w - 48)
                    Text(troughText)
                        .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(SlackWater.secondary)
                        .position(x: clampedX, y: min(h - 54, troughPt.y + 18))
                }

                // Single red "now" dot with crisp white ring + live reading & status pill
                SlackNowDot(coreSize: 10, ringWidth: 2.5, color: healthy ? SlackWater.nowRed : SlackWater.lowRed)
                    .position(nowPt)

                Text(nowFigureLabel)
                    .font(.system(size: 13.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(SlackWater.ink)
                    .position(
                        x: max(46, min(w - 46, nowPt.x - 24)),
                        y: max(18, nowPt.y - 20)
                    )

                Text(statusCaption)
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(SlackWater.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        (colorScheme == .dark ? SlackWater.surface.opacity(0.82) : Color.white.opacity(0.68)),
                        in: RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous)
                    )
                    .position(
                        x: max(68, min(w - 68, nowPt.x + 28)),
                        y: min(h - 52, nowPt.y + 24)
                    )

                // Axis Labels (positioned 24pt above bottom edge, clearing the 18pt overlapping sheet)
                if !axisLabels.isEmpty {
                    HStack {
                        ForEach(Array(axisLabels.enumerated()), id: \.offset) { idx, label in
                            if idx > 0 { Spacer(minLength: 4) }
                            Text(label)
                                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(SlackWater.curve.opacity(colorScheme == .dark ? 0.85 : 0.78))
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 14)
                    .position(x: w / 2, y: h - 27)
                }
            }
        }
        .frame(height: height)
    }

    private func samplePoint(at index: Int, width: CGFloat, topPad: CGFloat, plotH: CGFloat) -> CGPoint {
        let count = samples.count
        guard count > 1 else {
            return CGPoint(x: width / 2, y: topPad + plotH * 0.5)
        }
        let clamped = max(0, min(count - 1, index))
        let x = width * CGFloat(clamped) / CGFloat(count - 1)
        let y = topPad + plotH * CGFloat(1.0 - samples[clamped])
        return CGPoint(x: x, y: y)
    }

    /// Cosine-eased interpolation between control samples (matching DESIGN.md curve math).
    private func interpolatedPoints(width: CGFloat, topPad: CGFloat, plotH: CGFloat) -> [CGPoint] {
        let s = samples
        guard s.count >= 2, width > 0 else { return [] }
        let stepsPerSegment = 18
        var out: [CGPoint] = []
        let totalSegments = s.count - 1
        for seg in 0..<totalSegments {
            let y0 = s[seg]
            let y1 = s[seg + 1]
            let segW = width / CGFloat(totalSegments)
            let startX = segW * CGFloat(seg)
            let count = (seg == totalSegments - 1) ? stepsPerSegment : stepsPerSegment - 1
            for step in 0...count {
                let t = Double(step) / Double(stepsPerSegment)
                let eased = (1.0 - cos(t * .pi)) * 0.5
                let val = y0 + (y1 - y0) * eased
                let x = startX + segW * CGFloat(t)
                let y = topPad + plotH * CGFloat(1.0 - val)
                out.append(CGPoint(x: x, y: y))
            }
        }
        return out
    }

    private func formatMs(_ ms: Double) -> String {
        ms < 10 ? String(format: "%.1f ms", ms) : String(format: "%.0f ms", ms)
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

// MARK: - Recessed Monospace Code / Secret Surface Card (9pt Control Radius)

struct CodeSurfaceCard: View {
    let content: String
    var blurred: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: SlackRadius.control, style: .continuous)
        Text(content)
            .font(SlackType.monoCaption)
            .foregroundStyle(SlackWater.ink)
            .textSelection(.enabled)
            .blur(radius: blurred ? 5.5 : 0)
            .opacity(blurred ? 0.72 : 1.0)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SlackWater.controlFill, in: shape)
            .overlay {
                shape.strokeBorder(SlackWater.hairline, lineWidth: 0.5)
            }
            .animation(AppleMotion.snappy, value: blurred)
    }
}

// MARK: - Latency Readout & Bar (Slack Water Precision Telemetry)

struct LatencyBadge: View {
    let online: Bool
    let result: LatencyProbeResult?
    let isProbing: Bool
    var compactPlain: Bool = false

    var body: some View {
        Group {
            if !online {
                Text("—")
                    .font(SlackType.meta.monospacedDigit())
                    .foregroundStyle(SlackWater.tertiary)
            } else if let result {
                switch result {
                case .measured(let ms):
                    let tone: BadgeTone = ms < 45 ? .success : (ms < 120 ? .accent : .danger)
                    let markerColor: Color = ms < 45 ? SlackWater.healthyGreen : (ms < 120 ? SlackWater.highBlue : SlackWater.lowRed)
                    let formatted = ms < 10 ? String(format: "%.1f ms", ms) : String(format: "%.0f ms", ms)
                    if compactPlain {
                        HStack(spacing: 4) {
                            SlackTriangleMarker(direction: ms < 120 ? .up : .down, color: markerColor, size: 7.5)
                            Text(formatted)
                                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                                .foregroundStyle(SlackWater.ink)
                        }
                    } else {
                        BadgePill(text: formatted, tone: tone, monospaced: true)
                    }
                case .timeout:
                    if compactPlain {
                        HStack(spacing: 4) {
                            SlackTriangleMarker(direction: .down, color: SlackWater.lowRed, size: 7.5)
                            Text("common.timeout")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(SlackWater.lowRed)
                        }
                    } else {
                        BadgePill(text: String(localized: "common.timeout", defaultValue: "Timeout"), tone: .danger)
                    }
                }
            } else if isProbing {
                HStack(spacing: 4) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.caption2)
                        .foregroundStyle(SlackWater.blue)
                        .symbolEffect(.pulse.byLayer, isActive: true)
                    if !compactPlain {
                        Text("common.probing")
                            .font(.caption2)
                            .foregroundStyle(SlackWater.secondary)
                    }
                }
            } else {
                Text("—")
                    .font(SlackType.meta.monospacedDigit())
                    .foregroundStyle(SlackWater.tertiary)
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
        if latencyMs < 45 { return SlackWater.healthyGreen }
        if latencyMs < 110 { return SlackWater.blue }
        if latencyMs < 180 { return SlackWater.sunAmber }
        return SlackWater.lowRed
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(SlackWater.controlFill)
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(tint)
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
            .font(.system(size: 16, weight: .regular))
            .foregroundStyle(SlackWater.secondary)
            .frame(width: 22)
    }
}

// MARK: - Copyable Monospace IP Button (5pt Chip Radius) & Animated Copy Button (7pt Radius)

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
            HStack(spacing: 5) {
                Text(text)
                    .font(SlackType.monoCaption)
                    .foregroundStyle(copied ? SlackWater.ink : SlackWater.ink)
                    .lineLimit(1)
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(copied ? SlackWater.healthyGreen : SlackWater.blue)
                    .opacity(copied || isHovered ? 1.0 : 0.78)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                copied
                    ? SlackWater.windChip.opacity(0.65)
                    : (isHovered ? SlackWater.blueTint : SlackWater.controlFill),
                in: RoundedRectangle(cornerRadius: SlackRadius.chip, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SlackRadius.chip, style: .continuous)
                    .strokeBorder(
                        copied ? SlackWater.healthyGreen.opacity(0.4) : SlackWater.hairline,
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

struct AnimatedCopyButton: View {
    let title: String
    var prominent: Bool = false
    let action: () -> Void

    @State private var copied = false

    var body: some View {
        Button { performCopy() } label: {
            HStack(spacing: 5) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 11.5, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text(copied ? String(localized: "common.copied", defaultValue: "Copied") : title)
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .foregroundStyle(
                prominent
                    ? Color.white
                    : (copied ? SlackWater.healthyGreen : SlackWater.curve)
            )
            .padding(.horizontal, 11)
            .frame(minHeight: 30)
            .background(
                prominent
                    ? (copied ? SlackWater.healthyGreen : SlackWater.blue)
                    : (copied ? SlackWater.windChip.opacity(0.55) : SlackWater.blueTint),
                in: RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous)
            )
        }
        .buttonStyle(SlackQuietButtonStyle())
        .animation(AppleMotion.snappy, value: copied)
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

// MARK: - Slack Water Floating Toast Card (Crisp Surface + Hairline + Semantic Dot)

struct ToastBannerView: View {
    @Environment(\.colorScheme) private var colorScheme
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
        case .success: return SlackWater.healthyGreen
        case .error: return SlackWater.nowRed
        case .info: return SlackWater.blue
        }
    }

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .symbolEffect(.bounce, value: toast.id)

            Text(toast.text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(SlackWater.ink)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(SlackWater.surface, in: RoundedRectangle(cornerRadius: SlackRadius.banner, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: SlackRadius.banner, style: .continuous)
                .strokeBorder(SlackWater.cardEdge(for: colorScheme), lineWidth: 0.5)
        }
        .shadow(color: SlackWater.cardShadow(for: colorScheme), radius: 14, y: 6)
        .padding(.horizontal, 16)
    }
}

// MARK: - Relative & Paired Clock Time Display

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

    static func shortClock(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(date: .omitted, time: .shortened)
    }
}
