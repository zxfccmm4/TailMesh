import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Authentic Apple iOS 26 / macOS 26 Tahoe Semantic Surface System

enum AppleSurface {
    /// Primary canvas (`#F2F2F7` Light / `#000000` OLED Dark on iOS; system window background on macOS).
    static var groupedBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #elseif os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    /// Plain clean backdrop (`#FFFFFF` Light / `#000000` Dark on iOS).
    static var plainBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemBackground)
        #elseif os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    /// Primary grouped card surface (`#FFFFFF` Light / `#1C1C1E` Dark on iOS).
    static var cardBackground: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
        #elseif os(macOS)
        Color(nsColor: .controlBackgroundColor)
        #endif
    }

    /// Elevated secondary surface (`#F2F2F7` / `#2C2C2E` on iOS).
    static var elevatedBackground: Color {
        #if os(iOS)
        Color(uiColor: .tertiarySystemGroupedBackground)
        #elseif os(macOS)
        Color(nsColor: .underPageBackgroundColor)
        #endif
    }

    /// Subtle control fill for pills, code surfaces, and secondary controls.
    static var subtleFill: Color {
        #if os(iOS)
        Color(uiColor: .tertiarySystemFill)
        #elseif os(macOS)
        Color.primary.opacity(0.06)
        #endif
    }

    static var quaternaryFill: Color {
        #if os(iOS)
        Color(uiColor: .quaternarySystemFill)
        #elseif os(macOS)
        Color.primary.opacity(0.035)
        #endif
    }

    /// Crisp 0.5pt native hairline divider.
    static var separator: Color {
        #if os(iOS)
        Color(uiColor: .separator)
        #elseif os(macOS)
        Color(nsColor: .separatorColor)
        #endif
    }
}

// MARK: - Apple Concentric Corner Geometry

enum AppleRadius {
    #if os(iOS)
    static let card: CGFloat = 22
    static let tile: CGFloat = 18
    static let control: CGFloat = 12
    static let badge: CGFloat = 8
    #else
    static let card: CGFloat = 14
    static let tile: CGFloat = 12
    static let control: CGFloat = 8
    static let badge: CGFloat = 6
    #endif

    static func concentric(outer: CGFloat, inset: CGFloat, minimum: CGFloat = 8) -> CGFloat {
        max(minimum, outer - inset)
    }
}

// MARK: - Pure Apple Grouped Card Surface (Contrast-Driven, Zero Fake Borders)

struct AppleCardModifier: ViewModifier {
    var cornerRadius: CGFloat = AppleRadius.card
    var background: Color = AppleSurface.cardBackground

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(background, in: shape)
            .containerShape(shape)
    }
}

extension View {
    func appleCard(
        cornerRadius: CGFloat = AppleRadius.card,
        background: Color = AppleSurface.cardBackground
    ) -> some View {
        modifier(AppleCardModifier(cornerRadius: cornerRadius, background: background))
    }
}

// MARK: - Apple Native Hairline Divider

struct AppleDivider: View {
    var leadingInset: CGFloat = 16

    var body: some View {
        Rectangle()
            .fill(AppleSurface.separator.opacity(0.45))
            .frame(height: 0.5)
            .padding(.leading, leadingInset)
    }
}
