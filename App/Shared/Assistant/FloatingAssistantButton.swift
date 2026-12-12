import AssistantKit
import SwiftUI

// MARK: - Minimalist Sculpted Four-Point Star (Pure Monochrome)

private struct SculptedFourPointStar: Shape {
    var innerRatio: CGFloat = 0.22

    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width / 2
        let ry = rect.height / 2
        let ix = rx * innerRatio
        let iy = ry * innerRatio

        var path = Path()
        path.move(to: CGPoint(x: cx, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: cy), control: CGPoint(x: cx + ix, y: cy - iy))
        path.addQuadCurve(to: CGPoint(x: cx, y: rect.maxY), control: CGPoint(x: cx + ix, y: cy + iy))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: cy), control: CGPoint(x: cx - ix, y: cy + iy))
        path.addQuadCurve(to: CGPoint(x: cx, y: rect.minY), control: CGPoint(x: cx - ix, y: cy - iy))
        path.closeSubpath()
        return path
    }
}

// MARK: - Adaptive Morphing Clear Liquid Glass AI Button (Scheme D: ✦ AI ↔ 40pt ✦)

enum FloatingAssistantTransitionID: Hashable {
    case button
}

/// Pure Apple iOS 26 / macOS 26 colorless Liquid Glass floating AI button.
/// Displays as a compact `✦ AI` capsule at rest and smoothly morphs into a 40pt pure circle `✦`
/// while dragging, scrolling down (in sync with iOS 26 TabBar minimization), or tucked against an edge.
struct FloatingAssistantOverlay: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let assistant: AssistantManager
    let isVisible: Bool
    let isScrollMinimized: Bool
    let topClearance: CGFloat
    let bottomClearance: CGFloat
    var zoomNamespace: Namespace.ID? = nil
    let onTap: () -> Void

    @AppStorage("tailmesh.ai.fab.snapped_trailing.v1") private var snappedTrailing = true
    @AppStorage("tailmesh.ai.fab.vertical_ratio.v1") private var verticalRatio = 1.0
    @AppStorage("tailmesh.ai.fab.edge_tucked.v1") private var isEdgeTucked = false

    @State private var dragTranslation: CGSize = .zero
    @State private var isDragging = false
    @State private var isHovering = false
    @State private var streamingPulse = false

    private var collapsedDiameter: CGFloat {
        #if os(iOS)
        40
        #else
        38
        #endif
    }

    private var expandedWidth: CGFloat {
        #if os(iOS)
        70
        #else
        64
        #endif
    }

    private var isDebugForcedCompact: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("--ai-fab-compact")
        #else
        false
        #endif
    }

    private var isCompact: Bool {
        isDragging || isScrollMinimized || isEdgeTucked || isDebugForcedCompact
    }

    private var activeWidth: CGFloat {
        isCompact ? collapsedDiameter : expandedWidth
    }

    private var activeEdgeMargin: CGFloat {
        if isEdgeTucked || isScrollMinimized || isDebugForcedCompact {
            return 14
        }
        return 20
    }

    private var isStreaming: Bool {
        assistant.activeSession.isStreaming
    }

    private var hasBackgroundActivity: Bool {
        assistant.backgroundActivityCount > 0
    }

    var body: some View {
        GeometryReader { proxy in
            let safeSize = proxy.size
            if isVisible && safeSize.width > 0 && safeSize.height > 0 {
                let halfW = activeWidth / 2
                let halfH = collapsedDiameter / 2
                let minX = activeEdgeMargin + halfW
                let maxX = max(minX, safeSize.width - activeEdgeMargin - halfW)
                let minY = topClearance + halfH
                let maxY = max(minY, safeSize.height - bottomClearance - halfH)

                let clampedRatio = min(max(verticalRatio, 0), 1)
                let restingX = snappedTrailing ? maxX : minX
                let restingY = minY + (maxY - minY) * clampedRatio

                let currentX = min(max(restingX + dragTranslation.width, minX - 10), maxX + 10)
                let currentY = min(max(restingY + dragTranslation.height, minY), maxY)

                morphingGlassButton
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 10, coordinateSpace: .named("floating-ai-canvas"))
                            .onChanged { value in
                                if !isDragging {
                                    withAnimation(reduceMotion ? nil : AppleMotion.snappy) {
                                        isDragging = true
                                    }
                                    AppleHaptics.selection()
                                }
                                dragTranslation = value.translation
                            }
                            .onEnded { value in
                                let predictedX = restingX + value.predictedEndTranslation.width
                                let targetY = min(max(restingY + value.translation.height, minY), maxY)
                                let spanY = max(1, maxY - minY)
                                let newRatio = Double((targetY - minY) / spanY)
                                let snapRight = predictedX >= safeSize.width / 2

                                // Outward flick/push past current edge tucks into compact 40pt orb;
                                // inward pull or crossing to the opposite edge unfolds back to ✦ AI capsule.
                                var nextTucked = isEdgeTucked
                                if snapRight == snappedTrailing {
                                    let outwardDelta = snapRight ? value.translation.width : -value.translation.width
                                    if outwardDelta > 18 {
                                        nextTucked = true
                                    } else if outwardDelta < -18 {
                                        nextTucked = false
                                    }
                                } else {
                                    nextTucked = false
                                }

                                withAnimation(reduceMotion ? nil : AppleMotion.bouncy) {
                                    snappedTrailing = snapRight
                                    verticalRatio = min(max(newRatio, 0), 1)
                                    isEdgeTucked = nextTucked
                                    dragTranslation = .zero
                                    isDragging = false
                                }
                                AppleHaptics.light()
                            }
                    )
                    .offset(x: currentX - halfW, y: currentY - halfH)
                    .animation(reduceMotion ? nil : AppleMotion.snappy, value: isCompact)
                    .transition(.scale(scale: 0.78).combined(with: .opacity))
            }
        }
        .coordinateSpace(name: "floating-ai-canvas")
        .animation(reduceMotion ? nil : AppleMotion.snappy, value: isVisible)
        .onAppear { updateStreamingPulse() }
        .onChange(of: isStreaming) { _, _ in updateStreamingPulse() }
    }

    private var inkColor: Color {
        colorScheme == .dark ? Color.white : Color.black
    }

    private var morphingGlassButton: some View {
        Button {
            guard !isDragging else { return }
            AppleHaptics.light()
            onTap()
        } label: {
            HStack(spacing: isCompact ? 0 : 5) {
                SculptedFourPointStar(innerRatio: 0.22)
                    .fill(inkColor)
                    .frame(
                        width: isCompact ? 17 : 14,
                        height: isCompact ? 17 : 14
                    )
                    .scaleEffect(isStreaming && !reduceMotion && streamingPulse ? 0.84 : 1.0)

                if !isCompact {
                    Text("AI")
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .tracking(-0.2)
                        .foregroundStyle(inkColor)
                        .lineLimit(1)
                        .fixedSize()
                        .transition(.opacity.combined(with: .scale(scale: 0.82)))
                }

                if !isCompact && (isStreaming || hasBackgroundActivity) {
                    Circle()
                        .fill(isStreaming ? Color.accentColor : Color.orange)
                        .frame(width: 6, height: 6)
                        .opacity(isStreaming && streamingPulse ? 0.45 : 1.0)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: activeWidth, height: collapsedDiameter)
            .contentShape(Capsule())
            .glassEffect(.regular.interactive(), in: .capsule)
            .overlay(alignment: .topTrailing) {
                if isCompact && (isStreaming || hasBackgroundActivity) {
                    Circle()
                        .fill(isStreaming ? Color.accentColor : Color.orange)
                        .frame(width: 8, height: 8)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    colorScheme == .dark ? Color.black.opacity(0.65) : Color.white.opacity(0.95),
                                    lineWidth: 1.5
                                )
                        )
                        .opacity(isStreaming && streamingPulse ? 0.55 : 1.0)
                        .offset(x: -1, y: 1)
                }
            }
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.40 : 0.09),
                radius: isDragging ? 14 : 8,
                x: 0,
                y: isDragging ? 6 : 3
            )
            .scaleEffect(isDragging ? 1.06 : (isHovering ? 1.04 : 1.0))
            .animation(reduceMotion ? nil : AppleMotion.snappy, value: isDragging)
            .animation(reduceMotion ? nil : AppleMotion.snappy, value: isHovering)
        }
        .buttonStyle(.plain)
        #if os(macOS)
        .onHover { hovering in
            isHovering = hovering
        }
        .help("assistant.fab.help")
        #endif
        .accessibilityLabel("assistant.fab.accessibility_label")
        .accessibilityHint("assistant.fab.accessibility_hint")
        .zoomTransitionSource(
            id: FloatingAssistantTransitionID.button,
            in: zoomNamespace,
            cornerRadius: collapsedDiameter / 2
        )
    }

    private func updateStreamingPulse() {
        guard isStreaming && !reduceMotion else {
            streamingPulse = false
            return
        }
        withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
            streamingPulse = true
        }
    }
}

// MARK: - Scroll-Aware Morph Tracker (Syncs with iOS 26 TabBar Minimization)

#if os(iOS)
private struct FloatingAIScrollCompactModifier: ViewModifier {
    let store: AppStore
    @State private var lastAnchorOffsetY: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top
            } action: { _, offsetY in
                if offsetY <= 12 {
                    if store.isFloatingAICompact {
                        store.isFloatingAICompact = false
                    }
                    lastAnchorOffsetY = offsetY
                    return
                }

                let delta = offsetY - lastAnchorOffsetY
                if delta > 20, offsetY > 36 {
                    if !store.isFloatingAICompact {
                        store.isFloatingAICompact = true
                    }
                    lastAnchorOffsetY = offsetY
                } else if delta < -20 {
                    if store.isFloatingAICompact {
                        store.isFloatingAICompact = false
                    }
                    lastAnchorOffsetY = offsetY
                }
            }
            .onDisappear {
                store.isFloatingAICompact = false
            }
    }
}
#endif

extension View {
    @ViewBuilder
    func trackFloatingAICompactOnScroll(store: AppStore) -> some View {
        #if os(iOS)
        modifier(FloatingAIScrollCompactModifier(store: store))
        #else
        self
        #endif
    }
}
