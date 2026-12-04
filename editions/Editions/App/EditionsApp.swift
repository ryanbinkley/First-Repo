import EditionsCore
import SwiftUI

@main
struct EditionsApp: App {
    @State private var store: EditionStore

    init() {
        // Until the app reads adn.com's feed, it shows made-up demo stories. `-demo` (the UI test) also starts
        // from a clean slate: nothing saved, clipped or read.
        let defaults: UserDefaults
        if ProcessInfo.processInfo.arguments.contains("-demo"), let clean = UserDefaults(suiteName: "demo-run") {
            clean.removePersistentDomain(forName: "demo-run")
            defaults = clean
        } else {
            defaults = .standard
        }
        _store = State(initialValue: EditionStore(feed: DemoStories.feed, defaults: defaults))
    }

    var body: some Scene {
        WindowGroup {
            EditionView()
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}
