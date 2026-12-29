import Foundation

/// What the sensors saw during one minute of the night.
struct MinuteSample: Codable, Equatable {
    /// Minutes since the night started. Gaps mean the app was not running.
    let minute: Int
    /// Seconds in this minute with movement, 0 to 60.
    let movement: Int
    /// Seconds in this minute with snoring, 0 to 60.
    let snoring: Int
}

enum Feeling: String, Codable, CaseIterable, Identifiable {
    case rough = "Rough"
    case okay = "Okay"
    case rested = "Rested"

    var id: Self { self }
}

/// A finished night.
struct Night: Codable, Equatable, Hashable, Identifiable {
    let id: UUID
    let start: Date
    let end: Date
    let samples: [MinuteSample]
    var feeling: Feeling?

    var timeInBed: TimeInterval { end.timeIntervalSince(start) }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A night in progress. It is saved every minute so a crash does not lose it.
struct ActiveNight: Codable, Equatable {
    let id: UUID
    let start: Date
    let alarm: Alarm?
    var samples: [MinuteSample]

    func finished(at end: Date) -> Night {
        Night(id: id, start: start, end: end, samples: samples)
    }
}
