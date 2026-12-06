import EditionsCore
import SwiftUI

@main
struct EditionsApp: App {
    @State private var store: EditionStore
    @State private var motion: EditionMotion
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // The app reads adn.com's feed; until it answers the first time, or without a connection, it shows
        // made-up demo stories. `-demo` (the UI test) uses only the demo stories, and starts from a clean
        // slate: nothing saved, clipped or read, and no feedback notes.
        let demo = ProcessInfo.processInfo.arguments.contains("-demo")
        let defaults: UserDefaults
        if demo, let clean = UserDefaults(suiteName: "demo-run") {
            clean.removePersistentDomain(forName: "demo-run")
            defaults = clean
            FeedbackStore.shared.resetForDemo()
            PhotoLab.shared.forgetHandsForDemo()
        } else {
            defaults = .standard
            // What the reader does goes to our CDP (not in the UI test).
            EventRecorder.shared.start()
        }
        let store = EditionStore(feed: DemoStories.feed, defaults: defaults, live: !demo)
        _store = State(initialValue: store)
        _motion = State(initialValue: EditionMotion(store: store))
    }

    var body: some Scene {
        WindowGroup {
            EditionScreen()
                .environment(store)
                .environment(motion)
                .preferredColorScheme(.dark)
                .task { await store.loadLive() }
                // Feedback notes that couldn't be sent before (no connection) go now.
                .task { await FeedbackStore.shared.sendPending() }
                .task { await EventRecorder.shared.send() }
        }
        .onChange(of: scenePhase) { _, phase in
            // Back to the app after a while: a new edition if the stories are more than an hour old.
            if phase == .active {
                EventRecorder.shared.record("app_opened")
                Task { await store.refresh(olderThan: 3600) }
                Task { await FeedbackStore.shared.sendPending() }
                Task { await EventRecorder.shared.send() }
            } else {
                // Time away from the app isn't time reading.
                store.leaveStory()
                if phase == .background {
                    EventRecorder.shared.record("app_left")
                    EventRecorder.shared.save()
                    Task { await EventRecorder.shared.send() }
                }
            }
        }
    }
}
