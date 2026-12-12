import SwiftUI
#if os(iOS)
import UIKit
#endif

// MARK: - Apple HIG Motion Curves & Transitions (120Hz ProMotion Safe)

enum AppleMotion {
    /// Crisp interactive controls (toggles, filter chips, selections)
    static let snappy = Animation.spring(response: 0.30, dampingFraction: 0.84)

    /// Fluid layout transitions (inspector reveal, selection bar, sheets)
    static let smooth = Animation.spring(response: 0.42, dampingFraction: 0.88)

    /// Confirmation feedback (toast banner, unlock feedback)
    static let bouncy = Animation.spring(response: 0.36, dampingFraction: 0.72)
}

// MARK: - Native Haptics (iOS tactile feedback, no-op on macOS)

@MainActor
enum AppleHaptics {
    static func light() {
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        #endif
    }

    static func medium() {
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        #endif
    }

    static func selection() {
        #if os(iOS)
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
        #endif
    }

    static func success() {
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif
    }

    static func warning() {
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
        #endif
    }

    static func error() {
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.error)
        #endif
    }
}

// MARK: - Tactile Apple Card Press ButtonStyle

struct AppleCardButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(AppleMotion.snappy, value: configuration.isPressed)
    }
}

// MARK: - Subtle Horizontal Shake Modifier (Errors / Auth Failure)

struct ShakeEffect: GeometryEffect {
    var amount: CGFloat = 7
    var shakesPerUnit: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(
            CGAffineTransform(
                translationX: amount * sin(animatableData * .pi * shakesPerUnit),
                y: 0
            )
        )
    }
}

// MARK: - Native Zoom Transition Helpers (iOS 26+)

struct ZoomTransitionSourceModifier<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID?
    let cornerRadius: CGFloat?

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        if let namespace {
            if let cornerRadius {
                content.matchedTransitionSource(id: id, in: namespace) { source in
                    source
                        .background(.clear)
                        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                }
            } else {
                content.matchedTransitionSource(id: id, in: namespace)
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

struct ZoomNavigationTransitionModifier<ID: Hashable>: ViewModifier {
    let sourceID: ID
    let namespace: Namespace.ID?

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        if let namespace {
            content.navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            content
        }
        #else
        content
        #endif
    }
}

extension View {
    func zoomTransitionSource<ID: Hashable>(
        id: ID,
        in namespace: Namespace.ID?,
        cornerRadius: CGFloat? = nil
    ) -> some View {
        modifier(ZoomTransitionSourceModifier(id: id, namespace: namespace, cornerRadius: cornerRadius))
    }

    func zoomNavigationTransition<ID: Hashable>(
        sourceID: ID,
        in namespace: Namespace.ID?
    ) -> some View {
        modifier(ZoomNavigationTransitionModifier(sourceID: sourceID, namespace: namespace))
    }
}
