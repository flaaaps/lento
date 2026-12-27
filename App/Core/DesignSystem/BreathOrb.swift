import LentoCore
import SwiftUI

/// The breath, drawn as rings that follow one another outwards like ripples.
///
/// The orb never keeps time. It is handed a function that says how full the breath is, and asks it for slightly
/// earlier moments to let the outer rings trail behind.
struct BreathOrb: View {
    var level: (_ secondsAgo: Double) -> Double
    /// Drives the slow, organic drift of the outlines.
    var time: Double
    var tint: OrbTint

    private static let ringCount = 6

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let core = level(0)

            // Light that grows with the breath.
            let glow = radius * (0.55 + 0.45 * core)
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - glow, y: center.y - glow, width: glow * 2, height: glow * 2)),
                with: .radialGradient(Gradient(colors: [tint.glow.opacity(0.20 + 0.14 * core), tint.glow.opacity(0.05), .clear]), center: center, startRadius: 0, endRadius: glow)
            )

            for index in stride(from: Self.ringCount - 1, through: 0, by: -1) {
                let position = Double(index) / Double(Self.ringCount - 1)
                let ringLevel = level(Double(index) * 0.13)
                let resting = 0.20 + 0.20 * position
                let open = 0.34 + 0.60 * position
                let ring = radius * (resting + (open - resting) * ringLevel)
                let path = outline(center: center, radius: ring, index: index, level: ringLevel)
                context.fill(path, with: .color(tint.fill.opacity(0.085 - 0.045 * position)))
                context.stroke(path, with: .color(tint.line.opacity((0.85 - 0.62 * position) * (0.55 + 0.45 * ringLevel))), lineWidth: 1.9 - 0.7 * position)
            }

            // The point at the centre, lit from above.
            let point = radius * (0.115 + 0.10 * core)
            let shape = outline(center: center, radius: point, index: 9, level: core)
            context.fill(shape, with: .radialGradient(
                Gradient(colors: [tint.coreLight, tint.core, tint.core.opacity(0.82)]),
                center: CGPoint(x: center.x - point * 0.3, y: center.y - point * 0.4), startRadius: 0, endRadius: point * 1.5
            ))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func outline(center: CGPoint, radius: Double, index: Int, level: Double) -> Path {
        let offset = Double(index)
        let sway = 0.012 + 0.012 * level
        let steps = 64
        func point(_ step: Int) -> CGPoint {
            let angle = 2 * .pi * Double(step) / Double(steps)
            let drift = sin(2 * angle + time * 0.31 + offset * 0.7) + 0.6 * sin(3 * angle - time * 0.23 + offset * 1.3)
            let distance = radius * (1 + sway * drift)
            return CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
        }
        return Path { path in
            // Curves through the midpoints keep the outline smooth with few points.
            func middle(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
            path.move(to: middle(point(steps - 1), point(0)))
            for step in 0..<steps { path.addQuadCurve(to: middle(point(step), point(step + 1)), control: point(step)) }
            path.closeSubpath()
        }
    }
}

struct OrbTint: Equatable {
    var glow, fill, line, core, coreLight: Color

    static let sage = OrbTint(glow: Brand.sage.color, fill: Brand.sage.color, line: Brand.sage.color, core: Brand.lime.color, coreLight: Brand.softWhite.color)
    /// Warmer for the evening.
    static let sand = OrbTint(glow: Brand.sand.color, fill: Brand.sand.color, line: Brand.sage.color, core: Brand.sand.color, coreLight: Brand.softWhite.color)

    static func tint(for item: BreathworkProtocol) -> OrbTint { item.categories.contains(.evening) ? .sand : .sage }
}

/// For Reduce Motion. Nothing grows or travels: rings light up one after another while breathing in and dim while
/// breathing out. The text next to it carries the same information.
struct StillBreath: View {
    var level: Double
    var tint: OrbTint

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2 - 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            for index in 0..<5 {
                let ring = radius * LentoMark.ringRadius(index, of: 5) * 0.86
                let lit = min(1, max(0, level * 5 - Double(index)))
                let path = Path(ellipseIn: CGRect(x: center.x - ring, y: center.y - ring, width: ring * 2, height: ring * 2))
                context.stroke(path, with: .color(tint.line.opacity(0.18 + 0.72 * lit)), lineWidth: 3)
            }
            let point = radius * 0.1
            context.fill(Path(ellipseIn: CGRect(x: center.x - point, y: center.y - point, width: point * 2, height: point * 2)), with: .color(tint.core))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
