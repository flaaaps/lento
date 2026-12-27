import HealthKit
import LentoCore

struct HealthSample: Identifiable, Hashable {
    var day: Date
    var value: Double
    var id: Date { day }
}

struct HealthTrends: Hashable {
    var restingHeartRate: [HealthSample] = []
    var heartRateVariability: [HealthSample] = []
    var sleepHours: [HealthSample] = []
    var isEmpty: Bool { restingHeartRate.isEmpty && heartRateVariability.isEmpty && sleepHours.isEmpty }
}

protocol HealthService: AnyObject {
    var isAvailable: Bool { get }
    var canSaveSessions: Bool { get }
    func requestSaving() async -> Bool
    /// HealthKit never reveals whether reading was allowed. Missing data and a refusal look the same.
    func requestReading() async
    func saveMindfulSession(start: Date, end: Date, id: UUID) async throws
    func context(now: Date, calendar: Calendar) async -> HealthContext?
    func trends(days: Int, now: Date, calendar: Calendar) async -> HealthTrends
}

final class HealthKitService: HealthService {
    private let store = HKHealthStore()
    private let mindful = HKCategoryType(.mindfulSession)
    private let sleep = HKCategoryType(.sleepAnalysis)
    private let restingHeartRate = HKQuantityType(.restingHeartRate)
    private let variability = HKQuantityType(.heartRateVariabilitySDNN)

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    var canSaveSessions: Bool { isAvailable && store.authorizationStatus(for: mindful) == .sharingAuthorized }

    func requestSaving() async -> Bool {
        guard isAvailable else { return false }
        try? await store.requestAuthorization(toShare: [mindful], read: [])
        return canSaveSessions
    }

    func requestReading() async {
        guard isAvailable else { return }
        try? await store.requestAuthorization(toShare: [], read: [restingHeartRate, variability, sleep])
    }

    func saveMindfulSession(start: Date, end: Date, id: UUID) async throws {
        guard canSaveSessions, end > start else { return }
        // The identifier lets HealthKit replace instead of duplicate if we ever save the same session twice.
        let metadata: [String: Any] = [HKMetadataKeySyncIdentifier: id.uuidString, HKMetadataKeySyncVersion: 1]
        try await store.save(HKCategorySample(type: mindful, value: HKCategoryValue.notApplicable.rawValue, start: start, end: end, metadata: metadata))
    }

    func context(now: Date, calendar: Calendar) async -> HealthContext? {
        let samples = await sleepSamples(from: now.addingTimeInterval(-24 * 3600), to: now)
        guard let end = samples.map(\.end).max() else { return nil }
        return HealthContext(sleepMinutes: Int(Self.duration(of: samples) / 60), measuredAt: end)
    }

    func trends(days: Int, now: Date, calendar: Calendar) async -> HealthTrends {
        guard isAvailable, let start = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now)) else { return HealthTrends() }
        async let resting = daily(restingHeartRate, unit: .count().unitDivided(by: .minute()), from: start, to: now, calendar: calendar)
        async let hrv = daily(variability, unit: .secondUnit(with: .milli), from: start, to: now, calendar: calendar)
        let nights = Dictionary(grouping: await sleepSamples(from: start, to: now)) { calendar.startOfDay(for: $0.end) }
            .map { HealthSample(day: $0.key, value: Self.duration(of: $0.value) / 3600) }
            .sorted { $0.day < $1.day }
        return HealthTrends(restingHeartRate: await resting, heartRateVariability: await hrv, sleepHours: nights)
    }

    private func daily(_ type: HKQuantityType, unit: HKUnit, from start: Date, to end: Date, calendar: Calendar) async -> [HealthSample] {
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: start, end: end)),
            options: .discreteAverage, anchorDate: start, intervalComponents: DateComponents(day: 1)
        )
        guard let result = try? await query.result(for: store) else { return [] }
        // Days without a measurement are left out. They are unknown, not zero.
        return result.statistics().compactMap { day in
            day.averageQuantity().map { HealthSample(day: day.startDate, value: $0.doubleValue(for: unit)) }
        }
    }

    private func sleepSamples(from start: Date, to end: Date) async -> [DateInterval] {
        guard isAvailable else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: sleep, predicate: predicate)], sortDescriptors: [SortDescriptor(\.startDate)])
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        return ((try? await query.result(for: store)) ?? []).filter { asleep.contains($0.value) }.map { DateInterval(start: $0.startDate, end: $0.endDate) }
    }

    /// Watch and phone may both record a night. Overlaps count once.
    static func duration(of intervals: [DateInterval]) -> Double {
        var total = 0.0
        var reached = Date.distantPast
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            let start = max(interval.start, reached)
            if interval.end > start { total += interval.end.timeIntervalSince(start) }
            reached = max(reached, interval.end)
        }
        return total
    }
}
