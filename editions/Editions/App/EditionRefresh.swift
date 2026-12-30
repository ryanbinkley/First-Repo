import BackgroundTasks
import EditionsCore
import UIKit

/// The reader's next edition made ready before they open it (the owner, Dec. 29, 2026): the app asks iOS to wake it once
/// the edition's time has come, and makes the edition then (`EditionStore.prepareEdition`).
///
/// iOS decides when, and whether: by how often the reader uses the app, and the phone's battery and connection. It gives
/// about 30 seconds, and doesn't wake an app the reader has swiped closed, or with Background App Refresh off (or in Low
/// Power Mode). Then opening the app gets the edition, as it did before. It can't be tried on the simulator; how it does
/// on the readers' phones is in the events `background_refresh`, `edition_started` (`ready_minutes`) and `app_left`
/// (`wake`).
enum EditionRefresh {
    /// Also in the app's settings (project.yml, `BGTaskSchedulerPermittedIdentifiers`).
    static let id = "com.ryanbinkley.adneditions.next-edition"

    /// Asks iOS to wake the app when the next edition is due, in place of what was asked before. Each time the app goes
    /// to the background, and each time it's woken. Returns how that went, for the record.
    @MainActor
    @discardableResult
    static func ask(_ store: EditionStore) -> String {
        guard let at = store.nextWake else { return "not yet" }
        switch UIApplication.shared.backgroundRefreshStatus {
        case .denied: return "off"
        case .restricted: return "restricted"
        default: break
        }
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = at
        do {
            try BGTaskScheduler.shared.submit(request)
            return "asked"
        } catch {
            return "refused"
        }
    }

    /// iOS has woken the app. Returns as soon as its time is up, whatever is still under way: iOS closes an app that
    /// doesn't stop.
    @MainActor
    static func run(_ store: EditionStore) async {
        // First, so there's another even if this one is cut short.
        ask(store)
        guard !store.preparing else { return }
        store.preparing = true
        let work = Task { @MainActor in await store.prepareEdition() }
        let limit = Date().addingTimeInterval(27)
        while store.preparing, !Task.isCancelled, Date() < limit {
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        if store.preparing { work.cancel() }
        // Again: for the next edition if this one is ready, or in a quarter of an hour if it isn't.
        ask(store)
    }
}
