import XCTest
@testable import SleepTracker

final class SleepAnalysisTests: XCTestCase {
    private func night(_ movement: [Int?], snoring: Int = 0) -> Night {
        let start = Date(timeIntervalSince1970: 0)
        let samples = movement.enumerated().compactMap { minute, value in
            value.map { MinuteSample(minute: minute, movement: $0, snoring: snoring) }
        }
        return Night(id: UUID(), start: start, end: start.addingTimeInterval(Double(movement.count) * 60), samples: samples)
    }

    func testCountsSleepAfterSettlingDown() {
        let analysis = night(Array(repeating: 40, count: 20) + Array(repeating: 0, count: 100)).analysis
        XCTAssertEqual(analysis.segments.first?.state, .awake)
        XCTAssertEqual(analysis.timeAsleep ?? 0, 100 * 60, accuracy: 120)
        XCTAssertEqual(analysis.timesAwake, 0)
    }

    func testCountsWakingInTheNight() {
        let still = Array(repeating: 0, count: 60)
        let analysis = night(still + Array(repeating: 50, count: 10) + still).analysis
        XCTAssertEqual(analysis.timesAwake, 1)
        // Ten minutes awake, plus the minute on each side.
        XCTAssertEqual(analysis.timeAsleep, 118 * 60)
    }

    func testOneTwitchIsNotAwake() {
        var movement = Array(repeating: 0, count: 60)
        movement[30] = 6
        let analysis = night(movement).analysis
        XCTAssertEqual(analysis.timeAsleep, 60 * 60)
        XCTAssertTrue(analysis.segments.contains { $0.state == .restless })
    }

    func testNoEstimateWithoutMovementOrWithGaps() {
        XCTAssertNil(night(Array(repeating: 0, count: 480)).analysis.timeAsleep)
        XCTAssertNil(night([5] + Array(repeating: 0, count: 99) + Array(repeating: nil, count: 300)).analysis.timeAsleep)
        XCTAssertNil(night([]).analysis.timeAsleep)
    }

    func testAddsUpSnoring() {
        XCTAssertEqual(night(Array(repeating: 0, count: 60), snoring: 30).analysis.snoringMinutes, 30)
    }
}

final class AlarmTests: XCTestCase {
    private let wakeTime = Date(timeIntervalSince1970: 100_000)

    private func rings(smart: Bool, minutes: Double, movement: Int) -> Bool {
        Alarm(wakeTime: wakeTime, isSmart: smart)
            .shouldRing(at: wakeTime.addingTimeInterval(minutes * 60), lastMinuteMovement: movement)
    }

    func testRingsAtWakeTime() {
        XCTAssertFalse(rings(smart: false, minutes: -1, movement: 60))
        XCTAssertTrue(rings(smart: false, minutes: 0, movement: 0))
        XCTAssertFalse(rings(smart: false, minutes: 61, movement: 0))
    }

    func testSmartAlarmRingsEarlyOnlyWhenStirringInTheWindow() {
        XCTAssertTrue(rings(smart: true, minutes: -20, movement: 10))
        XCTAssertFalse(rings(smart: true, minutes: -20, movement: 0))
        XCTAssertFalse(rings(smart: true, minutes: -31, movement: 60))
    }

    func testNextWakeTimeRollsOverToTomorrow() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let elevenPM = Date(timeIntervalSince1970: 23 * 3600)
        let next = Alarm.nextWakeTime(minutesAfterMidnight: 7 * 60, after: elevenPM, calendar: calendar)
        XCTAssertEqual(next, Date(timeIntervalSince1970: 31 * 3600))
    }
}

@MainActor
final class NightStoreTests: XCTestCase {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)

    override func tearDown() async throws { try? FileManager.default.removeItem(at: folder) }

    func testSavesReloadsAndDeletes() throws {
        let start = Date(timeIntervalSince1970: 0)
        let night = Night(id: UUID(), start: start, end: start.addingTimeInterval(60),
                          samples: [MinuteSample(minute: 0, movement: 1, snoring: 2)], feeling: .rested)
        try NightStore(folder: folder).save(night)

        let reloaded = NightStore(folder: folder)
        XCTAssertEqual(reloaded.nights, [night])
        try reloaded.delete(night)
        XCTAssertTrue(NightStore(folder: folder).nights.isEmpty)
    }

    func testRecoversAnAbandonedNight() async throws {
        let store = NightStore(folder: folder)
        let start = Date.now.addingTimeInterval(-24 * 3600)
        let samples = (0..<30).map { MinuteSample(minute: $0, movement: 1, snoring: 0) }
        try store.saveActive(ActiveNight(id: UUID(), start: start, alarm: nil, samples: samples))

        let session = SleepSession(store: store)
        await session.resumeIfNeeded()
        XCTAssertNil(session.active)
        XCTAssertNil(store.loadActive())
        XCTAssertEqual(store.nights.first?.timeInBed ?? 0, 30 * 60, accuracy: 0.01)
    }

    func testWeekGroupsByWakeDayAndSkipsEmptyDays() {
        let now = Date.now
        let night = Night(id: UUID(), start: now.addingTimeInterval(-7 * 3600), end: now, samples: [])
        let week = WeekSummary(nights: [night], today: now)
        XCTAssertEqual(week.days.count, 7)
        XCTAssertEqual(week.average ?? 0, 7 * 3600, accuracy: 0.01)
        XCTAssertNil(WeekSummary(nights: [], today: now).average)
    }
}
