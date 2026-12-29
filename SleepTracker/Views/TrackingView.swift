import SwiftUI

/// The night screen. It stays black so it does not light up the room.
struct TrackingView: View {
    let onFinish: (Night) -> Void

    @Environment(SleepSession.self) private var session
    @State private var isConfirming = false

    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            TimelineView(.everyMinute) { context in
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 72, weight: .thin, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
            Text(status).multilineTextAlignment(.center)
            if !session.hasMicrophone {
                Text("The microphone is off, so tracking stops if you lock the phone. You can allow it in the Settings app.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .padding(.top)
            }
            Spacer()
            Button {
                if session.isRinging { finish() } else { isConfirming = true }
            } label: {
                Text(session.isRinging ? "I'm awake" : "End night")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(session.isRinging ? Color.orange : Color.gray)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(session.isRinging ? .orange : .gray)
        }
        .foregroundStyle(.secondary)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .statusBarHidden()
        .confirmationDialog("End this night?", isPresented: $isConfirming) {
            Button("Save night", action: finish)
            Button("Discard night", role: .destructive) { session.discard() }
        }
    }

    private var status: String {
        if session.isRinging { return "Good morning" }
        guard let wakeTime = session.active?.alarm?.wakeTime else { return "Sleep well" }
        return "Alarm at \(wakeTime.formatted(date: .omitted, time: .shortened))"
    }

    private func finish() {
        if let night = session.finish() { onFinish(night) }
    }
}
