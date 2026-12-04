import EditionsCore
import SwiftUI

@main
struct EditionsApp: App {
    @State private var store: EditionStore
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // The app reads adn.com's feed; until it answers the first time, or without a connection, it shows
        // made-up demo stories. `-demo` (the UI test) uses only the demo stories, and starts from a clean
        // slate: nothing saved, clipped or read.
        let demo = ProcessInfo.processInfo.arguments.contains("-demo")
        let defaults: UserDefaults
        if demo, let clean = UserDefaults(suiteName: "demo-run") {
            clean.removePersistentDomain(forName: "demo-run")
            defaults = clean
        } else {
            defaults = .standard
        }
        _store = State(initialValue: EditionStore(feed: DemoStories.feed, defaults: defaults, live: !demo))
    }

    var body: some Scene {
        WindowGroup {
            EditionView()
                .environment(store)
                .preferredColorScheme(.dark)
                .task { await store.loadLive() }
        }
        .onChange(of: scenePhase) { _, phase in
            // Back to the app after a while: a new edition if the stories are more than an hour old.
            if phase == .active {
                Task { await store.refresh(olderThan: 3600) }
            }
        }
    }
}
