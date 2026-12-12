import SwiftUI
import HeadscaleKit

// MARK: - Built-in Vector & Hardware Preset Icon Renderer

struct BuiltInNodeIconBadge: View {
    let icon: BuiltInNodeIcon
    var size: CGFloat = 34
    var circular: Bool = false

    private var cornerRadius: CGFloat {
        circular ? size / 2 : max(7, size * 0.27)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    private var brandTint: Color {
        switch icon {
        case .windows, .windowsLaptop, .windowsServer:
            return Color(red: 0.0, green: 0.47, blue: 0.84)
        case .ubuntu:
            return Color(red: 0.91, green: 0.33, blue: 0.13)
        case .debian:
            return Color(red: 0.84, green: 0.04, blue: 0.33)
        case .alpine:
            return Color(red: 0.05, green: 0.44, blue: 0.66)
        case .arch:
            return Color(red: 0.09, green: 0.58, blue: 0.82)
        case .fedoraRedhat:
            return Color(red: 0.23, green: 0.42, blue: 0.84)
        case .linux:
            return Color.primary
        case .android, .androidPhone, .androidTablet, .androidFold, .androidTV:
            return Color(red: 0.18, green: 0.76, blue: 0.45)
        case .docker:
            return Color(red: 0.09, green: 0.56, blue: 0.92)
        case .raspberryPi:
            return Color(red: 0.78, green: 0.07, blue: 0.31)
        default:
            return icon.defaultTint.swiftUIColor
        }
    }

    private var backgroundFill: Color {
        switch icon {
        case .linux:
            return AppleSurface.subtleFill
        default:
            return brandTint.opacity(0.14)
        }
    }

    var body: some View {
        ZStack {
            shape.fill(backgroundFill)

            glyphContent
                .frame(width: size * 0.58, height: size * 0.58)
        }
        .frame(width: size, height: size)
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        brandTint.opacity(0.24),
                        brandTint.opacity(0.06)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.65
            )
        }
        .clipShape(shape)
    }

    @ViewBuilder
    private var glyphContent: some View {
        switch icon {
        // MARK: Custom Brand Vector Marks
        case .windows:
            Windows11VectorGlyph(tint: brandTint)

        case .windowsLaptop:
            ZStack(alignment: .center) {
                Image(systemName: "laptopcomputer")
                    .font(.system(size: size * 0.50, weight: .regular))
                    .foregroundStyle(brandTint)
                Windows11VectorGlyph(tint: brandTint)
                    .frame(width: size * 0.18, height: size * 0.18)
                    .offset(y: -size * 0.035)
            }

        case .windowsServer:
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "server.rack")
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(brandTint)
                Windows11VectorGlyph(tint: brandTint)
                    .frame(width: size * 0.22, height: size * 0.22)
                    .padding(1.5)
                    .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
                    .offset(x: size * 0.08, y: size * 0.08)
            }

        case .android:
            AndroidRobotVectorGlyph(tint: brandTint)

        case .androidPhone:
            ZStack(alignment: .center) {
                Image(systemName: "smartphone")
                    .font(.system(size: size * 0.50, weight: .medium))
                    .foregroundStyle(brandTint)
                AndroidRobotVectorGlyph(tint: brandTint)
                    .frame(width: size * 0.20, height: size * 0.20)
            }

        case .androidTablet:
            ZStack(alignment: .center) {
                Image(systemName: "ipad.landscape")
                    .font(.system(size: size * 0.48, weight: .medium))
                    .foregroundStyle(brandTint)
                AndroidRobotVectorGlyph(tint: brandTint)
                    .frame(width: size * 0.20, height: size * 0.20)
            }

        case .androidFold:
            Image(systemName: "book.pages")
                .font(.system(size: size * 0.46, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(brandTint)

        case .androidTV:
            ZStack(alignment: .center) {
                Image(systemName: "tv")
                    .font(.system(size: size * 0.48, weight: .medium))
                    .foregroundStyle(brandTint)
                AndroidRobotVectorGlyph(tint: brandTint)
                    .frame(width: size * 0.18, height: size * 0.18)
                    .offset(y: -size * 0.03)
            }

        case .linux:
            LinuxTuxVectorGlyph()

        case .ubuntu:
            UbuntuVectorGlyph(tint: brandTint)

        case .debian:
            DebianVectorGlyph(tint: brandTint)

        case .alpine:
            AlpineVectorGlyph(tint: brandTint)

        case .arch:
            ArchVectorGlyph(tint: brandTint)

        case .fedoraRedhat:
            FedoraVectorGlyph(tint: brandTint)

        case .tailnet:
            TailnetMeshVectorGlyph(tint: brandTint)

        // MARK: Apple Hardware & Infrastructure SF Symbols
        default:
            Image(systemName: icon.fallbackSFSymbol)
                .font(.system(size: size * 0.48, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(brandTint)
        }
    }
}

// MARK: - Windows 11 4-Pane Vector Glyph

private struct Windows11VectorGlyph: View {
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            let gap = max(1.2, s * 0.10)
            let tile = (s - gap) / 2
            let r = max(1.0, s * 0.08)

            VStack(spacing: gap) {
                HStack(spacing: gap) {
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(tint)
                        .frame(width: tile, height: tile)
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(tint.opacity(0.86))
                        .frame(width: tile, height: tile)
                }
                HStack(spacing: gap) {
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(tint.opacity(0.86))
                        .frame(width: tile, height: tile)
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(tint.opacity(0.72))
                        .frame(width: tile, height: tile)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

// MARK: - Android Robot Head Vector Glyph

private struct AndroidRobotVectorGlyph: View {
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let cx = w * 0.5
            let domeBottom = h * 0.84
            let domeRadius = w * 0.40

            // Antennae
            var leftAnt = Path()
            leftAnt.move(to: CGPoint(x: cx - domeRadius * 0.42, y: domeBottom - domeRadius * 0.82))
            leftAnt.addLine(to: CGPoint(x: cx - domeRadius * 0.72, y: h * 0.14))

            var rightAnt = Path()
            rightAnt.move(to: CGPoint(x: cx + domeRadius * 0.42, y: domeBottom - domeRadius * 0.82))
            rightAnt.addLine(to: CGPoint(x: cx + domeRadius * 0.72, y: h * 0.14))

            let antStroke = StrokeStyle(lineWidth: max(1.3, w * 0.085), lineCap: .round)
            ctx.stroke(leftAnt, with: .color(tint), style: antStroke)
            ctx.stroke(rightAnt, with: .color(tint), style: antStroke)

            // Semicircle head dome
            var dome = Path()
            dome.addArc(
                center: CGPoint(x: cx, y: domeBottom),
                radius: domeRadius,
                startAngle: .degrees(180),
                endAngle: .degrees(0),
                clockwise: false
            )
            dome.closeSubpath()
            ctx.fill(dome, with: .color(tint))

            // Clean eyes
            let eyeR = max(1.1, w * 0.068)
            let eyeY = domeBottom - domeRadius * 0.38
            let eyeOffset = domeRadius * 0.42
            for dx in [-eyeOffset, eyeOffset] {
                let rect = CGRect(x: cx + dx - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(.white))
            }
        }
    }
}

// MARK: - Minimalist Linux Tux Penguin Glyph

private struct LinuxTuxVectorGlyph: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let cx = w * 0.5

            // Body & head silhouette
            let bodyRect = CGRect(x: w * 0.20, y: h * 0.24, width: w * 0.60, height: h * 0.66)
            ctx.fill(Path(ellipseIn: bodyRect), with: .color(Color.primary.opacity(0.84)))

            let headRect = CGRect(x: w * 0.27, y: h * 0.08, width: w * 0.46, height: h * 0.42)
            ctx.fill(Path(ellipseIn: headRect), with: .color(Color.primary.opacity(0.88)))

            // White belly
            let bellyRect = CGRect(x: w * 0.30, y: h * 0.40, width: w * 0.40, height: h * 0.44)
            ctx.fill(Path(ellipseIn: bellyRect), with: .color(.white.opacity(0.95)))

            // Eyes
            let eyeR = max(1.1, w * 0.065)
            let eyeY = h * 0.23
            for dx in [-w * 0.085, w * 0.085] {
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx + dx - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2)),
                    with: .color(.white)
                )
            }

            // Amber beak
            var beak = Path()
            beak.move(to: CGPoint(x: cx - w * 0.11, y: h * 0.30))
            beak.addLine(to: CGPoint(x: cx + w * 0.11, y: h * 0.30))
            beak.addLine(to: CGPoint(x: cx, y: h * 0.41))
            beak.closeSubpath()
            ctx.fill(beak, with: .color(Color.orange))

            // Amber feet
            let footW = w * 0.22
            let footH = h * 0.11
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx - w * 0.26, y: h * 0.84, width: footW, height: footH)),
                with: .color(Color.orange)
            )
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx + w * 0.04, y: h * 0.84, width: footW, height: footH)),
                with: .color(Color.orange)
            )
        }
    }
}

// MARK: - Ubuntu Circle of Friends Glyph

private struct UbuntuVectorGlyph: View {
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let ringR = s * 0.32

            let ringRect = CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2)
            ctx.stroke(Path(ellipseIn: ringRect), with: .color(tint), lineWidth: max(1.6, s * 0.13))

            let nodeR = max(1.6, s * 0.11)
            for deg in [-90.0, 30.0, 150.0] {
                let rad = deg * .pi / 180
                let pt = CGPoint(x: center.x + cos(rad) * (ringR + s * 0.05), y: center.y + sin(rad) * (ringR + s * 0.05))
                let halo = CGRect(x: pt.x - nodeR * 1.35, y: pt.y - nodeR * 1.35, width: nodeR * 2.7, height: nodeR * 2.7)
                ctx.fill(Path(ellipseIn: halo), with: .color(.white.opacity(0.9)))
                let dot = CGRect(x: pt.x - nodeR, y: pt.y - nodeR, width: nodeR * 2, height: nodeR * 2)
                ctx.fill(Path(ellipseIn: dot), with: .color(tint))
            }
        }
    }
}

// MARK: - Debian Swirl Glyph

private struct DebianVectorGlyph: View {
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let cx = size.width / 2
            let cy = size.height / 2

            var path = Path()
            let turns: Double = 1.65
            let steps = 42
            for i in 0...steps {
                let t = Double(i) / Double(steps)
                let angle = -0.6 + t * turns * 2 * .pi
                let r = s * CGFloat(0.11 + 0.32 * t)
                let pt = CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r)
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            ctx.stroke(path, with: .color(tint), style: StrokeStyle(lineWidth: max(1.7, s * 0.12), lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Alpine Dual Mountain Peak Glyph

private struct AlpineVectorGlyph: View {
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let baseY = h * 0.78

            // Primary left mountain peak
            var peak1 = Path()
            peak1.move(to: CGPoint(x: w * 0.08, y: baseY))
            peak1.addLine(to: CGPoint(x: w * 0.42, y: h * 0.22))
            peak1.addLine(to: CGPoint(x: w * 0.72, y: baseY))
            peak1.closeSubpath()
            ctx.fill(peak1, with: .color(tint))

            // Secondary right ridge
            var peak2 = Path()
            peak2.move(to: CGPoint(x: w * 0.48, y: baseY))
            peak2.addLine(to: CGPoint(x: w * 0.70, y: h * 0.38))
            peak2.addLine(to: CGPoint(x: w * 0.92, y: baseY))
            peak2.closeSubpath()
            ctx.fill(peak2, with: .color(tint.opacity(0.68)))
        }
    }
}

// MARK: - Arch Linux Chevron Peak Glyph

private struct ArchVectorGlyph: View {
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height

            var peak = Path()
            peak.move(to: CGPoint(x: w * 0.50, y: h * 0.12))
            peak.addLine(to: CGPoint(x: w * 0.86, y: h * 0.86))
            peak.addQuadCurve(
                to: CGPoint(x: w * 0.62, y: h * 0.78),
                control: CGPoint(x: w * 0.74, y: h * 0.78)
            )
            peak.addLine(to: CGPoint(x: w * 0.50, y: h * 0.56))
            peak.addLine(to: CGPoint(x: w * 0.38, y: h * 0.78))
            peak.addQuadCurve(
                to: CGPoint(x: w * 0.14, y: h * 0.86),
                control: CGPoint(x: w * 0.26, y: h * 0.78)
            )
            peak.closeSubpath()
            ctx.fill(peak, with: .color(tint))
        }
    }
}

// MARK: - Fedora / RHEL Stylized Ring Glyph

private struct FedoraVectorGlyph: View {
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let cx = size.width / 2
            let cy = size.height / 2
            let r = s * 0.22
            let stroke = StrokeStyle(lineWidth: max(1.6, s * 0.12), lineCap: .round)

            let topRight = CGRect(x: cx - r * 0.15, y: cy - r * 1.45, width: r * 1.7, height: r * 1.7)
            let bottomLeft = CGRect(x: cx - r * 1.55, y: cy - r * 0.25, width: r * 1.7, height: r * 1.7)
            ctx.stroke(Path(ellipseIn: topRight), with: .color(tint), style: stroke)
            ctx.stroke(Path(ellipseIn: bottomLeft), with: .color(tint.opacity(0.75)), style: stroke)
        }
    }
}

// MARK: - Tailscale / Headscale 3x3 Mesh Matrix Glyph

private struct TailnetMeshVectorGlyph: View {
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let startX = (size.width - s * 0.74) / 2
            let startY = (size.height - s * 0.74) / 2
            let step = s * 0.37
            let r = max(1.5, s * 0.12)

            // Classic Tailnet T-pattern: middle row + bottom center highlighted
            for row in 0..<3 {
                for col in 0..<3 {
                    let highlighted = (row == 1) || (row == 2 && col == 1)
                    let x = startX + CGFloat(col) * step
                    let y = startY + CGFloat(row) * step
                    let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    ctx.fill(
                        Path(ellipseIn: rect),
                        with: .color(highlighted ? tint : tint.opacity(0.28))
                    )
                }
            }
        }
    }
}
