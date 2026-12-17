import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Dynamic Hex Color Primitive (Swift 6 Strict-Concurrency Safe)

extension Color {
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

    static func hex(_ value: UInt32, opacity: Double = 1.0) -> Color {
        Color(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

// MARK: - Slack Water Color System (Exact DESIGN.md Tokens · Adaptive Light & Dark)

enum SlackWater {
    // Surfaces & Canvas
    static let canvas = Color.adaptive(light: 0xF4F4F1, dark: 0x0B1118)
    static let sheet = Color.adaptive(light: 0xFAFAF8, dark: 0x111A24)
    static let surface = Color.adaptive(light: 0xFFFFFF, dark: 0x16202B)
    static let tabBar = Color.adaptive(light: 0xF8F8F5, dark: 0x0F1720)
    static let controlFill = Color.adaptive(light: 0xECECE8, dark: 0x1D2A38)
    static let bannerFill = Color.adaptive(light: 0xEAF1F8, dark: 0x15293D)

    // Neutrals & Ink
    static let ink = Color.adaptive(light: 0x0E0F11, dark: 0xF2F4F6)
    static let text = Color.adaptive(light: 0x2A2C30, dark: 0xD9DEE3)
    static let secondary = Color.adaptive(light: 0x74777D, dark: 0x8D97A2)
    static let tertiary = Color.adaptive(light: 0xA9ACB1, dark: 0x5D6772)
    static let hairline = Color.adaptive(light: 0xE2E2DE, dark: 0x25313D)

    // Interactive Blue
    static let blue = Color.adaptive(light: 0x2C86E0, dark: 0x4A9DF0)
    static let blueTint = Color.adaptive(light: 0xDCE9F5, dark: 0x18324D)

    // Marine Water Curve & Wash
    static let curve = Color.adaptive(light: 0x1D4FA6, dark: 0x6FA8F5)
    static let curvePast = Color.adaptive(light: 0x7098D4, dark: 0x3D5F8F)
    static let fillTop = Color.adaptive(light: 0xA8CDEA, dark: 0x1C4A77)
    static let fillBottom = Color.adaptive(light: 0xCFE3F2, dark: 0x12304F)

    // Signature Deep Navy Conditions Panel (always deep marine navy)
    static let navy = Color.hex(0x0D3B63)
    static let navyDeep = Color.hex(0x092C4C)
    static let navyGlyph = Color.hex(0x7CC4F4)
    static let navySubtext = Color.white.opacity(0.66)
    static let navyHairline = Color.white.opacity(0.14)

    // Semantic Accents
    static let nowRed = Color.adaptive(light: 0xE4493B, dark: 0xF05A4C)
    static let lowRed = Color.adaptive(light: 0xD9584C, dark: 0xE8695D)
    static let highBlue = Color.adaptive(light: 0x5C8FD6, dark: 0x7AA9EA)
    static let windViolet = Color.adaptive(light: 0x5A2E96, dark: 0xB79BEA)
    static let windChip = Color.adaptive(light: 0x8FDDB2, dark: 0x2F7A56)
    static let swellChip = Color.adaptive(light: 0xBDE3F8, dark: 0x1F5878)
    static let sunAmber = Color.adaptive(light: 0xD98B16, dark: 0xF4A72A)
    static let healthyGreen = Color.adaptive(light: 0x238A55, dark: 0x4BD08A)

    // Card Edge & Shadow Helpers
    static func cardEdge(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05)
    }

    static func cardShadow(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.black.opacity(0.28) : Color.black.opacity(0.07)
    }

    static func sheetUpwardShadow(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.black.opacity(0.32) : Color.hex(0x1D4FA6, opacity: 0.11)
    }

    static var waterWashGradient: LinearGradient {
        LinearGradient(
            colors: [fillTop, fillBottom],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var navyPanelGradient: LinearGradient {
        LinearGradient(
            colors: [navy, navyDeep],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Slack Water Radii & Spacing Scale

enum SlackRadius {
    static let chip: CGFloat = 5
    static let button: CGFloat = 7
    static let control: CGFloat = 9
    static let mapButton: CGFloat = 11
    static let banner: CGFloat = 16
    static let card: CGFloat = 18
    static let sheet: CGFloat = 26
}

enum SlackSpacing {
    static let screenMargin: CGFloat = 16
    static let cardPadding: CGFloat = 16
    static let cardGap: CGFloat = 16
    static let rowHeight: CGFloat = 44
}

// MARK: - Slack Water Typography (Single-Family SF Pro + SF Mono Strictly for Technical Identifiers)

enum SlackType {
    static let figure = Font.system(size: 56, weight: .medium, design: .default).monospacedDigit()
    static let metric = Font.system(size: 36, weight: .regular, design: .default).monospacedDigit()
    static let section = Font.system(size: 21, weight: .semibold, design: .default)
    static let cardTitle = Font.system(size: 19, weight: .semibold, design: .default)
    static let primaryRow = Font.system(size: 16, weight: .semibold, design: .default)
    static let row = Font.system(size: 16, weight: .regular, design: .default)
    static let cell = Font.system(size: 14.5, weight: .medium, design: .default)
    static let meta = Font.system(size: 13.5, weight: .regular, design: .default)
    static let button = Font.system(size: 13, weight: .bold, design: .default)
    static let unit = Font.system(size: 11.5, weight: .medium, design: .default)
    static let micro = Font.system(size: 11, weight: .semibold, design: .default)

    static let monoRow = Font.system(size: 14.5, weight: .medium, design: .monospaced).monospacedDigit()
    static let monoCaption = Font.system(size: 12.5, weight: .regular, design: .monospaced).monospacedDigit()
    static let monoMicro = Font.system(size: 11, weight: .medium, design: .monospaced).monospacedDigit()
}

// MARK: - Slack Water Surface Modifiers

struct SlackCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = SlackRadius.card

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(SlackWater.surface, in: shape)
            .overlay {
                shape.strokeBorder(SlackWater.cardEdge(for: colorScheme), lineWidth: 0.5)
            }
            .shadow(color: SlackWater.cardShadow(for: colorScheme), radius: 10, x: 0, y: 3)
            .containerShape(shape)
    }
}

struct SlackBannerModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var fill: Color = SlackWater.bannerFill
    var cornerRadius: CGFloat = SlackRadius.banner

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(fill, in: shape)
            .overlay {
                shape.strokeBorder(SlackWater.cardEdge(for: colorScheme), lineWidth: 0.5)
            }
            .containerShape(shape)
    }
}

struct SlackNavySlabModifier: ViewModifier {
    var cornerRadius: CGFloat = SlackRadius.card

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(SlackWater.navyPanelGradient, in: shape)
            .overlay {
                shape.strokeBorder(Color.white.opacity(0.10), lineWidth: 0.5)
            }
            .shadow(color: Color.hex(0x092C4C, opacity: 0.24), radius: 14, x: 0, y: 6)
            .containerShape(shape)
    }
}

extension View {
    func slackCard(cornerRadius: CGFloat = SlackRadius.card) -> some View {
        modifier(SlackCardModifier(cornerRadius: cornerRadius))
    }

    func slackBanner(fill: Color = SlackWater.bannerFill, cornerRadius: CGFloat = SlackRadius.banner) -> some View {
        modifier(SlackBannerModifier(fill: fill, cornerRadius: cornerRadius))
    }

    func slackNavySlab(cornerRadius: CGFloat = SlackRadius.card) -> some View {
        modifier(SlackNavySlabModifier(cornerRadius: cornerRadius))
    }

    func slackCanvasBackground() -> some View {
        self.background(SlackWater.canvas.ignoresSafeArea())
    }
}

// MARK: - Slack Water Hairline Dividers

struct SlackHairline: View {
    var leadingInset: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(SlackWater.hairline)
            .frame(height: 0.5)
            .padding(.leading, leadingInset)
    }
}

struct SlackVerticalRule: View {
    var height: CGFloat = 16
    var color: Color = SlackWater.hairline

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(width: 0.5, height: height)
    }
}

// MARK: - Slack Water Button Styles (7pt Radius, Crisp 85% Press Dim, Zero Scale Jitter)

struct SlackPrimaryButtonStyle: ButtonStyle {
    var tint: Color = SlackWater.blue
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? SlackType.button : .system(size: 15, weight: .semibold))
            .tracking(compact ? 0.35 : 0)
            .foregroundStyle(Color.white)
            .padding(.horizontal, compact ? 14 : 18)
            .frame(minHeight: compact ? 34 : 44)
            .background(tint, in: RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SlackSecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? SlackType.button : .system(size: 14.5, weight: .semibold))
            .foregroundStyle(SlackWater.curve)
            .padding(.horizontal, compact ? 12 : 16)
            .frame(minHeight: compact ? 34 : 40)
            .background(SlackWater.blueTint, in: RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SlackQuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1.0)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }
}

// MARK: - Compatibility Aliases (Cleanly Backed by SlackWater)

enum AppleSurface {
    static var groupedBackground: Color { SlackWater.canvas }
    static var cardBackground: Color { SlackWater.surface }
    static var elevatedBackground: Color { SlackWater.sheet }
    static var subtleFill: Color { SlackWater.controlFill }
    static var quaternaryFill: Color { SlackWater.controlFill.opacity(0.6) }
    static var separator: Color { SlackWater.hairline }
}

enum AppleRadius {
    static let hero: CGFloat = SlackRadius.card
    static let card: CGFloat = SlackRadius.card
    static let nested: CGFloat = SlackRadius.control
    static let control: CGFloat = SlackRadius.control

    static func concentric(outer: CGFloat, inset: CGFloat, minimum: CGFloat = 8) -> CGFloat {
        max(minimum, outer - inset)
    }
}
