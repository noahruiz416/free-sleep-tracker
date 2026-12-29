import Charts
import SwiftUI

struct HistoryView: View {
    @Environment(NightStore.self) private var store
    @Environment(SleepSession.self) private var session
    @AppStorage(Preferences.goalMinutes) private var goalMinutes = Preferences.defaultGoalMinutes

    var body: some View {
        NavigationStack {
            List {
                if !store.nights.isEmpty {
                    Section("Last 7 days") { week(WeekSummary(nights: store.nights)) }
                    Section("Nights") {
                        ForEach(store.nights) { night in
                            NavigationLink(value: night.id) { NightRow(night: night) }
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .overlay {
                if store.nights.isEmpty {
                    ContentUnavailableView(
                        "No nights yet",
                        systemImage: "moon.zzz",
                        description: Text("Your first night shows up here in the morning.")
                    )
                }
            }
            .navigationTitle("History")
            .navigationDestination(for: Night.ID.self) { NightDetailView(nightID: $0) }
        }
    }

    private func week(_ week: WeekSummary) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(week.average?.hoursAndMinutes ?? "No data")
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                Text("Average. Your goal is \(TimeInterval(goalMinutes * 60).hoursAndMinutes).")
                    .foregroundStyle(.secondary)
            }
            Chart {
                ForEach(week.days, id: \.date) { day in
                    BarMark(
                        x: .value("Day", day.date, unit: .day),
                        y: .value("Hours", day.sleep / 3600),
                        width: .ratio(0.5)
                    )
                    .cornerRadius(4)
                }
                RuleMark(y: .value("Goal", Double(goalMinutes) / 60))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                    .foregroundStyle(Color.secondary)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                }
            }
            .chartYAxis { AxisMarks(values: .stride(by: 4)) }
            .chartYAxisLabel("Hours")
            .frame(height: 160)
        }
        .padding(.vertical, 8)
    }

    private func delete(at offsets: IndexSet) {
        for night in offsets.map({ store.nights[$0] }) {
            do { try store.delete(night) } catch { session.errorMessage = error.localizedDescription }
        }
    }
}

private struct NightRow: View {
    let night: Night

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(night.end, format: .dateTime.weekday(.wide).month().day())
                Text("\(night.start.formatted(date: .omitted, time: .shortened)) to \(night.end.formatted(date: .omitted, time: .shortened))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(night.sleepDuration.hoursAndMinutes)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}
