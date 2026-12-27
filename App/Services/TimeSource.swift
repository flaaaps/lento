import Foundation

/// The only place the app reads time from, so tests can control it.
protocol TimeSource: AnyObject {
    var now: Date { get }
    /// Seconds on a clock that never jumps and keeps running while the device sleeps.
    var monotonic: Double { get }
    var calendar: Calendar { get }
}

final class SystemTime: TimeSource {
    private let origin = ContinuousClock.now
    var now: Date { .now }
    var monotonic: Double { origin.duration(to: .now) / .seconds(1) }
    var calendar: Calendar { .autoupdatingCurrent }
}

#if DEBUG
/// Starts at a chosen moment and can run faster. Used by UI tests and screenshots.
final class SimulatedTime: TimeSource {
    private let start: Date
    private let speed: Double
    private let system = SystemTime()

    init(start: Date, speed: Double) {
        self.start = start
        self.speed = speed
    }

    var now: Date { start.addingTimeInterval(system.monotonic) }
    var monotonic: Double { system.monotonic * speed }
    var calendar: Calendar { .autoupdatingCurrent }
}
#endif
