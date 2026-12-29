import Charts
import SwiftUI

struct NightDetailView: View {
    let nightID: Night.ID

    @Environment(NightStore.self) private var store
    @Environment(SleepSession.self) private var session

    var body: some View {
        if let night = store.nights.first(where: { $0.id == nightID }) {
            content(night, night.analysis)
        } else {
            ContentUnavailableView("Night not found", systemImage: "moon")
        }
    }

    private func content(_ night: Night, _ analysis: SleepAnalysis) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text((analysis.timeAsleep ?? night.timeInBed).hoursAndMinutes)
                        .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    Text(analysis.timeAsleep == nil ? "In bed" : "Asleep (estimate)")
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            } footer: {
                if analysis.timeAsleep == nil {
                    Text("There was too little movement data to estimate sleep. Keep the phone on the mattress and do not close the app.")
                }
            }

            if analysis.timeAsleep != nil {
                Section("Through the night") { timeline(night, analysis) }
            }

            Section {
                LabeledContent("In bed", value: night.timeInBed.hoursAndMinutes)
                LabeledContent("From", value: night.start.formatted(date: .omitted, time: .shortened))
                LabeledContent("To", value: night.end.formatted(date: .omitted, time: .shortened))
                if analysis.timeAsleep != nil {
                    LabeledContent("Times awake", value: "\(analysis.timesAwake)")
                }
                if analysis.snoringMinutes > 0 {
                    LabeledContent("Snoring", value: "\(analysis.snoringMinutes)m")
                }
            }

            Section("How do you feel?") {
                Picker("How do you feel?", selection: feeling(of: night)) {
                    ForEach(Feeling.allCases) { Text($0.rawValue).tag(Feeling?.some($0)) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .navigationTitle(night.end.formatted(.dateTime.weekday(.wide).month().day()))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func timeline(_ night: Night, _ analysis: SleepAnalysis) -> some View {
        Chart(analysis.segments) { segment in
            RectangleMark(
                xStart: .value("Start", date(night, segment.startMinute)),
                xEnd: .value("End", date(night, segment.endMinute)),
                y: .value("State", segment.state.rawValue),
                height: .ratio(0.6)
            )
            .foregroundStyle(segment.state == .awake ? Color.orange : .accentColor)
            .opacity(segment.state == .restless ? 0.6 : 1)
        }
        .chartYScale(domain: SleepAnalysis.State.allCases.map(\.rawValue))
        .chartXScale(domain: night.start...night.end)
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
        .frame(height: 140)
        .padding(.vertical, 8)
    }

    private func date(_ night: Night, _ minute: Int) -> Date {
        min(night.end, night.start.addingTimeInterval(Double(minute) * 60))
    }

    private func feeling(of night: Night) -> Binding<Feeling?> {
        Binding { night.feeling } set: { value in
            var updated = night
            updated.feeling = value
            do { try store.save(updated) } catch { session.errorMessage = error.localizedDescription }
        }
    }
}
