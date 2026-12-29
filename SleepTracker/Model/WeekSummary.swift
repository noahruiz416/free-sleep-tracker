import Foundation

/// Sleep for each of the last 7 days. A night belongs to the day you woke up.
struct WeekSummary {
    let days: [(date: Date, sleep: TimeInterval)]

    /// The average over days that have a night, or `nil` if there are none.
    var average: TimeInterval? {
        let tracked = days.map(\.sleep).filter { $0 > 0 }
        return tracked.isEmpty ? nil : tracked.reduce(0, +) / Double(tracked.count)
    }

    init(nights: [Night], today: Date = .now, calendar: Calendar = .current) {
        let start = calendar.startOfDay(for: today)
        days = (0..<7).reversed().compactMap { daysAgo in
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: start) else { return nil }
            let sleep = nights
                .filter { calendar.isDate($0.end, inSameDayAs: day) }
                .reduce(0) { $0 + $1.sleepDuration }
            return (day, sleep)
        }
    }
}

extension Night {
    /// Estimated sleep, or time in bed when there is no estimate.
    var sleepDuration: TimeInterval { analysis.timeAsleep ?? timeInBed }
}
