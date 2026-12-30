import EditionsCore
import SwiftUI
import UIKit

/// "Your editions": two a day or one, their times, and a reminder when each is ready. Opened from the edition's
/// name on the masthead, once on its own to introduce the editions, and as onboarding's last step.
struct EditionSettings: View {
    let store: EditionStore
    /// The first time: a line on what's new, and the reader closes it with Done.
    let intro: Bool
    /// Onboarding's last step: Done finishes onboarding (instead of closing the sheet).
    var onDone: (() -> Void)?
    /// The tutorial shows the phone's gestures: "Show the tutorial again" only where it can show (not on the
    /// iPad's layout).
    let tutorial: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var schedule: EditionSchedule
    /// Whether the phone lets the app remind the reader ("allowed", "denied", "not asked").
    @State private var notifications = "not asked"
    @State private var saving = false
    /// Testers' "See stories with posts": on its way, or none could be had.
    @State private var findingPosts = false
    @State private var noPosts = false

    init(store: EditionStore, intro: Bool, onDone: (() -> Void)? = nil, tutorial: Bool = true) {
        self.store = store
        self.intro = intro
        self.onDone = onDone
        self.tutorial = tutorial
        _schedule = State(initialValue: store.schedule)
    }

    var body: some View {
        NavigationStack {
            Form {
                if onDone != nil {
                    Section {
                        Text("Last, when should your editions come? Two a day or one, each with a reminder when it’s ready. You can change this any time from the edition’s name at the top of the screen.")
                            .font(.subheadline)
                            .accessibilityIdentifier("onboarding-editions")
                    }
                } else if intro {
                    Section {
                        Text("Your editions now come at times you choose, two a day or one, each with a reminder when it’s ready. You can change them any time from the edition’s name at the top of the screen.")
                            .font(.subheadline)
                    }
                }
                Section {
                    Picker("Editions", selection: $schedule.plan) {
                        Text("Two a day").tag(EditionSchedule.Plan.two)
                        Text("One a day").tag(EditionSchedule.Plan.daily)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("edition-plan")
                    ForEach(editions, id: \.self) { e in
                        DatePicker(e.title, selection: time(e), in: range(e), displayedComponents: .hourAndMinute)
                            .accessibilityIdentifier("edition-time-\(e.rawValue)")
                    }
                } footer: {
                    Text(hoursNote)
                }
                Section {
                    ForEach(editions, id: \.self) { e in
                        Toggle("When the \(e.title) is ready", isOn: reminder(e))
                            .accessibilityIdentifier("edition-reminder-\(e.rawValue)")
                    }
                    if notifications == "denied" && !schedule.reminded.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notifications are off for Editions in your iPhone’s Settings, so the reminders can’t come.")
                                .font(.footnote)
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                            }
                        }
                    }
                } header: {
                    Text("Reminders")
                }
                if onDone == nil && !intro && store.onboarding != nil {
                    Section {
                        Button("Rate stories again") { rateAgain() }
                            .accessibilityIdentifier("rate-again")
                    } footer: {
                        Text("“\(OnboardingScreen.question)” for 8 of today’s stories, to tune your editions.")
                    }
                }
                if onDone == nil && !intro && tutorial {
                    Section {
                        Button("Show the tutorial again") { tutorialAgain() }
                            .accessibilityIdentifier("tour-again")
                    } footer: {
                        Text("The quick tour of swiping, reading and saving stories, and its tips.")
                    }
                }
                if onDone == nil && !intro && Tester.testing {
                    Section {
                        Button { seePosts() } label: {
                            HStack {
                                Text("See stories with posts")
                                Spacer()
                                if findingPosts { ProgressView() }
                            }
                        }
                        .disabled(findingPosts)
                        .accessibilityIdentifier("see-posts")
                    } footer: {
                        Text(noPosts ? "None could be loaded. Check the connection and try again."
                                     : "The newest stories with posts from X and Instagram. Only testers see this button.")
                    }
                }
            }
            .navigationTitle("Your editions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { save() }
                        .disabled(saving)
                        .accessibilityIdentifier("edition-settings-done")
                }
            }
            .task {
                if store.live { notifications = await EditionReminders.status() }
            }
        }
        .interactiveDismissDisabled(intro || onDone != nil)
    }

    private var editions: [EditionSchedule.Edition] { schedule.editions.map { $0.edition } }

    private var hoursNote: String {
        switch schedule.plan {
        case .two:
            return "The Early Edition comes between 7 and 11 a.m., the Late Edition between 3 and 7 p.m."
        case .daily:
            return "Once a day: in the morning, between 7 and 11, or the afternoon, between 3 and 7."
        }
    }

    /// An edition's time, as a time today for the picker; a time outside its hours goes to the nearest.
    private func time(_ e: EditionSchedule.Edition) -> Binding<Date> {
        Binding(get: { Self.date(schedule.time(of: e)) },
                set: { d in
                    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                    schedule.set(e, to: (c.hour ?? 0) * 60 + (c.minute ?? 0))
                })
    }

    private func range(_ e: EditionSchedule.Edition) -> ClosedRange<Date> {
        let hours: [ClosedRange<Int>] = e.hours
        return Self.date(hours.first?.lowerBound ?? 0)...Self.date(hours.last?.upperBound ?? 0)
    }

    private static func date(_ minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }

    private func reminder(_ e: EditionSchedule.Edition) -> Binding<Bool> {
        Binding(get: { schedule.reminders.contains(e) },
                set: { on in
                    if on { schedule.reminders.insert(e) } else { schedule.reminders.remove(e) }
                })
    }

    /// Keeps the reader's choices and sets the reminders, asking the phone's permission the first time.
    private func save() {
        saving = true
        let s: EditionSchedule = schedule
        store.setSchedule(s)
        guard store.live else {
            close()
            return
        }
        Task { @MainActor in
            let status: String = await EditionReminders.sync(s, ask: true)
            EventRecorder.shared.setSchedule(s, reminders: status)
            Task { await EventRecorder.shared.send() }
            close()
        }
    }

    private func close() {
        if let onDone { onDone() } else { dismiss() }
    }

    /// The tutorial from its welcome, over the edition, as this sheet goes.
    private func tutorialAgain() {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            store.tourAgain()
        }
    }

    /// The newest stories with posts, in the place of the edition; the way back is at the top of the screen.
    private func seePosts() {
        findingPosts = true
        noPosts = false
        Task { @MainActor in
            let found: Bool = await store.showPosts()
            findingPosts = false
            if found { dismiss() } else { noPosts = true }
        }
    }

    /// Onboarding's 8 stories again, once this sheet has gone (one screen can't come over another while it goes).
    private func rateAgain() {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            store.beginOnboarding(again: true)
        }
    }
}
