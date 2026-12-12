import QuartzCore
import UIKit

/// Runs the moves that play on their own (a swipe finishing, a story opening, the page settling), frame by
/// frame, as the mockup does with requestAnimationFrame: each move gets its share of the way, 0 to 1, on every
/// screen refresh, and the caller turns that into positions with the mockup's easing. A move started under a
/// key replaces the one running under it.
final class Animator: NSObject {
    private struct Move {
        let id: Int
        let duration: Double
        var start: CFTimeInterval?
        let step: (Double) -> Void
        let done: (() -> Void)?
    }

    private var moves: [String: Move] = [:]
    private var link: CADisplayLink?
    private var nextID = 0

    func run(_ key: String, duration: Double, step: @escaping (Double) -> Void, done: (() -> Void)? = nil) {
        nextID += 1
        moves[key] = Move(id: nextID, duration: max(0.001, duration), start: nil, step: step, done: done)
        if link == nil {
            let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            link.add(to: .main, forMode: .common)
            self.link = link
        }
    }

    func cancel(_ key: String) {
        moves[key] = nil
    }

    func isRunning(_ key: String) -> Bool { moves[key] != nil }

    /// Ends the move under `key` at once where it was going (its last step, then its `done`), if one is running.
    func finish(_ key: String) {
        guard let move = moves[key] else { return }
        moves[key] = nil
        move.step(1)
        move.done?()
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        for key in Array(moves.keys) {
            guard var move = moves[key] else { continue }
            let start: CFTimeInterval
            if let s = move.start {
                start = s
            } else {
                start = now
                move.start = now
                moves[key] = move
            }
            let k = min(1, (now - start) / move.duration)
            move.step(k)
            // The step may have replaced or cancelled this move.
            guard moves[key]?.id == move.id else { continue }
            if k >= 1 {
                moves[key] = nil
                move.done?()
            }
        }
        if moves.isEmpty {
            self.link?.invalidate()
            self.link = nil
        }
    }
}
