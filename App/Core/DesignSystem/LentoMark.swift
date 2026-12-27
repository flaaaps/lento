import SwiftUI

/// The brand mark: five rings around a point, fading outwards like a breath leaving.
struct LentoMark: View {
    var rings = 5
    /// 0 is contracted, 1 is the mark as drawn in the brand guidelines.
    var expansion: Double = 1
    var ringColor: Color = Brand.sage.color
    var pointColor: Color = Brand.lime.color

    /// Proportions of the brand artwork, relative to the outer radius.
    static let pointRadius = 0.095
    static func ringRadius(_ index: Int, of count: Int) -> Double { 0.245 + 0.745 * Double(index) / Double(max(1, count - 1)) }
    static func ringOpacity(_ index: Int, of count: Int) -> Double { 0.95 - 0.62 * Double(index) / Double(max(1, count - 1)) }

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let width = max(1.2, radius * 0.022)
            for index in 0..<rings {
                let ring = (radius - width) * Self.ringRadius(index, of: rings) * (0.72 + 0.28 * expansion)
                let path = Path(ellipseIn: CGRect(x: center.x - ring, y: center.y - ring, width: ring * 2, height: ring * 2))
                context.stroke(path, with: .color(ringColor.opacity(Self.ringOpacity(index, of: rings))), lineWidth: width)
            }
            let point = radius * Self.pointRadius * (0.92 + 0.08 * expansion)
            context.fill(Path(ellipseIn: CGRect(x: center.x - point, y: center.y - point, width: point * 2, height: point * 2)), with: .color(pointColor))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The mark at rest, moving so slowly that it reads as calm rather than as loading.
struct RestingMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isStill) private var isStill

    var body: some View {
        if reduceMotion || isStill {
            LentoMark()
        } else {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: scenePhase != .active)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                LentoMark(expansion: 0.5 - 0.5 * cos(2 * .pi * time / 11))
            }
        }
    }
}

struct Wordmark: View {
    var font: Font = .system(size: 44, weight: .medium)
    @ScaledMetric private var scale = 1.0

    var body: some View {
        Text(verbatim: "lento.")
            .font(font)
            .tracking(-1)
            .accessibilityLabel(Text(verbatim: "lento"))
    }
}

extension EnvironmentValues {
    /// Set in UI tests and screenshots to stop decorative motion.
    @Entry var isStill = false
}
