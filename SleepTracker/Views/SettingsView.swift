import SwiftUI

struct SettingsView: View {
    @Environment(NightStore.self) private var store
    @AppStorage(Preferences.goalMinutes) private var goalMinutes = Preferences.defaultGoalMinutes
    @State private var export: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $goalMinutes, in: 300...720, step: 15) {
                        LabeledContent("Sleep goal", value: TimeInterval(goalMinutes * 60).hoursAndMinutes)
                    }
                }
                Section {
                    if let export, !store.nights.isEmpty {
                        ShareLink("Export as CSV", item: export)
                    } else {
                        Text("Nothing to export yet").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Your data")
                } footer: {
                    Text("Nights stay on this phone. Sound is checked for snoring as you sleep and is never recorded.")
                }
                Section("About the numbers") {
                    Text("Sleep is estimated from movement, so lying still can count as sleep. Use it to spot trends, not as medical advice.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .onAppear { export = try? store.exportCSV() }
        }
    }
}
