import SwiftUI

@main
struct SleepTrackerApp: App {
    @State private var store: NightStore
    @State private var session: SleepSession

    init() {
        let store = NightStore()
        _store = State(initialValue: store)
        _session = State(initialValue: SleepSession(store: store))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(session)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    enum Tab: String { case tonight, history, settings }

    @Environment(SleepSession.self) private var session
    @AppStorage("selectedTab") private var tab = Tab.tonight
    @State private var finishedNight: Night?

    var body: some View {
        @Bindable var session = session
        Group {
            if session.active == nil {
                TabView(selection: $tab) {
                    TonightView()
                        .tabItem { Label("Tonight", systemImage: "moon.fill") }
                        .tag(Tab.tonight)
                    HistoryView()
                        .tabItem { Label("History", systemImage: "chart.bar.fill") }
                        .tag(Tab.history)
                    SettingsView()
                        .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                        .tag(Tab.settings)
                }
            } else {
                TrackingView { finishedNight = $0 }
            }
        }
        .task { await session.resumeIfNeeded() }
        .sheet(item: $finishedNight) { night in
            NavigationStack {
                NightDetailView(nightID: night.id)
                    .toolbar { Button("Done") { finishedNight = nil } }
            }
        }
        .alert("Something went wrong", isPresented: .init(
            get: { session.errorMessage != nil },
            set: { if !$0 { session.errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(session.errorMessage ?? "")
        }
    }
}
