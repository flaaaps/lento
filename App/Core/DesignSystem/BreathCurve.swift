import LentoCore
import SwiftUI

/// Draws the actual rhythm of a pace. Every technique gets its own picture, made from its data.
nonisolated struct BreathCurve: Shape {
    var pace: BreathPace
    var breaths: Int = 2

    func path(in rect: CGRect) -> Path {
        let timeline = SessionTimeline(pace: pace, targetSeconds: pace.cycleSeconds * Double(breaths))
        let steps = max(24, Int(rect.width / 2))
        return Path { path in
            for step in 0...steps {
                let progress = Double(step) / Double(steps)
                let level: Double = timeline.isPaced
                    ? timeline.breathLevel(at: progress * timeline.totalSeconds)
                    // Unpaced: an irregular, natural line instead of a pattern to follow.
                    : 0.5 + 0.16 * sin(progress * 11) + 0.09 * sin(progress * 23 + 1)
                let point = CGPoint(x: rect.minX + rect.width * progress, y: rect.maxY - rect.height * level)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
    }
}

struct BreathGlyph: View {
    var pace: BreathPace

    var body: some View {
        BreathCurve(pace: pace)
            .stroke(.lentoAccent, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            .frame(width: 44, height: 24)
            .accessibilityHidden(true)
    }
}
