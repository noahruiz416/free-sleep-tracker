import Foundation

struct Alarm: Codable, Equatable {
    static let smartWindow: TimeInterval = 30 * 60
    /// After this long, a missed alarm stays quiet when the app is reopened.
    static let expiry: TimeInterval = 60 * 60
    /// Seconds of movement in a minute that suggest light sleep.
    static let stirringMovement = 3

    let wakeTime: Date
    let isSmart: Bool

    /// Rings at the wake time, or earlier in the smart window if the sleeper is stirring.
    func shouldRing(at now: Date, lastMinuteMovement: Int) -> Bool {
        if now >= wakeTime { return now < wakeTime.addingTimeInterval(Self.expiry) }
        guard isSmart, now >= wakeTime.addingTimeInterval(-Self.smartWindow) else { return false }
        return lastMinuteMovement >= Self.stirringMovement
    }

    /// The next time the clock shows the given number of minutes after midnight.
    static func nextWakeTime(minutesAfterMidnight: Int, after now: Date, calendar: Calendar = .current) -> Date {
        let time = DateComponents(hour: minutesAfterMidnight / 60, minute: minutesAfterMidnight % 60)
        return calendar.nextDate(after: now, matching: time, matchingPolicy: .nextTime) ?? now
    }
}
