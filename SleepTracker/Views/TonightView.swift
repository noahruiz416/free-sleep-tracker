import AVFoundation
import SwiftUI

struct TonightView: View {
    @Environment(SleepSession.self) private var session
    @AppStorage(Preferences.alarmOn) private var alarmOn = true
    @AppStorage(Preferences.alarmMinutes) private var alarmMinutes = Preferences.defaultAlarmMinutes
    @AppStorage(Preferences.smartAlarm) private var smartAlarm = true
    @State private var isVolumeLow = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Alarm", isOn: $alarmOn.animation())
                    if alarmOn {
                        DatePicker("Wake up at", selection: wakeTime, displayedComponents: .hourAndMinute)
                        Toggle("Wake me gently", isOn: $smartAlarm)
                    }
                } footer: {
                    if alarmOn {
                        VStack(alignment: .leading, spacing: 8) {
                            if smartAlarm {
                                Text("Rings up to 30 minutes early if you are already stirring.")
                            }
                            if isVolumeLow {
                                Label("Your volume is low. Turn it up to hear the alarm.", systemImage: "speaker.wave.1")
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }
                Section {
                    Label("Place your phone on the mattress, near your pillow", systemImage: "bed.double")
                    Label("Plug it in, then lock the screen", systemImage: "bolt")
                }
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Tonight")
            .safeAreaInset(edge: .bottom) {
                Button {
                    Task { await session.start(alarm: alarm) }
                } label: {
                    Label("Start sleep", systemImage: "moon.zzz.fill")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .padding()
            }
            .onAppear { isVolumeLow = AVAudioSession.sharedInstance().outputVolume < 0.4 }
            .onReceive(AVAudioSession.sharedInstance().publisher(for: \.outputVolume).receive(on: RunLoop.main)) {
                isVolumeLow = $0 < 0.4
            }
        }
    }

    private var alarm: Alarm? {
        guard alarmOn else { return nil }
        return Alarm(wakeTime: wakeTime.wrappedValue, isSmart: smartAlarm)
    }

    private var wakeTime: Binding<Date> {
        Binding {
            Alarm.nextWakeTime(minutesAfterMidnight: alarmMinutes, after: .now)
        } set: { date in
            let time = Calendar.current.dateComponents([.hour, .minute], from: date)
            alarmMinutes = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        }
    }
}
