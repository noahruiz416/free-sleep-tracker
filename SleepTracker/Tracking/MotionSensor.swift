import CoreMotion

/// Counts the seconds in which the mattress moved.
@MainActor
final class MotionSensor {
    /// Change in acceleration, in g, that counts as movement. Raise it if still nights look restless.
    private static let threshold = 0.015

    private let manager = CMMotionManager()
    private var last: CMAcceleration?
    private var movingSeconds: Set<Int> = []

    func start() {
        guard manager.isAccelerometerAvailable else { return }
        manager.accelerometerUpdateInterval = 0.1
        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            MainActor.assumeIsolated { self?.record(data) }
        }
    }

    func stop() {
        manager.stopAccelerometerUpdates()
        last = nil
        movingSeconds = []
    }

    /// Returns the seconds of movement since the last call.
    func takeCount() -> Int {
        defer { movingSeconds = [] }
        return min(60, movingSeconds.count)
    }

    private func record(_ data: CMAccelerometerData) {
        let now = data.acceleration
        defer { last = now }
        guard let last else { return }
        let dx = now.x - last.x, dy = now.y - last.y, dz = now.z - last.z
        if (dx * dx + dy * dy + dz * dz).squareRoot() > Self.threshold {
            movingSeconds.insert(Int(data.timestamp))
        }
    }
}
