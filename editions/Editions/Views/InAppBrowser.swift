import EditionsCore
import SafariServices
import SwiftUI
import UIKit

/// Links tapped in the app (in a story's text, The Rabbit Hole, an author's card): an adn.com story the phone has
/// (the feeds' stories, and those the story service brought while the reader was in the story that links to
/// them: `EditionStore.fetchLinks`) opens in the app, down The Rabbit Hole; any other web page opens in the browser inside the app, and Done
/// brings the reader back where they were (the owner, Dec. 10, 2026: "i like an in-app browser better than
/// diverting to ADN.com but ideal is to keep the same format for all stories").
@MainActor
enum Links {
    /// False: the system's way (a link that isn't a web page, or nothing to show the browser from).
    static func open(_ url: URL, store: EditionStore, motion: EditionMotion) -> Bool {
        guard url.scheme == "https" || url.scheme == "http" else { return false }
        if let next = store.story(at: url), next.id != motion.story?.id, motion.openRelated(next) {
            store.linkOpened(url, inApp: true)
            return true
        }
        guard let top = UIApplication.topController else { return false }
        let browser = SFSafariViewController(url: url)
        browser.dismissButtonStyle = .done
        top.present(browser, animated: true)
        store.linkOpened(url, inApp: false)
        return true
    }
}

extension UIApplication {
    /// The view controller on top, to present from.
    @MainActor static var topController: UIViewController? {
        let windows = shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        var vc: UIViewController? = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
        while let next = vc?.presentedViewController { vc = next }
        return vc
    }
}
