import Foundation
@testable import LentoCore

enum Shared {
    static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appending(path: "Shared")
    static let library = try! ContentLibrary.load(directory: root.appending(path: "content"))
    static func content(_ name: String) throws -> Data { try Data(contentsOf: root.appending(path: "content/\(name)")) }
    static func fixture(_ name: String) throws -> Data { try Data(contentsOf: root.appending(path: "fixtures/\(name)")) }
}

func calendar(_ zone: String = "Europe/Berlin") -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    calendar.firstWeekday = 2
    return calendar
}

func date(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

func session(_ id: String, at start: Date, minutes: Int = 3, outcome: SessionOutcome = .completed, feelings: Set<Feeling> = [], pace: PaceComfort? = nil, again: AgainPreference? = nil, paceID: String = "steady", stressBefore: Int? = nil, zone: String = "Europe/Berlin") -> CompletedSession {
    let feedback = feelings.isEmpty && pace == nil && again == nil ? nil : SessionFeedback(feelings: feelings, pace: pace, again: again, recordedAt: start)
    return CompletedSession(protocolID: id, protocolVersion: 1, paceID: paceID, plannedSeconds: minutes * 60, completedSeconds: outcome == .completed ? minutes * 60 : 30,
                            startedAt: start, endedAt: start.addingTimeInterval(Double(minutes) * 60), timeZone: zone, outcome: outcome, source: .recommendation, stressBefore: stressBefore, feedback: feedback)
}
