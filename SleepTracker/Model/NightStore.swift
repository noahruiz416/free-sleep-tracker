import Foundation
import Observation

/// Keeps nights on the device, one JSON file per night.
@MainActor @Observable
final class NightStore {
    private(set) var nights: [Night] = []

    @ObservationIgnored private let nightsFolder: URL
    @ObservationIgnored private let activeFile: URL

    init(folder: URL = .applicationSupportDirectory) {
        nightsFolder = folder.appending(path: "Nights")
        activeFile = folder.appending(path: "ActiveNight.json")
        try? FileManager.default.createDirectory(at: nightsFolder, withIntermediateDirectories: true)
        let files = (try? FileManager.default.contentsOfDirectory(at: nightsFolder, includingPropertiesForKeys: nil)) ?? []
        nights = files
            .compactMap { Self.read(Night.self, from: $0) }
            .sorted { $0.start > $1.start }
    }

    func save(_ night: Night) throws {
        try JSONEncoder().encode(night).write(to: file(for: night), options: .atomic)
        nights.removeAll { $0.id == night.id }
        nights.append(night)
        nights.sort { $0.start > $1.start }
    }

    func delete(_ night: Night) throws {
        try FileManager.default.removeItem(at: file(for: night))
        nights.removeAll { $0.id == night.id }
    }

    // MARK: Night in progress

    func loadActive() -> ActiveNight? { Self.read(ActiveNight.self, from: activeFile) }

    func saveActive(_ night: ActiveNight) throws {
        try JSONEncoder().encode(night).write(to: activeFile, options: .atomic)
    }

    func clearActive() { try? FileManager.default.removeItem(at: activeFile) }

    // MARK: Export

    func exportCSV() throws -> URL {
        let rows = nights.map { night in
            let analysis = night.analysis
            return [
                night.start.ISO8601Format(),
                night.end.ISO8601Format(),
                String(Int(night.timeInBed / 60)),
                analysis.timeAsleep.map { String(Int($0 / 60)) } ?? "",
                String(analysis.snoringMinutes),
                night.feeling?.rawValue ?? "",
            ].joined(separator: ",")
        }
        let header = "start,end,minutes_in_bed,minutes_asleep,minutes_snoring,feeling"
        let url = URL.temporaryDirectory.appending(path: "sleep.csv")
        try ([header] + rows).joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func file(for night: Night) -> URL {
        nightsFolder.appending(path: "\(night.id.uuidString).json")
    }

    private static func read<Value: Decodable>(_ type: Value.Type, from url: URL) -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
