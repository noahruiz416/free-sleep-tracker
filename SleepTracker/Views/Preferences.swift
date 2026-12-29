import Foundation

/// Keys and defaults for `@AppStorage`.
enum Preferences {
    static let goalMinutes = "goalMinutes"
    static let alarmOn = "alarmOn"
    static let alarmMinutes = "alarmMinutes"
    static let smartAlarm = "smartAlarm"

    static let defaultGoalMinutes = 8 * 60
    static let defaultAlarmMinutes = 7 * 60
}

extension TimeInterval {
    /// For example "7h 32m", "8h" or "45m".
    var hoursAndMinutes: String {
        let minutes = Int(self / 60)
        if minutes < 60 { return "\(minutes)m" }
        return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
    }
}
