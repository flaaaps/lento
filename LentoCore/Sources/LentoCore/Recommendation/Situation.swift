import Foundation

/// Step one of the engine: turns raw context into the few facts the rules care about.
struct Situation {
    var checkIn: DailyCheckIn?
    var minutesToMeeting: Int?
    var window: DateInterval?
    var isHighStress: Bool
    var isEvening: Bool
    var isAfterWork: Bool
    var isMorning: Bool
    var isDuringWork: Bool
    var isBusyDay: Bool
    var hadShortNight: Bool
    var maxMinutes: Int

    init(_ context: RecommendationContext, rules: RecommendationRules) {
        let now = context.now
        let calendar = context.calendar
        let time = TimeOfDay(date: now, calendar: calendar)
        let schedule = context.profile.schedule

        // An old check-in says nothing about now.
        if let candidate = context.checkIn {
            let age = now.timeIntervalSince(candidate.date)
            checkIn = age >= -60 && age <= Double(rules.checkInFreshnessMinutes) * 60 ? candidate : nil
        } else {
            checkIn = nil
        }
        isHighStress = (checkIn?.stress ?? 0) >= 4 || checkIn?.context == .overwhelmed

        var limit = checkIn?.availableMinutes ?? Int.max
        if let availability = context.availability, availability.range.contains(now), !availability.isBusy(at: now) {
            let next = availability.nextStart(after: now)
            if let next {
                let minutes = Int(next.timeIntervalSince(now) / 60)
                limit = min(limit, max(1, minutes - rules.meetingBufferMinutes))
                minutesToMeeting = minutes <= rules.meetingHorizonMinutes && minutes >= 1 ? minutes : nil
            }
            let end = next?.addingTimeInterval(-Double(rules.meetingBufferMinutes) * 60) ?? availability.range.end
            window = end > now ? DateInterval(start: now, end: end) : nil
            isBusyDay = availability.busyMinutes(on: now, calendar: calendar) >= rules.busyDayMinutes
        } else {
            minutesToMeeting = nil
            window = nil
            isBusyDay = false
        }

        // Work hours only count once the person confirmed them, and only on days they apply to.
        let weekday = Weekday(date: now, calendar: calendar)
        let worksToday = schedule.isConfirmed && !schedule.isFlexible && schedule.isWorkday(weekday)
        let sinceWork = schedule.workEnd.minutes(until: time)
        isAfterWork = worksToday && sinceWork < rules.afterWorkWindowMinutes
        isDuringWork = worksToday && time.isWithin(schedule.workStart, schedule.workEnd)

        let untilBed = time.minutes(until: schedule.bed)
        let asleep = time.isWithin(schedule.bed, schedule.wake)
        isEvening = untilBed <= rules.eveningLeadMinutes || asleep || checkIn?.context == .beforeSleep
        isMorning = !isEvening && schedule.wake.minutes(until: time) < rules.morningWindowMinutes
        if isEvening { isAfterWork = false }

        let sleep = context.health?.freshSleepMinutes(now: now, maxAgeHours: rules.healthFreshnessHours)
        hadShortNight = sleep.map { $0 < rules.shortSleepMinutes } ?? false

        if isHighStress { limit = min(limit, rules.highStressMaxMinutes) }
        if isBusyDay, checkIn?.availableMinutes == nil, !isEvening { limit = min(limit, rules.busyDayMaxMinutes) }
        maxMinutes = max(1, limit)
    }

    func intentWeights(rules: RecommendationRules, profile: UserProfile) -> [BreathCategory: Double] {
        let source = rules.intentWeights
        var parts = [source.base]
        parts += profile.goals.map { source.goals[$0.rawValue] ?? [:] }
        if let context = checkIn?.context { parts.append(source.contexts[context.rawValue] ?? [:]) }
        if let mood = checkIn?.mood { parts.append(source.moods[mood.rawValue] ?? [:]) }
        if isHighStress { parts.append(source.stressHigh) }
        if let stress = checkIn?.stress, stress <= 2 { parts.append(source.stressLow) }
        if (checkIn?.energy ?? 5) <= 2 || hadShortNight { parts.append(source.energyLow) }
        if isEvening { parts.append(source.evening) }
        if isAfterWork { parts.append(source.afterWork) }
        if isMorning { parts.append(source.morning) }
        if isDuringWork { parts.append(source.duringWork) }
        if minutesToMeeting != nil { parts.append(source.meetingSoon) }
        if isBusyDay { parts.append(source.busyDay) }

        var weights: [BreathCategory: Double] = [:]
        for category in BreathCategory.allCases {
            weights[category] = parts.reduce(0) { $0 + ($1[category.rawValue] ?? 0) }
        }
        return weights
    }

    func signals(_ context: RecommendationContext) -> Set<ContextSignal> {
        var signals: Set<ContextSignal> = [.timeOfDay]
        if checkIn != nil { signals.insert(.checkIn) }
        if !context.profile.goals.isEmpty { signals.insert(.goals) }
        if context.profile.schedule.isConfirmed { signals.insert(.schedule) }
        if context.availability != nil { signals.insert(.calendar) }
        if !context.history.isEmpty { signals.insert(.history) }
        if hadShortNight { signals.insert(.health) }
        return signals
    }
}
