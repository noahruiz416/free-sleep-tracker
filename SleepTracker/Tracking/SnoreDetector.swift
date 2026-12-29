import AVFoundation
import SoundAnalysis

/// Listens for snoring with Apple's on-device sound classifier.
/// Audio is analysed in memory and never stored. The open microphone is also
/// what lets iOS keep the app running while the phone is locked.
final class SnoreDetector: NSObject, SNResultsObserving {
    private static let windowSeconds = 3
    private static let minimumConfidence = 0.6

    private var engine = AVAudioEngine()
    private let queue = DispatchQueue(label: "SnoreDetector")
    private let lock = NSLock()
    private var snoringSeconds = 0

    var isRunning: Bool { engine.isRunning }

    func start() throws {
        stop()
        engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw CocoaError(.featureUnsupported) }

        let request = try SNClassifySoundRequest(classifierIdentifier: .version1)
        request.windowDuration = CMTime(seconds: Double(Self.windowSeconds), preferredTimescale: 1000)
        request.overlapFactor = 0
        let analyzer = SNAudioStreamAnalyzer(format: format)
        try analyzer.add(request, withObserver: self)

        input.installTap(onBus: 0, bufferSize: 8192, format: format) { [queue] buffer, time in
            queue.async { analyzer.analyze(buffer, atAudioFramePosition: time.sampleTime) }
        }
        try engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }

    /// Returns the seconds of snoring since the last call.
    func takeCount() -> Int {
        lock.withLock {
            defer { snoringSeconds = 0 }
            return min(60, snoringSeconds)
        }
    }

    func request(_ request: SNRequest, didProduce result: SNResult) {
        guard let result = result as? SNClassificationResult,
              let snoring = result.classification(forIdentifier: "snoring"),
              snoring.confidence >= Self.minimumConfidence else { return }
        lock.withLock { snoringSeconds += Self.windowSeconds }
    }
}
