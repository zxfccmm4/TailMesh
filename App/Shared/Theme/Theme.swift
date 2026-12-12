import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Apple iOS 26 / macOS 26 Tahoe Semantic Surface & Depth System

enum AppleSurface {
    static var groupedBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #elseif os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    static var cardBackground: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
        #elseif os(macOS)
        Color(nsColor: .controlBackgroundColor)
        #endif
    }

    static var elevatedBackground: Color {
        #if os(iOS)
        Color(uiColor: .tertiarySystemGroupedBackground)
        #elseif os(macOS)
        Color(nsColor: .underPageBackgroundColor)
        #endif
    }

    static var subtleFill: Color {
        #if os(iOS)
        Color(uiColor: .tertiarySystemFill)
        #elseif os(macOS)
        Color.primary.opacity(0.055)
        #endif
    }

    static var quaternaryFill: Color {
        #if os(iOS)
        Color(uiColor: .quaternarySystemFill)
        #elseif os(macOS)
        Color.primary.opacity(0.035)
        #endif
    }

    static var separator: Color {
        #if os(iOS)
        Color(uiColor: .separator)
        #elseif os(macOS)
        Color(nsColor: .separatorColor)
        #endif
    }

    /// Subtle top-lit specular border gradient for elevated surfaces (crisp in Dark Mode, whisper-thin in Light Mode).
    static func specularRim(for colorScheme: ColorScheme, tint: Color? = nil) -> LinearGradient {
        if let tint {
            return LinearGradient(
                colors: [
                    tint.opacity(colorScheme == .dark ? 0.36 : 0.24),
                    tint.opacity(colorScheme == .dark ? 0.12 : 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [
                Color.white.opacity(colorScheme == .dark ? 0.14 : 0.72),
                Color.primary.opacity(colorScheme == .dark ? 0.04 : 0.055)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Subtle ambient drop shadow calibrated for Light and Dark modes.
    static func ambientShadowColor(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.black.opacity(0.32) : Color.black.opacity(0.045)
    }

    /// Soft Apple Intelligence-inspired iridescent gradient for AI Assistant accents.
    static var aiIridescentGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.35, green: 0.45, blue: 0.98),
                Color(red: 0.66, green: 0.36, blue: 0.96),
                Color(red: 0.94, green: 0.38, blue: 0.62)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Concentric Corner Radii (iOS 26 / macOS 26 Geometry)

enum AppleRadius {
    #if os(iOS)
    static let hero: CGFloat = 26
    static let card: CGFloat = 22
    static let nested: CGFloat = 14
    static let control: CGFloat = 12
    #else
    static let hero: CGFloat = 18
    static let card: CGFloat = 16
    static let nested: CGFloat = 10
    static let control: CGFloat = 9
    #endif

    /// Computes exact concentric inner radius for a nested container (`max(minimum, outer - inset)`).
    static func concentric(outer: CGFloat, inset: CGFloat, minimum: CGFloat = 8) -> CGFloat {
        max(minimum, outer - inset)
    }
}

// MARK: - Sculpted Card Surface Modifier (Adaptive Hairline Rim + Soft Depth)

struct TailMeshCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    var cornerRadius: CGFloat = AppleRadius.card
    var tint: Color? = nil
    var elevated: Bool = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(AppleSurface.cardBackground)
                    if let tint {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    tint.opacity(colorScheme == .dark ? 0.14 : 0.08),
                                    tint.opacity(colorScheme == .dark ? 0.04 : 0.02)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                }
            }
            .overlay {
                shape.strokeBorder(
                    AppleSurface.specularRim(for: colorScheme, tint: tint),
                    lineWidth: colorScheme == .dark ? 0.75 : 0.65
                )
            }
            .shadow(
                color: AppleSurface.ambientShadowColor(for: colorScheme),
                radius: elevated ? 16 : 8,
                y: elevated ? 6 : 3
            )
            .containerShape(shape)
    }
}

extension View {
    func tailMeshCard(
        cornerRadius: CGFloat = AppleRadius.card,
        tint: Color? = nil,
        elevated: Bool = false
    ) -> some View {
        modifier(TailMeshCardModifier(cornerRadius: cornerRadius, tint: tint, elevated: elevated))
    }
}
