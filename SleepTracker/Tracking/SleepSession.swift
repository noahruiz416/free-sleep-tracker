import AVFoundation
import Observation
import UIKit

/// Runs one night: reads the sensors, saves each minute and rings the alarm.
@MainActor @Observable
final class SleepSession {
    /// A saved night older than this was abandoned, so it is closed and not resumed.
    private static let longestNight: TimeInterval = 16 * 3600

    private(set) var active: ActiveNight?
    private(set) var isRinging = false
    private(set) var hasMicrophone = false
    var errorMessage: String?

    @ObservationIgnored private let store: NightStore
    @ObservationIgnored private let motion = MotionSensor()
    @ObservationIgnored private let snoring = SnoreDetector()
    @ObservationIgnored private let alarmPlayer = AlarmPlayer()
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var currentMinute = 0

    init(store: NightStore) {
        self.store = store
    }

    func start(alarm: Alarm?) async {
        guard active == nil else { return }
        let night = ActiveNight(id: UUID(), start: .now, alarm: alarm, samples: [])
        active = night
        persist(night)
        await run()
        if let alarm, active != nil { await alarmPlayer.scheduleBackups(for: alarm.wakeTime) }
        // The night can end while the permission prompt is open.
        if active == nil { alarmPlayer.stop() }
    }

    /// Continues a night after iOS closed the app.
    func resumeIfNeeded() async {
        guard active == nil, let saved = store.loadActive() else { return }
        active = saved
        if Date.now.timeIntervalSince(saved.start) < Self.longestNight {
            await run()
        } else {
            let lastMinute = (saved.samples.last?.minute ?? -1) + 1
            finish(at: saved.start.addingTimeInterval(Double(lastMinute) * 60))
        }
    }

    @discardableResult
    func finish(at end: Date = .now) -> Night? {
        guard let night = active?.finished(at: end) else { return nil }
        do {
            try store.save(night)
        } catch {
            errorMessage = "Could not save this night. \(error.localizedDescription)"
            return nil
        }
        close()
        return night
    }

    func discard() { close() }

    // MARK: Running

    private func run() async {
        hasMicrophone = await AVAudioApplication.requestRecordPermission()
        guard let active else { return }
        currentMinute = Int(Date.now.timeIntervalSince(active.start) / 60)
        motion.start()
        startAudio()
        observeAudio()
        // Without the microphone iOS suspends a locked app, so keep the screen on.
        UIApplication.shared.isIdleTimerDisabled = !hasMicrophone
        loop = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func tick(now: Date = .now) {
        guard var night = active else { return }
        let minute = Int(now.timeIntervalSince(night.start) / 60)
        if minute > currentMinute {
            night.samples.append(MinuteSample(
                minute: currentMinute,
                movement: motion.takeCount(),
                snoring: snoring.takeCount()
            ))
            currentMinute = minute
            active = night
            persist(night)
            if hasMicrophone, !snoring.isRunning { startAudio() }
        }

        let movement = night.samples.last?.movement ?? 0
        if !isRinging, night.alarm?.shouldRing(at: now, lastMinuteMovement: movement) == true {
            isRinging = true
            alarmPlayer.ring()
        }
    }

    private func close() {
        loop?.cancel()
        loop = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        motion.stop()
        snoring.stop()
        _ = snoring.takeCount()
        alarmPlayer.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        UIApplication.shared.isIdleTimerDisabled = false
        store.clearActive()
        isRinging = false
        active = nil
    }

    private func persist(_ night: ActiveNight) {
        do {
            try store.saveActive(night)
        } catch {
            errorMessage = "Could not save this night. \(error.localizedDescription)"
        }
    }

    // MARK: Audio

    private func startAudio() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                hasMicrophone ? .playAndRecord : .playback,
                options: hasMicrophone ? [.mixWithOthers, .defaultToSpeaker] : [.mixWithOthers]
            )
            try session.setActive(true)
            if hasMicrophone { try snoring.start() }
        } catch {
            // The next minute tries again. Movement is still recorded meanwhile.
            snoring.stop()
        }
    }

    /// Phone calls and route changes stop the microphone, so start it again afterwards.
    private func observeAudio() {
        let names = [AVAudioSession.interruptionNotification, .AVAudioEngineConfigurationChange]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                guard type != AVAudioSession.InterruptionType.began.rawValue else { return }
                MainActor.assumeIsolated {
                    guard let self, self.hasMicrophone, !self.snoring.isRunning else { return }
                    self.startAudio()
                }
            }
        }
    }
}
