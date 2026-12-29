import Foundation

/// Estimates sleep from movement. A phone cannot measure brain activity,
/// so this reports how still you were and does not claim REM or deep sleep.
struct SleepAnalysis {
    enum State: String, CaseIterable {
        case awake = "Awake"
        case restless = "Restless"
        case still = "Still"
    }

    /// A run of consecutive minutes in the same state.
    struct Segment: Identifiable, Equatable {
        let state: State
        let startMinute: Int
        var endMinute: Int

        var id: Int { startMinute }
    }

    private static let awakeScore = 10.0
    private static let restlessScore = 1.0
    private static let minutesToFallAsleep = 10
    private static let minimumCoverage = 0.7
    /// Weights for the minutes around the one being scored, so a single twitch is not "awake".
    private static let weights = [-2: 0.1, -1: 0.2, 0: 0.4, 1: 0.2, 2: 0.1]

    let segments: [Segment]
    /// `nil` when there is too little data for an honest estimate.
    let timeAsleep: TimeInterval?
    let timesAwake: Int
    let snoringMinutes: Int

    init(_ night: Night) {
        let states = Self.states(for: night.samples)
        segments = Self.segments(from: states)
        snoringMinutes = Int((Double(night.samples.map(\.snoring).reduce(0, +)) / 60).rounded())

        let coverage = Double(night.samples.count) / max(1, (night.timeInBed / 60).rounded(.down))
        // No movement all night means the phone was not on the bed.
        let hasMovement = night.samples.contains { $0.movement > 0 }
        guard coverage >= Self.minimumCoverage, hasMovement else {
            timeAsleep = nil
            timesAwake = 0
            return
        }
        timeAsleep = TimeInterval(states.values.filter { $0 != .awake }.count * 60)
        let firstSleep = segments.firstIndex { $0.state != .awake } ?? segments.endIndex
        timesAwake = segments[firstSleep...].filter { $0.state == .awake }.count
    }

    private static func states(for samples: [MinuteSample]) -> [Int: State] {
        let movement = Dictionary(samples.map { ($0.minute, Double($0.movement)) }, uniquingKeysWith: max)
        var states = movement.keys.reduce(into: [Int: State]()) { result, minute in
            let score = weights.reduce(0) { $0 + $1.value * (movement[minute + $1.key] ?? 0) }
            result[minute] = score >= awakeScore ? .awake : score >= restlessScore ? .restless : .still
        }

        // You are awake until the first unbroken stretch of sleep.
        let minutes = states.keys.sorted()
        let onset = minutes.first { start in
            (start..<start + minutesToFallAsleep).allSatisfy { states[$0].map { $0 != .awake } ?? false }
        }
        for minute in minutes where minute < onset ?? .max { states[minute] = .awake }
        return states
    }

    private static func segments(from states: [Int: State]) -> [Segment] {
        states.sorted { $0.key < $1.key }.reduce(into: []) { result, entry in
            if let last = result.last, last.state == entry.value, last.endMinute == entry.key {
                result[result.count - 1].endMinute += 1
            } else {
                result.append(Segment(state: entry.value, startMinute: entry.key, endMinute: entry.key + 1))
            }
        }
    }
}

extension Night {
    var analysis: SleepAnalysis { SleepAnalysis(self) }
}
