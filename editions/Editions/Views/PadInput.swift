import SwiftUI
import UIKit

// The iPad's trackpad and keyboard (the owner, Dec. 14, 2026: "many people use trackpads. The swiping gestures
// need to work with trackpads and keyboards. So swiping up on the pad moves upwards in edition mode. Also tapping
// on the up/down left/right arrows should work").

/// Two fingers on a trackpad, or a mouse's wheel, over the edition: the deck moves as it does under a finger,
/// the same way, and a swipe left opens the card in front. Touches never reach it, so a finger's drag is left to
/// the deck's own gesture. Off while a story is open: its scroll views take the trackpad there.
struct PadTrackpadScroll: UIGestureRecognizerRepresentable {
    var enabled: Bool
    /// How far the fingers have moved, in points, the way a finger's drag is measured.
    let moved: (CGSize) -> Void
    /// Let go: how far, and how fast (points a second).
    let ended: (CGSize, CGSize) -> Void
    let cancelled: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.allowedScrollTypesMask = .all
        // Scrolls only: no touches.
        pan.allowedTouchTypes = []
        pan.isEnabled = enabled
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        if recognizer.isEnabled != enabled { recognizer.isEnabled = enabled }
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let t: CGPoint = recognizer.translation(in: recognizer.view)
        switch recognizer.state {
        case .began, .changed:
            moved(CGSize(width: t.x, height: t.y))
        case .ended:
            let v: CGPoint = recognizer.velocity(in: recognizer.view)
            ended(CGSize(width: t.x, height: t.y), CGSize(width: v.x, height: v.y))
        case .cancelled, .failed:
            cancelled()
        default:
            break
        }
    }
}

/// Two fingers on a trackpad swiped sideways in a story: back to the edition, as a finger's swipe is (feedback
/// #121). It only begins for a scroll mostly sideways, and alongside the story's scroll views, so up and down stay
/// theirs.
struct PadTrackpadSideways: UIGestureRecognizerRepresentable {
    var enabled: Bool
    /// Let go: how far, and how fast (points a second).
    let swiped: (CGSize, CGSize) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.allowedScrollTypesMask = .all
        // Scrolls only: no touches.
        pan.allowedTouchTypes = []
        pan.delegate = context.coordinator
        pan.isEnabled = enabled
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        if recognizer.isEnabled != enabled { recognizer.isEnabled = enabled }
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        guard recognizer.state == .ended else { return }
        let t: CGPoint = recognizer.translation(in: recognizer.view)
        let v: CGPoint = recognizer.velocity(in: recognizer.view)
        swiped(CGSize(width: t.x, height: t.y), CGSize(width: v.x, height: v.y))
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let v: CGPoint = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y) * 1.6
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}

/// Each press of the up or down arrow key in a story: the column scrolls when it changes.
struct PadKeyScroll: Equatable {
    var presses = 0
    /// 1 down the story, -1 back up.
    var way = 0
}

/// The arrow keys, as keyboard shortcuts (held ⌘ lists them). On the edition, down and up move the deck to the
/// next story and the one before, as dragging it up and down does; left (the way the card flies as it opens, as
/// a swipe left) or Return opens the story in front. In a story, down and up scroll it, and down at its end goes
/// on into the next story; right (the way its card flies back) or Escape goes back to the edition.
struct PadKeys: View {
    let reading: Bool
    let next: () -> Void
    let previous: () -> Void
    let open: () -> Void
    let scroll: (Int) -> Void
    let close: () -> Void

    var body: some View {
        ZStack {
            if reading {
                key("Scroll down", .downArrow) { scroll(1) }
                key("Scroll up", .upArrow) { scroll(-1) }
                key("Back to the edition", .rightArrow, action: close)
                key("Back to the edition", .escape, action: close)
            } else {
                key("Next story", .downArrow, action: next)
                key("Previous story", .upArrow, action: previous)
                key("Read the story", .leftArrow, action: open)
                key("Read the story", .return, action: open)
            }
        }
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }

    private func key(_ title: String, _ k: KeyEquivalent, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .keyboardShortcut(k, modifiers: [])
            .opacity(0)
    }
}
