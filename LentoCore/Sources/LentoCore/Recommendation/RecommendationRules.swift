import Foundation

/// Tunable numbers of the engine, loaded from `recommendation-rules.json` and shared across platforms.
///
/// They are product judgement. No study has validated them.
public struct RecommendationRules: Codable, Hashable, Sendable {
    public typealias Weights = [String: Double]

    public struct IntentWeights: Codable, Hashable, Sendable {
        public var base: Weights
        public var goals: [String: Weights]
        public var contexts: [String: Weights]
        public var moods: [String: Weights]
        public var stressHigh: Weights
        public var stressLow: Weights
        public var energyLow: Weights
        public var evening: Weights
        public var afterWork: Weights
        public var morning: Weights
        public var duringWork: Weights
        public var meetingSoon: Weights
        public var busyDay: Weights
    }

    public struct Adjustments: Codable, Hashable, Sendable {
        public var calmer: Double
        public var moreFocused: Double
        public var aboutTheSame: Double
        public var moreTense: Double
        public var uncomfortable: Double
        public var againYes: Double
        public var againNo: Double
        public var completed: Double
        public var endedEarly: Double
        public var dismissed: Double
        public var historyDays: Int
        public var dismissalDays: Int
        public var minimum: Double
        public var maximum: Double
        public var repeatedTwice: Double
        public var repeatedWindowHours: Int
        public var preferredDayPart: Double
        public var gentleWhenStressed: Double
        public var gentleWhenNew: Double
        /// The rhythm was too fast for someone and this technique has no slower one.
        public var nothingSlower: Double
    }

    public var schemaVersion: Int
    public var rulesVersion: Int
    public var checkInFreshnessMinutes: Int
    public var meetingHorizonMinutes: Int
    public var meetingBufferMinutes: Int
    public var afterWorkWindowMinutes: Int
    public var eveningLeadMinutes: Int
    public var morningWindowMinutes: Int
    public var busyDayMinutes: Int
    public var busyDayMaxMinutes: Int
    public var highStressMaxMinutes: Int
    public var shortSleepMinutes: Int
    public var healthFreshnessHours: Int
    public var intentWeights: IntentWeights
    public var adjustments: Adjustments
}
