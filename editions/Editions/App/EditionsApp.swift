import EditionsCore
import SwiftUI
import UserNotifications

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
        // `-onboarding` (a UI test): the first launch's rating cards, with the demo stories.
        let args: [String] = ProcessInfo.processInfo.arguments
        if demo && args.contains("-onboarding") { store.beginOnboarding(again: false) }
        // `-tour` (a UI test): the first-run tutorial, a new reader's with `-onboarding`.
        if demo && args.contains("-tour") { store.useTour(Tour(newReader: args.contains("-onboarding"))) }
        _store = State(initialValue: store)
        // A tap on an edition's reminder opens the edition due now.
        UNUserNotificationCenter.current().delegate = ReminderDelegate.shared
        ReminderDelegate.shared.opened = { Task { await store.openNewEdition() } }
        _motion = State(initialValue: EditionMotion(store: store))
    }

    var body: some Scene {
        WindowGroup {
            EditionScreen()
                .environment(store)
                .environment(motion)
                // Links: a story the phone has opens in the app, another page in the browser inside the app.
                .environment(\.openURL, OpenURLAction { url in
                    let handled: Bool = MainActor.assumeIsolated { Links.open(url, store: store, motion: motion) }
                    return handled ? .handled : .systemAction
                })
                .preferredColorScheme(.dark)
                .task { await store.loadLive() }
                // The scenery behind the end of an edition, from our CDP's art bank.
                .task { await store.loadScenery() }
                .task { await store.loadWeather() }
                // The reminders, set again to the reader's times (without asking: the settings sheet asks).
                .task {
                    guard store.live else { return }
                    let status: String = await EditionReminders.sync(store.schedule, ask: false)
                    EventRecorder.shared.setSchedule(store.schedule, reminders: status)
                }
                // Feedback notes that couldn't be sent before (no connection) go now.
                .task { await FeedbackStore.shared.sendPending() }
                .task { await EventRecorder.shared.send() }
        }
        // iOS wakes the app after each edition's time, to make it ready before the reader opens it.
        .backgroundTask(.appRefresh(EditionRefresh.id)) {
            await EditionRefresh.run(store)
        }
        .onChange(of: scenePhase) { _, phase in
            // Back to the app: the new edition if one has come, otherwise new stories if they're more than an
            // hour old.
            if phase == .active {
                EventRecorder.shared.record("app_opened")
                store.cameToFront()
                Task { await store.becameActive() }
                Task { await FeedbackStore.shared.sendPending() }
                Task { await EventRecorder.shared.send() }
            } else {
                // Time away from the app isn't time reading, or time on the end card.
                store.leaveStory(closing: false)
                store.leaveEndCard()
                if phase == .background {
                    // The reader's place goes to their other devices now, not in a moment (docs/device-sync.md).
                    store.shareNow()
                    store.leftFront()
                    EventRecorder.shared.record("app_left", ["wake": .text(EditionRefresh.ask(store))])
                    EventRecorder.shared.save()
                    Task { await EventRecorder.shared.send() }
                }
            }
        }
    }
}
