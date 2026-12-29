import AVFoundation
import UserNotifications

/// Rings in the app, with notifications as a backup in case iOS closed it.
@MainActor
final class AlarmPlayer {
    private static let backupIDs = (0..<3).map { "alarm-backup-\($0)" }

    private var player: AVAudioPlayer?

    func ring() {
        guard player == nil else { return }
        player = try? AVAudioPlayer(data: Self.chime)
        player?.numberOfLoops = -1
        player?.volume = 0.2
        player?.play()
        player?.setVolume(1, fadeDuration: 20)
    }

    func stop() {
        player?.stop()
        player = nil
        cancelBackups()
    }

    func scheduleBackups(for wakeTime: Date) async {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let content = UNMutableNotificationContent()
        content.title = "Time to wake up"
        content.body = "Open the app to end your night."
        content.sound = .default
        for (index, id) in Self.backupIDs.enumerated() {
            let delay = wakeTime.addingTimeInterval(Double(index) * 60).timeIntervalSinceNow
            guard delay > 0 else { continue }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    private func cancelBackups() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Self.backupIDs)
        center.removeDeliveredNotifications(withIdentifiers: Self.backupIDs)
    }

    /// A soft two-note chime followed by a pause, as a mono 16-bit WAV.
    private static let chime: Data = {
        let rate = 22_050
        let samples = (0..<rate * 2).map { index -> Int16 in
            let time = Double(index) / Double(rate)
            let value = [(0.0, 659.25), (0.35, 880.0)].reduce(0.0) { sum, note in
                let elapsed = time - note.0
                guard elapsed >= 0 else { return sum }
                let envelope = min(1, elapsed * 100) * exp(-4 * elapsed)
                return sum + envelope * sin(2 * .pi * note.1 * elapsed)
            }
            return Int16(value * 0.45 * Double(Int16.max))
        }
        func bytes<T: FixedWidthInteger>(_ value: T) -> Data {
            withUnsafeBytes(of: value.littleEndian) { Data($0) }
        }
        let size = UInt32(samples.count * 2)
        var wav = Data("RIFF".utf8) + bytes(size + 36) + Data("WAVEfmt ".utf8)
        wav += bytes(UInt32(16)) + bytes(UInt16(1)) + bytes(UInt16(1))
        wav += bytes(UInt32(rate)) + bytes(UInt32(rate * 2)) + bytes(UInt16(2)) + bytes(UInt16(16))
        wav += Data("data".utf8) + bytes(size)
        for sample in samples { wav += bytes(sample) }
        return wav
    }()
}
