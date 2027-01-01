import EditionsCore
import Observation
import SwiftUI

/// Everything that moves on the edition and in a story, following the mockup's logic (edition-logic.js) step
/// for step. The positions come from EditionsCore's `Motion`; this holds where things are and plays the
/// moves:
///
/// - The edition: a finger moving sideways drags the cards along their arc (`dx`) and fades in the next
///   story's photo (`p`); letting go past 30% of the screen, or flicking, finishes the move (`commit`), less
///   springs back. Tapping a side card moves to it. Photos drift slowly and the edition moves to a story's
///   next photo every 8 seconds.
/// - Opening: swiping up on the card pulls the story open under the finger (`op`), as does tapping it. The
///   card stretches to fill the screen and the story is drawn up inside it.
/// - Reading (`sy`, the story's scroll): scrolling up into the room above the first card folds the story back
///   into its card; at the top the reader is on the edition. Sideways swipes move to the next or previous
///   story, ending on the edition. The Rabbit Hole lands in the middle of the screen (the swipe that carried
///   it there stops; the next one goes on), and reading on past it fades to black and lands on the edition's
///   next story; one swipe on from where it lands is enough.
@Observable
final class EditionMotion {
    let store: EditionStore

    init(store: EditionStore) {
        self.store = store
    }

    // MARK: - The screen

    private(set) var screen = ScreenSize.mockup
    private(set) var safeTop: Double = 47

    /// The phone's screen, and the room the clock and camera take at its top.
    func setScreen(_ size: ScreenSize, safeTop top: Double) {
        if size != screen { screen = size }
        if top != safeTop { safeTop = top }
        start()
    }

    /// The story's column scrolls in the part of the screen below the clock (so SwiftUI adds no room above
    /// it), drawing over it: a point `c` down the column is `colTop + c - sy` from the top of the screen.
    /// Positions in `layout` are kept as the mockup measures them, already moved down by `colTop`, so
    /// one of them is on screen at its value less `sy`.
    var colTop: Double { safeTop }
    /// The room above the story's first card in its column.
    var leadSpace: Double { storyTop + lead - colTop }
    /// Stories start at the mockup's 56 points from the top, or just under the clock and the camera; one down The
    /// Rabbit Hole starts lower, under the small card that says so (`RabbitHoleBack`).
    var storyTop: Double { max(Motion.storyTop, safeTop + 8) + (inRabbitHole ? Self.rabbitHoleRoom : 0) }
    /// The small "Down The Rabbit Hole" card's height, and the room it takes above the story's first card.
    static let rabbitHoleCard: Double = 62
    static let rabbitHoleRoom: Double = rabbitHoleCard + 10
    /// The story open was opened from The Rabbit Hole (or a link in a story): it has no place in the edition.
    var inRabbitHole: Bool { story != nil && storyIndex == nil }
    /// The room above a story's first card (the mockup's tl().open).
    var lead: Double { Motion.lead(screen, top: storyTop) }

    // MARK: - The edition

    var stories: [Story] { store.stories }
    var count: Int { store.stories.count }
    /// The story in the middle of the edition, or `count` for its end.
    var idx: Int {
        get { store.page }
        set { store.turn(to: newValue) }
    }

    /// The story being swiped to, how far (0–1), and where the finger has dragged the cards.
    private(set) var to: Int?
    private(set) var p: Double = 0
    private(set) var dx: Double = 0
    private(set) var dragging = false
    /// The pose of the photo coming in.
    private(set) var inPose: Motion.Pose?

    /// Which of the story's photos is showing on the edition, and each photo's pose. `snapPhotos`: the next
    /// pose change jumps rather than drifts.
    private(set) var photo = 0
    private(set) var poses: [Int: Motion.Pose] = [:]
    private(set) var snapPhotos = false
    /// Stories the reader has gone past, for the progress line.
    private(set) var passed: Set<String> = []

    /// The story open on the iPad's landscape layout (`PadScreen`), and the photo in its window: what a feedback
    /// note is about there.
    struct PadOpen {
        var story: Story
        /// The photo in the story's window.
        var photo: Int
        /// The open space above the story card, while the lead photo is there as the story opens (feedback #166).
        var opening: PadRect? = nil
        /// The photo open in gallery mode (feedback #113): which, its zoom and move.
        var gallery: PadGalleryView? = nil
        /// The photo on screen: gallery mode's while it's open, otherwise the one in the window. Gallery mode
        /// keeps its own, so once it's closed a note or a reframe is about the window's photo again (feedback
        /// #143: the reframe screen showed the photo last opened in gallery mode, not the one in the window).
        var shown: Int { gallery?.photo ?? photo }
        /// Where the photo on screen has its subject, if that's not its break's window.
        var shownOpening: PadRect? { shown == 0 ? opening : nil }
    }
    struct PadGalleryView {
        var photo: Int
        var zoom: Double
        var x: Double
        var y: Double
    }
    @ObservationIgnored var padReading: PadOpen?
    /// The story the iPad shows (`PadScreen`): a story's layer reports its photo and reading only while it's
    /// the one, since one sliding away as the story changes still scrolls and moves its photos' breaks
    /// (feedback #115–#117: it took its story back, then cleared it as it went).
    @ObservationIgnored var padStoryID: String?
    /// A video plays in the story's window: a swipe sideways there is the video's controls', not back to the
    /// edition.
    @ObservationIgnored var padVideoPlaying = false
    /// A feedback note is open: the iPad's arrow keys are left to it (`PadKeys`).
    var noteOpen = false
    @ObservationIgnored private var leg: (k: Int, from: Motion.Pose, to: Motion.Pose, at: Date)?
    @ObservationIgnored private var rng = SystemRandomNumberGenerator()
    private let animator = Animator()
    @ObservationIgnored private var driftTimer: Timer?
    @ObservationIgnored private var rotateTimer: Timer?
    /// When the finger last let go of a swipe: taps just after one are the swipe ending, not taps.
    @ObservationIgnored private var lastDrag = Date.distantPast

    /// The black over everything after a story, and whether it changes at once (rather than fading).
    private(set) var black: Double = 0
    private(set) var blackSnap = false

    /// Starts the photos drifting and rotating.
    func start() {
        guard driftTimer == nil else { return }
        if poses[photo] == nil, let pose = newPose(idx, photo) {
            poses[photo] = pose
            snapPhotos = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                self?.snapPhotos = false
                self?.step()
            }
        }
        driftTimer = Timer.scheduledTimer(withTimeInterval: Motion.driftSeconds, repeats: true) { [weak self] _ in
            self?.step()
        }
        rotateTimer = Timer.scheduledTimer(withTimeInterval: Motion.rotateSeconds, repeats: true) { [weak self] _ in
            self?.rotate()
        }
    }

    /// A new edition is on screen: its first story, still.
    func reset() {
        animator.cancel("swipe")
        animator.cancel("open")
        animator.cancel("scroll")
        animator.cancel("storySwipe")
        closeStory()
        to = nil
        p = 0
        dx = 0
        dragging = false
        inPose = nil
        photo = 0
        leg = nil
        passed = []
        snapPhotos = true
        poses = [:]
        if let pose = newPose(idx, 0) { poses[0] = pose }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
            self?.snapPhotos = false
            self?.step()
        }
    }

    /// A fresh pose for photo `k` of story `i`.
    private func newPose(_ i: Int, _ k: Int) -> Motion.Pose? {
        guard stories.indices.contains(i), stories[i].imgs.indices.contains(k) else { return nil }
        let s = stories[i]
        // As it's shown on the edition (a grid's portrait alone, feedback #9).
        let frame = Framing.shown(PhotoLab.shared.photo(s.imgs[k]), on: screen)
        return Motion.drift(quiet: s.isQuiet, from: nil, frame: frame, using: &rng)
    }

    /// The UI tests' `-still`: the photos hold still and don't move on, so the app settles between gestures.
    /// (The tests wait for the app to stop moving before each step, and the drift never stops.)
    private static let still = ProcessInfo.processInfo.arguments.contains("-still")

    /// Moves the photo showing on to its next waypoint (every `driftSeconds`). While a story is open, the photo
    /// it opened on holds still, so it's the same when the reader comes back.
    func step() {
        guard !Self.still, stories.indices.contains(idx) else { return }
        if story != nil, poses[photo] != nil { return }
        let s = stories[idx], k = photo
        guard s.imgs.indices.contains(k) else { return }
        let from = driftNow(k)
        let next = Motion.drift(quiet: s.isQuiet, from: poses[k], frame: Framing.shown(PhotoLab.shared.photo(s.imgs[k]), on: screen),
                                using: &rng)
        poses[k] = next
        leg = (k: k, from: from ?? next, to: next, at: Date())
    }

    /// Where photo `k` is right now: part way along its current leg.
    private func driftNow(_ k: Int) -> Motion.Pose? {
        guard let to = poses[k] else { return nil }
        guard let leg, leg.k == k, leg.to == to, !snapPhotos else { return to }
        return leg.from.toward(to, Date().timeIntervalSince(leg.at) / Motion.driftSeconds)
    }

    /// The edition moves to the story's next photo (every `rotateSeconds`), crossfading.
    func rotate() {
        guard !Self.still, stories.indices.contains(idx), isIdle else { return }
        let s = stories[idx]
        guard s.imgs.count >= 2 else { return }
        let k = (photo + 1) % s.imgs.count
        snapPhotos = true
        poses[k] = newPose(idx, k)
        photo = k
        leg = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
            self?.snapPhotos = false
            self?.step()
        }
    }

    // MARK: - Swiping on the edition

    private enum DragAxis { case sideways, up, ignored }
    @ObservationIgnored private var axis: DragAxis?

    /// The finger let go of a swipe a moment ago.
    var recentDrag: Bool { Date().timeIntervalSince(lastDrag) < 0.35 }

    /// Nothing is moving on the edition: the card in the middle and its buttons can be used.
    var isIdle: Bool { to == nil && !dragging && story == nil && black == 0 }

    /// The edition's links and end-card buttons work (not mid-swipe, not just after one).
    var canUseEdition: Bool { isIdle && !recentDrag }

    /// The finger has moved `translation` since it went down on the edition.
    func editionDragChanged(_ translation: CGSize) {
        let tx = Double(translation.width), ty = Double(translation.height)
        if axis == nil {
            let way = Motion.swipeAxis(tx: tx, ty: ty)
            // A sideways swipe while the last one is still landing: that one ends where it was going at once, and
            // this one carries on from there, so the reader can swipe through the edition without waiting (the
            // owner, Dec. 6, 2026, feedback #35).
            if way == .sideways, animator.isRunning("swipe"), story == nil, black == 0 {
                animator.finish("swipe")
            }
            let busy = animator.isRunning("swipe") || animator.isRunning("open") || black > 0
                || (story != nil && phase != .drag)
            if busy {
                axis = .ignored
            } else {
                switch way {
                // Only a clearly upward swipe on a story's card opens it (feedback #56, #58).
                case .up: axis = idx < count ? .up : .ignored
                case .down: axis = .ignored
                case .sideways: axis = .sideways
                }
            }
        } else if axis == .up, phase == .drag, Motion.turnsSideways(tx: tx, ty: ty) {
            // It was a swipe across after all: the story it had started to open closes, and the cards follow
            // the finger.
            closeStory()
            axis = .sideways
        }
        switch axis {
        case .up: dragOpen(-ty)
        case .sideways: dragSideways(tx)
        default: break
        }
    }

    func editionDragEnded(_ translation: CGSize, velocity: CGSize) {
        let was = axis
        axis = nil
        // Any drag, even one that did nothing, ends with the finger lifting: not a tap on the card.
        if was != nil { lastDrag = Date() }
        switch was {
        case .up:
            releaseOpen(flick: Double(velocity.height) < -Motion.openFlickSpeed)
        case .sideways:
            let vx = Double(velocity.width)
            let flick = abs(vx) > Motion.flickSpeed && (vx < 0) == (dx < 0)
            if let target = to, p > Motion.commitAt || flick {
                commit(target, fromRest: false)
            } else if to != nil || dx != 0 {
                snapBack()
            }
        default: break
        }
    }

    /// The drag stopped without ending (the system took the touch): let go where it is.
    func editionDragCancelled() {
        guard axis != nil else { return }
        editionDragEnded(.zero, velocity: .zero)
    }

    private func dragSideways(_ tx: Double) {
        let target = tx < 0 ? idx + 1 : idx - 1
        dragging = true
        if target < 0 || target > count {
            // Nothing that way: the cards give a little and come back.
            dx = tx * 0.25
            p = 0
            to = nil
            inPose = nil
            return
        }
        if to != target { inPose = newPose(target, 0) }
        to = target
        dx = tx
        p = Motion.clamp(abs(tx) / screen.width, 0, 1)
    }

    /// Finishes the move to `target`: the cards carry on along their arc and its photo fades all the way in.
    func commit(_ target: Int, fromRest: Bool) {
        let dir: Double = target > idx ? 1 : -1
        if dir > 0, stories.indices.contains(idx) { passed.insert(stories[idx].id) }
        if inPose == nil { inPose = newPose(target, 0) }
        to = target
        dragging = true
        let d0 = dx, p0 = p, toDx = -dir * screen.width
        animator.run("swipe", duration: Motion.swipeDuration(from: d0, to: toDx, width: screen.width), step: { [weak self] k in
            guard let self else { return }
            let e = fromRest ? Motion.ease(k) : Motion.easeOut(k)
            self.dx = d0 + (toDx - d0) * e
            self.p = p0 + (1 - p0) * e
        }, done: { [weak self] in
            guard let self else { return }
            let pose = self.inPose
            self.snapPhotos = true
            self.idx = target
            self.to = nil
            self.p = 0
            self.dx = 0
            self.dragging = false
            self.photo = 0
            self.poses = [:]
            if let pose { self.poses[0] = pose }
            self.inPose = nil
            self.leg = nil
            self.preload(around: target)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                self?.snapPhotos = false
                self?.step()
            }
        })
    }

    private func snapBack() {
        let d0 = dx, p0 = p
        animator.run("swipe", duration: Motion.swipeDuration(from: d0, to: 0, width: screen.width), step: { [weak self] k in
            guard let self else { return }
            let e = Motion.easeOut(k)
            self.dx = d0 * (1 - e)
            self.p = p0 * (1 - e)
        }, done: { [weak self] in
            guard let self else { return }
            self.dragging = false
            self.to = nil
            self.inPose = nil
            self.dx = 0
            self.p = 0
        })
    }

    /// Tapping a side card: one story along.
    func go(_ dir: Int) {
        let target = idx + dir
        guard target >= 0, target <= count, isIdle, axis == nil, !recentDrag, !animator.isRunning("swipe") else { return }
        inPose = newPose(target, 0)
        commit(target, fromRest: true)
    }

    /// Back to the edition's first story ("Back to the first story" on its end card).
    func restart() {
        guard canUseEdition else { return }
        snapPhotos = true
        idx = 0
        photo = 0
        poses = [:]
        if let pose = newPose(0, 0) { poses[0] = pose }
        leg = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
            self?.snapPhotos = false
            self?.step()
        }
    }

    // MARK: - Opening a story

    enum Phase { case drag, opening, open, handoff }

    /// The story open (or opening), its place in the edition (nil for one opened from The Rabbit Hole), and
    /// how far open it is: 0 the edition card, 1 the story filling the screen.
    private(set) var story: Story?
    private(set) var storyIndex: Int?
    private(set) var phase: Phase?
    private(set) var op: Double = 0
    /// The story's scroll: `lead` with its first card at the top of the screen, 0 back at the edition.
    private(set) var sy: Double = 0
    /// The lead photo's pose, held from the edition so opening the story doesn't move it.
    private(set) var leadPose: Motion.Pose?
    /// Where the story's cards and The Rabbit Hole are in its column.
    private(set) var layout = StoryLayout()
    var position = ScrollPosition(y: 0)
    /// The Rabbit Hole is landing in the middle of the screen: for a moment the page doesn't scroll.
    private(set) var resting = false
    /// A story from The Rabbit Hole is opening from its edition card: its own photo is behind it, not the
    /// edition's.
    private(set) var relatedOpening = false
    /// A sideways swipe in the story.
    private(set) var swipe: Swipe?
    private(set) var swiping = false

    @ObservationIgnored private var needTop = false
    /// Picking up in the story: how far into its text to scroll once it's open and laid out (`resume`).
    @ObservationIgnored private var resumeTop: Double?
    @ObservationIgnored private var backReady = false
    @ObservationIgnored private var restArmed = false
    @ObservationIgnored private var restStory: String?
    @ObservationIgnored private var carrying = false
    /// The story photo last recorded as shown (`EditionStore.photoShown`).
    @ObservationIgnored private var shownPhoto: Int?

    struct Swipe {
        var to: Int?
        var story: Story?
        /// 1: to the next story (the finger moving left), -1: to the previous one.
        var dir: Double
        var dx: Double
        var pose: Motion.Pose?
    }

    /// Picking up in a story where the reader was (on their other device, or before the app closed): the
    /// story whose card is in front opens, and once its text is laid out it scrolls to `top`, a fraction of the
    /// text as `EditionStore.look` measures it (not quite to its end, which would read on to the next story).
    func resume(_ id: String, top: Double) {
        guard stories.indices.contains(idx), stories[idx].id == id, story == nil else { return }
        resumeTop = top > 0.01 ? min(top, 0.95) : nil
        openStory(idx)
        if story == nil { resumeTop = nil }
    }

    /// Picking up where the reader was: once the story is open and its column laid out to The Rabbit Hole,
    /// there (true when it scrolled).
    @discardableResult
    private func resumeLaidOut() -> Bool {
        guard let t = resumeTop, phase == .open, layout.end != nil,
              let first = layout.cards[0], let last = layout.textBottom else { return false }
        resumeTop = nil
        needTop = false
        let top = Double(first.minY)
        position.scrollTo(y: top + t * max(1, last - top))
        return true
    }

    /// Tapping the card (or Read): the story opens.
    func openStory(_ i: Int) {
        guard i == idx, i < count, isIdle, axis == nil, !recentDrag, !animator.isRunning("swipe") else { return }
        begin(i, phase: .opening)
        finishOpen(curve: Motion.ease)
    }

    private func begin(_ i: Int, phase: Phase) {
        // The photo stops drifting where it is, and the story opens on it.
        if let now = driftNow(photo) {
            poses[photo] = now
            snapPhotos = true
        }
        leg = nil
        leadPose = poses[0]
        story = stories[i]
        storyIndex = i
        self.phase = phase
        op = 0
        prepareColumn(at: 0)
        preload(around: i)
    }

    /// A fresh column for the story, to be scrolled to its first card; `sy` meanwhile.
    private func prepareColumn(at y: Double) {
        sy = y
        layout = StoryLayout()
        swipe = nil
        swiping = false
        resting = false
        restArmed = false
        carrying = false
        shownPhoto = nil
        backReady = false
        needTop = true
        resetPhotoStops()
        position = ScrollPosition(y: lead)
    }

    /// Swiping up on the edition pulls the story open under the finger.
    private func dragOpen(_ distance: Double) {
        if story == nil {
            guard idx < count else { return }
            begin(idx, phase: .drag)
        }
        op = Motion.clamp(distance / lead, 0, 1)
    }

    private func releaseOpen(flick: Bool) {
        guard story != nil, phase == .drag else { return }
        if op > Motion.openAt || flick {
            finishOpen(curve: Motion.easeOut)
        } else {
            let o0 = op
            animator.run("open", duration: Motion.openDuration(from: o0, to: 0, seconds: Motion.fallBackSeconds), step: { [weak self] k in
                self?.op = o0 * (1 - Motion.easeOut(k))
            }, done: { [weak self] in
                self?.closeStory()
            })
        }
    }

    private func finishOpen(curve: @escaping (Double) -> Double) {
        phase = .opening
        let o0 = op
        animator.run("open", duration: Motion.openDuration(from: o0, to: 1), step: { [weak self] k in
            self?.op = o0 + (1 - o0) * curve(k)
        }, done: { [weak self] in
            guard let self else { return }
            self.phase = .open
            self.relatedOpening = false
            self.op = 1
            self.sy = self.lead
            self.position.scrollTo(y: self.lead)
            self.resumeLaidOut()
        })
    }

    private func closeStory() {
        store.leaveStory()
        resumeTop = nil
        resetPhotoStops()
        story = nil
        storyIndex = nil
        phase = nil
        relatedOpening = false
        op = 0
        sy = 0
        swipe = nil
        swiping = false
        resting = false
        carrying = false
        layout = StoryLayout()
        snapPhotos = false
    }

    /// Fetches the first photos of the stories either side ahead of time, once this one's has come.
    func preload(around i: Int) {
        func lead(_ j: Int) -> URL? {
            guard stories.indices.contains(j), let src = stories[j].imgs.first?.src, !src.hasPrefix("demo:") else { return nil }
            return URL(string: src)
        }
        let front: URL? = lead(i)
        for url in [lead(i + 1), lead(i - 1)].compactMap({ $0 }) {
            Task {
                await ImageLoader.turn(url, after: front)
                _ = await ImageLoader.shared.image(url)
            }
        }
    }

    /// Down The Rabbit Hole: a story the app has opens in place of this one. Out of the black it's its edition
    /// card over its photo, as a card the reader has just tapped, and then it opens to its top as that card
    /// would (the owner, Dec. 10, 2026: "go to the story card as it looked in the edition version, right after
    /// you tapped it, so the user sees it expand"). Every way out leads back to the edition at the story the
    /// reader went down from.
    @discardableResult
    func openRelated(_ next: Story) -> Bool {
        guard story != nil, phase == .open, black == 0, !swiping else { return false }
        animator.cancel("scroll")
        blackSnap = false
        black = 1
        // Its photos are analyzed first, during the fade.
        Task { @MainActor in
            PhotoLab.shared.want(next.imgs, first: true)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.blackFadeSeconds) { [weak self] in
            guard let self, self.story != nil else { return }
            self.story = next
            self.storyIndex = nil
            self.leadPose = nil
            self.relatedOpening = true
            self.phase = .opening
            self.op = 0
            self.prepareColumn(at: 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                self?.black = 0
                DispatchQueue.main.asyncAfter(deadline: .now() + Motion.blackFadeSeconds + Motion.relatedHoldSeconds) {
                    [weak self] in
                    guard let self, self.relatedOpening, self.story?.id == next.id, self.phase == .opening else { return }
                    self.finishOpen(curve: Motion.ease)
                }
            }
        }
        return true
    }

    // MARK: - Reading

    /// The story's column has scrolled to `y` (from the top of its content).
    func scrolled(_ y: Double, contentHeight: Double) {
        guard let s = story else { return }
        // Within a point of the first card is at it: the scroll view stops on the screen's pixels, and a
        // fraction short would leave the card's heading hidden behind the stretching card.
        var y: Double = abs(y - lead) < 1 ? lead : y
        if needTop {
            if y == lead {
                needTop = false
            } else {
                if contentHeight >= lead + screen.height { position.scrollTo(y: lead) }
                return
            }
        }
        guard phase == .open || phase == .handoff else { return }
        if resumeLaidOut() { return }
        if phase == .open { y = rest(y) }
        sy = y
        guard phase == .open, !swiping else { return }
        op = Motion.clamp(y / lead, 0, 1)
        if gallery == nil {
            let k: Int = storyPhoto
            if k != shownPhoto, s.imgs.indices.contains(k) {
                shownPhoto = k
                store.photoShown(s.imgs[k], story: s.id, place: "story")
            }
        }
        if let first = layout.cards[0], let last = layout.textBottom {
            // The text on screen, as fractions of it: how far in the reader is, and what they could be reading.
            let top = Double(first.minY)
            let length: Double = max(1, last - top)
            store.look(s, top: (y - top) / length, bottom: (y + screen.height - top) / length)
        }
        if let end = layout.end {
            let top = Double(end.minY), height = Double(end.height)
            if Motion.pastTheEnd(scroll: y, endTop: top, endHeight: height) {
                nextFromStory()
                return
            }
            if y >= Motion.carryOnAt(endTop: top, height: height, on: screen, top: storyTop) {
                carryOn()
                return
            }
        }
        if y <= 0 && backReady {
            backToEdition()
        }
    }

    /// The reader let go part way into the room above the first card: the story settles open, or closes.
    func scrollStopped() {
        guard story != nil, phase == .open, !swiping else { return }
        let y = sy
        if y > 0 && y < lead {
            let target = Motion.settle(y, lead: lead)
            animator.run("scroll", duration: Motion.settleDuration(from: y, to: target, lead: lead), step: { [weak self] k in
                self?.position.scrollTo(y: y + (target - y) * Motion.ease(k))
            })
        }
    }

    /// The finger is on the story again: whatever it was settling into stops.
    /// The reader's finger is scrolling the story. Once it has, scrolling up past the top goes back to the
    /// edition. (Not before: a story opens at its first card, often without a scroll to say it's there, and
    /// nothing but the reader should close it.)
    func touchedStory() {
        animator.cancel("scroll")
        if phase == .open { backReady = true }
    }

    private func backToEdition() {
        animator.cancel("scroll")
        closeStory()
    }

    /// The Rabbit Hole's landing: reading on, the page stops as The Rabbit Hole reaches the middle of the
    /// screen, ending the swipe or fling that carried it there. It holds only for `Motion.restSeconds` (a tenth
    /// of a second, for the scroll view to let go), so the next swipe scrolls on at once (the owner, Dec. 6,
    /// 2026, feedback #53; it rested a second from round 30). Once each time it comes up from below the screen.
    private func rest(_ y: Double) -> Double {
        guard let s = story, let end = layout.end else { return y }
        let at = Motion.restAt(endTop: Double(end.minY), height: Double(end.height), on: screen, top: storyTop)
        if resting {
            if restStory == s.id {
                if abs(y - at) > 0.5 { position.scrollTo(y: at) }
                return at
            }
            resting = false
        }
        if y < Double(end.minY) - screen.height {
            restArmed = true
        } else if restArmed && y >= at && y < Double(end.maxY) {
            restArmed = false
            restStory = s.id
            resting = true
            position.scrollTo(y: at)
            DispatchQueue.main.asyncAfter(deadline: .now() + Motion.restSeconds) { [weak self] in
                self?.resting = false
            }
            return at
        }
        return y
    }

    /// Reading on past The Rabbit Hole: one swipe past where it lands carries the reader on, the screen fading to
    /// black, to the edition at the next story (the owner, Dec. 8, 2026; it took two or three swipes).
    private func carryOn() {
        guard !carrying else { return }
        carrying = true
        animator.cancel("scroll")
        blackSnap = false
        black = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.blackFadeSeconds) { [weak self] in
            guard let self, self.carrying, self.story != nil else { return }
            self.carrying = false
            self.nextFromStory()
        }
    }

    /// Which of the story's photos is behind it: photo k once the middle of card k passes the middle of the
    /// screen.
    var storyPhoto: Int {
        let half = screen.height / 2, y = sy
        let passed = layout.cards.filter { $0.key >= 1 && Double($0.value.midY) - y < half }
        let k = passed.keys.max() ?? 0
        return min(k, max(0, (story?.imgs.count ?? 1) - 1))
    }

    /// The story's photo fading to black past The Rabbit Hole.
    var storyPhotoAlpha: Double {
        guard let end = layout.end else { return 1 }
        return Motion.photoAlpha(scroll: sy, endTop: Double(end.minY), endHeight: Double(end.height))
    }

    /// The story's first card is hidden while it's drawn as the card stretching (in the room above it).
    var hideHead: Bool { phase != .open || sy < lead }

    // MARK: - Feedback

    /// The photo on screen, for a feedback note: the open story's (gallery mode's, or the one behind the text),
    /// or the edition's.
    func feedbackPhoto() -> Photo? {
        if store.onboardingOpen { return store.sampleShown?.story.imgs.first }
        if let r = padOpenNow {
            return r.story.imgs.indices.contains(r.shown) ? r.story.imgs[r.shown] : nil
        }
        if let s = story {
            let k: Int = gallery ?? storyPhoto
            return s.imgs.indices.contains(k) ? s.imgs[k] : nil
        }
        // The end card's scenery.
        if idx == count { return PadLayout.fits(screen) ? store.padEndPhoto(on: screen) : store.endPhoto }
        guard stories.indices.contains(idx) else { return nil }
        let s = stories[idx]
        // The iPad's edition shows each story's first photo (`PadEditionPhotos`); the phone's turns through them,
        // and its count could be past the end of the story on the iPad's screen, leaving no photo to reframe
        // (feedback #110: "Need to be able to reframe photos in the feedback pane for iPad").
        let k: Int = PadLayout.fits(screen) ? 0 : photo
        return s.imgs.indices.contains(k) ? s.imgs[k] : nil
    }

    /// The photo on screen to reframe by hand from a feedback note, and where it is: in a story, at its break,
    /// or on the edition.
    func feedbackReframe() -> ReframeTarget? {
        guard let p = feedbackPhoto() else { return nil }
        if store.onboardingOpen, let c = store.sampleShown {
            // Onboarding's photo fills the screen as the edition's does.
            return ReframeTarget(photo: p, inStory: false, storyID: c.story.id, editionID: store.editionID)
        }
        if let r = padOpenNow {
            return ReframeTarget(photo: p, inStory: true, storyID: r.story.id, editionID: store.editionID,
                                 opening: r.shownOpening)
        }
        let id: String = story?.id ?? (stories.indices.contains(idx) ? stories[idx].id : "")
        return ReframeTarget(photo: p, inStory: story != nil, storyID: id, editionID: store.editionID)
    }

    /// The story open on the iPad's landscape layout, while that's the layout on screen.
    private var padOpenNow: PadOpen? {
        PadLayout.fits(screen) ? padReading : nil
    }

    /// Onboarding's card on screen: the story, the kind of story it stands for, what the app made of it, the
    /// reader's answer, and its photo.
    private func onboardingLines() -> [FeedbackItem.Line] {
        var lines: [FeedbackItem.Line] = []
        let sample: [SampleCard] = store.sample
        guard let c = store.sampleShown, let at = sample.firstIndex(where: { $0.id == c.id }) else {
            let step: String = sample.isEmpty ? "getting stories" : "your editions"
            lines.append(.init(key: "Where", value: "onboarding, " + step))
            return lines
        }
        let s: Story = c.story
        let t = StoryTraits(store.withTopics(s))
        lines.append(.init(key: "Where", value: "onboarding, story \(at + 1) of \(sample.count)"))
        if let o = store.onboarding { lines.append(.init(key: "Onboarding", value: o.label)) }
        lines.append(.init(key: "Story", value: s.title))
        lines.append(.init(key: "Story id", value: s.id))
        if !s.link.isEmpty { lines.append(.init(key: "Link", value: s.link)) }
        lines += topicLines(s)
        lines.append(.init(key: "Stands for", value: c.slot?.rawValue ?? "a stand-in (none of its kind in the feed)"))
        let wire: String = t.wire ? ", wire" : ""
        lines.append(.init(key: "Topic and place", value: "\(t.topic.rawValue), \(t.place.rawValue)\(wire)"))
        if let r = store.rating(s) { lines.append(.init(key: "Answer", value: r.label)) }
        if let p = s.imgs.first {
            lines += photoLines(p, number: 0, of: s.imgs.count, pose: .still, zoom: 1, pan: .zero, storyShare: 0)
        }
        return lines
    }

    /// Where the app is, for a feedback note: the story and photo on screen, how the photo is framed and what
    /// part of it shows, the scroll, and gallery mode's zoom. Enough to find the case again and see why the
    /// photo was framed as it was.
    func feedbackContext() -> [FeedbackItem.Line] {
        // Who, when and which app are the note's own (FeedbackItem); these lines say where the app was.
        var lines: [FeedbackItem.Line] = []
        lines.append(.init(key: "Screen", value: "\(Int(screen.width)) x \(Int(screen.height)) points"))
        if store.onboardingOpen {
            lines += onboardingLines()
            return lines
        }
        lines.append(.init(key: "Edition", value: store.title))
        // Where the reader's place came from: this device, or their other one (docs/device-sync.md).
        lines.append(.init(key: "Sync", value: store.syncLine))
        lines.append(.init(key: "Feed", value: store.feedLine))
        if PadLayout.fits(screen) {
            lines += padLines()
            return lines
        }
        if let s = story {
            let k: Int = gallery ?? storyPhoto
            lines.append(.init(key: "Where", value: gallery != nil ? "gallery mode" : "reading a story"))
            lines.append(.init(key: "Story", value: s.title))
            lines.append(.init(key: "Story id", value: s.id))
            if !s.link.isEmpty { lines.append(.init(key: "Link", value: s.link)) }
            lines += topicLines(s)
            lines.append(.init(key: "Scroll", value: "\(Int(sy)) (first card at \(Int(lead)))"))
            if let r = store.readingSummary(s) { lines.append(.init(key: "Reading", value: r)) }
            if let w = store.whyLine(s) { lines.append(.init(key: "Why this story", value: w)) }
            if let stop = stopHere { lines.append(.init(key: "At the stop of photo", value: "\(stop + 1)")) }
            if s.imgs.indices.contains(k) {
                let pose: Motion.Pose = (k == 0 ? leadPose : nil) ?? .still
                let zoom: Double = gallery == k ? galleryZoom : 1
                let pan: CGSize = gallery == k ? galleryPan : .zero
                let share: Double = k == 0 ? leadPhotoShare : 1
                lines += photoLines(s.imgs[k], number: k, of: s.imgs.count, pose: pose, zoom: zoom, pan: pan,
                                    storyShare: share, gallery: gallery == k)
            }
        } else if stories.indices.contains(idx) {
            let s = stories[idx]
            lines.append(.init(key: "Where", value: "the edition, story \(idx + 1) of \(count)"))
            lines.append(.init(key: "Story", value: s.title))
            lines.append(.init(key: "Story id", value: s.id))
            if let r = store.readingSummary(s) { lines.append(.init(key: "Reading", value: r)) }
            if let w = store.whyLine(s) { lines.append(.init(key: "Why this story", value: w)) }
            if !s.link.isEmpty { lines.append(.init(key: "Link", value: s.link)) }
            lines += topicLines(s)
            if s.imgs.indices.contains(photo) {
                let pose: Motion.Pose = driftNow(photo) ?? .still
                lines += photoLines(s.imgs[photo], number: photo, of: s.imgs.count, pose: pose, zoom: 1, pan: .zero,
                                    storyShare: 0)
            }
        } else {
            lines.append(.init(key: "Where", value: "the end of the edition"))
            if let end = store.endPhoto {
                lines.append(.init(key: "Scenery", value: "the day's scenery for this edition, from the art bank"))
                lines += photoLines(end, number: 0, of: 1, pose: .still, zoom: 1, pan: .zero, storyShare: 0)
            }
            if let plan = store.endPlan() {
                let could: String = plan.candidates.map(\.rawValue).joined(separator: ", ")
                lines.append(.init(key: "Surprise", value: (plan.surprise?.rawValue ?? "none")
                    + (plan.heldOut ? " (held out)" : "") + "; could have been: " + (could.isEmpty ? "none" : could)))
            }
        }
        return lines
    }

    /// How much of a photo from adn.com had come when the note was made (feedback #187).
    private static func came(_ p: Photo) -> String? {
        guard p.src.hasPrefix("http"), let url = URL(string: p.src) else { return nil }
        if PhotoMemory.image(url) != nil || ImageLoader.has(url) { return "the photo" }
        return PhotoMemory.image(PhotoMemory.small(url)) != nil ? "a small one, the photo still to come" : "not yet"
    }

    /// A photo's part of a feedback note: which it is, the region the framing keeps in view, the framing, and
    /// the part of the photo on screen (as fractions of it, so it can be compared with the region).
    private func photoLines(_ photo: Photo, number k: Int, of n: Int, pose: Motion.Pose, zoom: Double,
                            pan: CGSize, storyShare: Double, gallery inGallery: Bool = false) -> [FeedbackItem.Line] {
        let p: Photo = PhotoLab.shared.photo(photo)
        // What's on screen: a grid's portrait alone on the edition, until the story's card is halfway over it
        // (it fades to the whole grid, which holds still); otherwise the photo's framing.
        let edition: PhotoFrame? = Framing.editionFrame(p, on: screen)
        let portrait: Bool = edition != nil && !inGallery && storyShare < 0.5
        let f: PhotoFrame = portrait ? (edition ?? Framing.frame(p, on: screen))
                                     : Framing.frame(p, on: screen).placed(storyShare: storyShare)
        let held: Motion.Pose = edition == nil || portrait ? pose : .still
        let r = p.region
        var out: [FeedbackItem.Line] = []
        out.append(.init(key: "Photo", value: "\(k + 1) of \(n), \(Int(p.width)) x \(Int(p.height)), \(p.kind)"))
        out.append(.init(key: "Photo source", value: p.src))
        if let come = Self.came(p) { out.append(.init(key: "On the phone", value: come)) }
        // Why it's framed as it is: what the analysis found and decided, then the framing's own choices.
        let analysis: String = p.why.isEmpty ? (p.src.hasPrefix("http") ? "not analyzed yet: framed on its middle"
                                                                         : "made-up photo: its region is set by hand")
                                             : p.why.joined(separator: "; ")
        out.append(.init(key: "Analysis", value: analysis))
        out.append(.init(key: "Framing reasons", value: Framing.reasons(p, on: screen).joined(separator: "; ")))
        let region: String = "x \(Self.f2(r.x0))-\(Self.f2(r.x1)), y \(Self.f2(r.y0))-\(Self.f2(r.y1))"
        out.append(.init(key: "Region kept in view", value: region))
        if let ax = p.anchorX, let ay = p.anchorY {
            out.append(.init(key: "Subject at", value: "x \(Self.f2(ax)), y \(Self.f2(ay)), solo \(p.solo)"))
        }
        let how: String = f.fillsScreen ? "fills the screen" : f.whole ? "on black" : "over a blurred copy"
        let framing: String = "scale \(Self.f3(f.scale)), at \(Int(f.x)), \(Int(f.y)), \(Int(f.width)) x \(Int(f.height)), \(how)"
        out.append(.init(key: "Framing", value: framing))
        // The photo on screen: its frame, scaled about its middle and moved by the drift, then gallery mode's
        // zoom about the middle of the screen and move.
        let W: Double = screen.width, H: Double = screen.height
        var w: Double = f.width * held.s
        var h: Double = f.height * held.s
        var x: Double = f.x + f.width / 2 - w / 2 + held.x
        var y: Double = f.y + f.height / 2 - h / 2 + held.y
        x = W / 2 + (x - W / 2) * zoom + Double(pan.width)
        y = H / 2 + (y - H / 2) * zoom + Double(pan.height)
        w *= zoom
        h *= zoom
        var x0: Double = max(0, -x / w), x1: Double = min(1, (W - x) / w)
        var y0: Double = max(0, -y / h), y1: Double = min(1, (H - y) / h)
        // A crop's part, as fractions of the whole photo.
        if let c = Photo.box(f.crop) {
            let what: String = portrait ? "the grid's portrait, on the edition" : "the picture inside plain bars"
            out.append(.init(key: "Crop", value: "x \(Self.f3(c.x0))-\(Self.f3(c.x1)), y \(Self.f3(c.y0))-\(Self.f3(c.y1)) (\(what))"))
            let cw: Double = c.x1 - c.x0, ch: Double = c.y1 - c.y0
            x0 = c.x0 + x0 * cw
            x1 = c.x0 + x1 * cw
            y0 = c.y0 + y0 * ch
            y1 = c.y0 + y1 * ch
        }
        let shown: String = "x \(Self.f3(x0))-\(Self.f3(x1)), y \(Self.f3(y0))-\(Self.f3(y1))"
        out.append(.init(key: "Part of the photo on screen", value: shown))
        if zoom != 1 || pan != .zero {
            out.append(.init(key: "Gallery", value: "zoom \(Self.f2(zoom)), moved \(Int(pan.width)), \(Int(pan.height))"))
        }
        if !p.caption.isEmpty { out.append(.init(key: "Caption", value: p.caption)) }
        return out
    }

    /// Where the app was on the iPad's landscape layout: the story open, or the edition's card in front.
    private func padLines() -> [FeedbackItem.Line] {
        var lines: [FeedbackItem.Line] = [.init(key: "Layout", value: "the iPad's, in landscape")]
        if let r = padReading {
            let s: Story = r.story
            lines.append(.init(key: "Where", value: r.gallery == nil ? "reading a story" : "gallery mode"))
            lines.append(.init(key: "Story", value: s.title))
            lines.append(.init(key: "Story id", value: s.id))
            if !s.link.isEmpty { lines.append(.init(key: "Link", value: s.link)) }
            lines += topicLines(s)
            if let rs = store.readingSummary(s) { lines.append(.init(key: "Reading", value: rs)) }
            if s.imgs.indices.contains(r.shown) {
                lines += padPhotoLines(s.imgs[r.shown], number: r.shown, of: s.imgs.count, inStory: true)
            }
            if let g = r.gallery {
                lines.append(.init(key: "Gallery", value: "the photo whole on the screen, zoom \(Self.f2(g.zoom)), "
                                   + "moved \(Int(g.x)), \(Int(g.y))"))
            }
        } else if stories.indices.contains(idx) {
            let s: Story = stories[idx]
            lines.append(.init(key: "Where", value: "the edition, story \(idx + 1) of \(count)"))
            lines.append(.init(key: "Story", value: s.title))
            lines.append(.init(key: "Story id", value: s.id))
            if let rs = store.readingSummary(s) { lines.append(.init(key: "Reading", value: rs)) }
            if let w = store.whyLine(s) { lines.append(.init(key: "Why this story", value: w)) }
            if !s.link.isEmpty { lines.append(.init(key: "Link", value: s.link)) }
            lines += topicLines(s)
            if let p = s.imgs.first {
                lines += padPhotoLines(p, number: 0, of: s.imgs.count, inStory: false)
            }
        } else {
            lines.append(.init(key: "Where", value: "the end of the edition"))
            if let end = store.padEndPhoto(on: screen) {
                lines += padPhotoLines(end, number: 0, of: 1, inStory: false)
            }
        }
        return lines
    }

    /// The sections a story is published to and its tags, where the story service has said them.
    private func topicLines(_ story: Story) -> [FeedbackItem.Line] {
        let s: Story = store.withTopics(story)
        var out: [FeedbackItem.Line] = []
        if !s.sections.isEmpty { out.append(.init(key: "Sections", value: s.sections.joined(separator: ", "))) }
        if !s.tags.isEmpty { out.append(.init(key: "Tags", value: s.tags.joined(separator: ", "))) }
        return out
    }

    /// A photo's part of a feedback note on the iPad: the region kept in view and the iPad's framing of it,
    /// behind the edition (subject left of the deck) or behind the story (covering the screen, its subject in
    /// the story's window).
    private func padPhotoLines(_ photo: Photo, number k: Int, of n: Int, inStory: Bool) -> [FeedbackItem.Line] {
        let p: Photo = PhotoLab.shared.photo(photo)
        let pad = PadLayout(screen: screen)
        let box: ScreenSize = screen
        let opening: PadRect? = padReading?.shownOpening
        let w: PadRect = opening ?? pad.window
        let f: PhotoFrame = PadFraming.frame(p, box: box, open: inStory ? w : pad.editionOpen, inStory: inStory)
        let r = p.region
        var out: [FeedbackItem.Line] = []
        out.append(.init(key: "Photo", value: "\(k + 1) of \(n), \(Int(p.width)) x \(Int(p.height)), \(p.kind)"))
        out.append(.init(key: "Photo source", value: p.src))
        if let come = Self.came(p) { out.append(.init(key: "On the phone", value: come)) }
        let analysis: String = p.why.isEmpty ? (p.src.hasPrefix("http") ? "not analyzed yet: framed on its middle"
                                                                         : "made-up photo: its region is set by hand")
                                             : p.why.joined(separator: "; ")
        out.append(.init(key: "Analysis", value: analysis))
        if let h = p.hand(inPadStory: inStory) { out.append(.init(key: "Framed by hand", value: h.line)) }
        let region: String = "x \(Self.f2(r.x0))-\(Self.f2(r.x1)), y \(Self.f2(r.y0))-\(Self.f2(r.y1))"
        out.append(.init(key: "Region kept in view", value: region))
        var how: String = inStory ? "over a blurred copy" : "subject left of the deck, a blurred copy past the photo"
        if f.whole {
            how = inStory ? "whole in the story's window, on black" : "whole, on black"
        } else if f.fillsScreen {
            how = "fills the screen"
        }
        let spot: String = opening == nil ? "the story's window" : "the space above the story card"
        let place: String = inStory ? ", subject centered on \(spot) (\(Int(w.x)), \(Int(w.y)), "
            + "\(Int(w.width)) x \(Int(w.height)))" : ""
        out.append(.init(key: "iPad framing", value: "scale \(Self.f3(f.scale)), at \(Int(f.x)), \(Int(f.y)), "
            + "\(Int(f.width)) x \(Int(f.height)), \(how)\(place)"))
        // The part of the photo in view: in the window, or left of the deck.
        let left: Double = inStory ? w.x : 0
        let right: Double = inStory ? w.maxX : pad.deckLeft
        let top: Double = inStory ? w.y : 0
        let bottom: Double = inStory ? w.maxY : box.height
        var x0: Double = max(0, (left - f.x) / f.width), x1: Double = min(1, (right - f.x) / f.width)
        var y0: Double = max(0, (top - f.y) / f.height), y1: Double = min(1, (bottom - f.y) / f.height)
        if let c = Photo.box(f.crop) {
            let cw: Double = c.x1 - c.x0, ch: Double = c.y1 - c.y0
            x0 = c.x0 + x0 * cw
            x1 = c.x0 + x1 * cw
            y0 = c.y0 + y0 * ch
            y1 = c.y0 + y1 * ch
        }
        out.append(.init(key: inStory ? "Part of the photo in the window" : "Part of the photo left of the deck",
                         value: "x \(Self.f3(x0))-\(Self.f3(x1)), y \(Self.f3(y0))-\(Self.f3(y1))"))
        if !p.caption.isEmpty { out.append(.init(key: "Caption", value: p.caption)) }
        return out
    }

    private static func f2(_ v: Double) -> String { String(format: "%.2f", v) }
    private static func f3(_ v: Double) -> String { String(format: "%.3f", v) }

    #if DEBUG
    /// For the UI tests' failure messages: where the motion is.
    var debugState: String {
        let ph: String = phase.map { "\($0)" } ?? "none"
        let at: String = storyIndex.map { String($0) } ?? "-"
        let stop: String = stopHere.map { String($0) } ?? "-"
        let shown: String = gallery.map { String($0) } ?? "-"
        let first: String = "phase \(ph), story \(at), sy \(String(format: "%.2f", sy)), lead \(String(format: "%.2f", lead)), "
        let second: String = "waiting for the first card \(needTop), idle \(isIdle), page \(idx), "
        let third: String = "photo stop \(stop), gallery \(shown), zoom \(String(format: "%.2f", galleryZoom))"
        return first + second + third
    }
    #endif

    /// The card stretching between the edition and the story: as the story opens (following `op`), and as the
    /// reader scrolls up into the room above its first card, where it folds back into its edition card.
    var window: Motion.Window? {
        guard story != nil, let phase else { return nil }
        switch phase {
        case .drag, .opening:
            return Motion.window(op, bottom: screen.height + 40, on: screen, top: storyTop)
        case .open:
            guard sy < lead else { return nil }
            let first: Double = layout.cards[0].map { Double($0.height) } ?? screen.height
            let bottom: Double = min(screen.height + 40, storyTop + first)
            return Motion.window(Motion.clamp(sy / lead, 0, 1), bottom: bottom, on: screen, top: storyTop)
        case .handoff:
            return nil
        }
    }

    /// Where a part of the story's column is (from the column's top); kept moved down by `colTop`.
    func report(_ part: StoryLayout.Part, _ columnFrame: CGRect) {
        let frame = columnFrame.offsetBy(dx: 0, dy: colTop)
        switch part {
        case .card(let k): if layout.cards[k] != frame { layout.cards[k] = frame }
        case .gap(let k): if layout.gaps[k] != frame { layout.gaps[k] = frame }
        case .end: if layout.end != frame { layout.end = frame }
        }
        if resumeTop != nil { resumeLaidOut() }
    }

    /// How tall photo `k`'s caption is.
    func reportCaption(_ k: Int, height: Double) {
        if layout.captions[k] != height { layout.captions[k] = height }
    }

    // MARK: - Photo stops and gallery mode (the owner, Dec. 5, 2026)

    /// Reading on, each photo's caption stops near the bottom of the screen and holds there while the story
    /// keeps scrolling up past it, momentum and all (the owner, Dec. 6, 2026, feedback #33 and #34: before, the
    /// page landed there and paused a second). Wherever a photo has room on the screen, a pinch, or a tap on the
    /// photo anywhere, opens gallery mode (`gallery`, feedback #38): the text goes, the caption stays at the
    /// bottom of the screen (feedback #40), the photo can be zoomed and moved, and a small X brings the text
    /// back.
    private(set) var gallery: Int?
    /// The photo in gallery mode: zoomed about the middle of the screen, then moved.
    var galleryZoom: Double = 1
    var galleryPan: CGSize = .zero
    /// Each photo's stop: the scroll position at which its caption lands.
    var photoStops: [Int: Double] {
        var out: [Int: Double] = [:]
        for (k, gap) in layout.gaps {
            let h: Double = layout.captions[k] ?? 80
            out[k] = Motion.photoStop(gapTop: Double(gap.minY), captionHeight: h, on: screen)
        }
        return out
    }

    /// The photo whose caption is held at its stop, if any: from a little before the page reaches the stop until
    /// the next card comes up to the caption.
    var stopHere: Int? {
        guard story != nil, phase == .open else { return nil }
        for (k, y) in photoStops {
            let gap: Double = layout.gaps[k].map { Double($0.height) } ?? 0
            let caption: Double = layout.captions[k] ?? 80
            let held: Double = max(40, gap - caption - Motion.captionFollow)
            if sy > y - 40 && sy < y + held { return k }
        }
        return nil
    }

    /// The photo with room on the screen for a pinch: the one whose gap shows the most of it, over at least
    /// `Motion.galleryRoom` points (feedback #38: before, only while its caption held).
    var photoWithRoom: Int? {
        guard story != nil, phase == .open else { return nil }
        var best: (k: Int, room: Double)?
        for (k, gap) in layout.gaps {
            let top: Double = max(0, Double(gap.minY) - sy)
            let bottom: Double = min(screen.height, Double(gap.maxY) - sy)
            let room: Double = bottom - top
            if room >= Motion.galleryRoom, room > (best?.room ?? 0) { best = (k, room) }
        }
        return best?.k
    }

    /// Gallery mode for photo `k`: the text fades away and the photo can be zoomed and moved. Opened with a tap
    /// (`wholeWidth`), a photo wider than the screen then zooms out to the screen's width, in the middle of it,
    /// to be zoomed and moved from there (the owner, Dec. 6, 2026, feedback #39); a pinch zooms it as it goes.
    func openGallery(_ k: Int, wholeWidth: Bool = false) {
        guard let s = story, phase == .open, !swiping, gallery == nil, s.imgs.indices.contains(k) else { return }
        galleryZoom = 1
        galleryPan = .zero
        withAnimation(.easeInOut(duration: 0.25)) {
            gallery = k
        }
        guard wholeWidth, let g = galleryPhoto() else { return }
        let W: Double = screen.width, H: Double = screen.height
        let f = g.frame
        let w: Double = f.width * g.pose.s
        guard w > W + 0.5 else { return }
        let z: Double = clampedZoom(W / w)
        // The photo's middle, zoomed about the middle of the screen, moved to the middle of the screen.
        let cx: Double = W / 2 + (f.x + f.width / 2 + g.pose.x - W / 2) * z
        let cy: Double = H / 2 + (f.y + f.height / 2 + g.pose.y - H / 2) * z
        withAnimation(.easeInOut(duration: 0.45)) {
            galleryZoom = z
            galleryPan = CGSize(width: W / 2 - cx, height: H / 2 - cy)
        }
    }

    /// The X: the photo goes back to its framing and the text comes back; scrolling and swipes work again.
    func closeGallery() {
        guard gallery != nil else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            galleryZoom = 1
            galleryPan = .zero
            gallery = nil
        }
    }

    /// Two fingers on the story (`StoryPinch`, over the text and gallery mode alike, so one pinch carries on
    /// from one to the other). Where a photo's caption is held at its stop, or a photo has room on the screen
    /// (feedback #38), a pinch opens gallery mode and zooms the photo at once, no tap needed (the owner,
    /// Dec. 5, 2026). In gallery mode a pinch zooms.
    private(set) var pinching = false
    @ObservationIgnored private var pinchBase: Double = 1

    func pinchBegan() {
        pinching = true
        pinchBase = gallery != nil ? galleryZoom : 1
    }

    func pinchChanged(_ scale: Double) {
        if gallery == nil {
            guard let k = stopHere ?? photoWithRoom else { return }
            openGallery(k)
            guard gallery != nil else { return }
            pinchBase = 1
        }
        galleryZoom = clampedZoom(pinchBase * scale)
    }

    func pinchEnded() {
        pinching = false
        if gallery != nil { settleGallery() }
    }

    /// How far the lead photo has gone from where it was on the edition to where it is at its break in the
    /// story, following the scroll from the story's top to the photo's stop: a small photo glides down to the
    /// middle of the screen, mostly behind the first card (feedback #14, #18).
    var leadPhotoShare: Double {
        guard story != nil, phase == .open, let stop = photoStops[0] else { return 0 }
        let span: Double = stop - lead
        guard span > 1 else { return 1 }
        return min(1, max(0, (sy - lead) / span))
    }

    /// The photo in gallery mode as it's framed (before the zoom and move): its frame and drift pose.
    private func galleryPhoto() -> (frame: PhotoFrame, pose: Motion.Pose)? {
        guard let s = story, let k = gallery, s.imgs.indices.contains(k) else { return nil }
        let share: Double = k == 0 ? leadPhotoShare : 1
        let p: Photo = PhotoLab.shared.photo(s.imgs[k])
        let f = Framing.frame(p, on: screen).placed(storyShare: share)
        return (f, wholePose(p, k))
    }

    /// The drift pose of photo `k` of the open story, as framed whole: the lead photo's held pose; still for the
    /// rest, and for a grid of portraits, whose pose was its edition portrait's (PhotoView).
    private func wholePose(_ p: Photo, _ k: Int) -> Motion.Pose {
        guard k == 0, Framing.editionFrame(p, on: screen) == nil else { return .still }
        return leadPose ?? .still
    }

    /// Gallery mode's zoom: out to the whole photo on the screen (feedback #2), in to `galleryZoomMax`.
    func clampedZoom(_ z: Double) -> Double {
        var least: Double = Motion.galleryZoomMin
        if let g = galleryPhoto() {
            let w: Double = g.frame.width * g.pose.s, h: Double = g.frame.height * g.pose.s
            least = min(1, min(screen.width / w, screen.height / h))
        }
        return min(Motion.galleryZoomMax, max(least, z))
    }

    /// Keeps the photo where it can be seen: one bigger than the screen covers it (no black past its edges);
    /// one smaller stays wholly on it.
    func settleGallery() {
        guard let g = galleryPhoto() else { return }
        let z: Double = galleryZoom
        let f = g.frame
        let W: Double = screen.width, H: Double = screen.height
        let w: Double = f.width * g.pose.s * z, h: Double = f.height * g.pose.s * z
        // The photo's middle before the move, zoomed about the middle of the screen.
        let cx: Double = W / 2 + (f.x + f.width / 2 + g.pose.x - W / 2) * z
        let cy: Double = H / 2 + (f.y + f.height / 2 + g.pose.y - H / 2) * z
        let x: Double = Self.within(Double(galleryPan.width), middle: cx, size: w, screen: W)
        let y: Double = Self.within(Double(galleryPan.height), middle: cy, size: h, screen: H)
        if abs(x - Double(galleryPan.width)) > 0.5 || abs(y - Double(galleryPan.height)) > 0.5 {
            withAnimation(.easeOut(duration: 0.2)) {
                galleryPan = CGSize(width: x, height: y)
            }
        }
    }

    /// A move along one side, limited so the photo (`size` long, its middle at `middle` before the move)
    /// covers the screen if it's longer, or stays on it if it's shorter.
    static func within(_ move: Double, middle: Double, size: Double, screen: Double) -> Double {
        let a: Double = screen - size / 2, b: Double = size / 2
        let lo: Double = min(a, b) - middle, hi: Double = max(a, b) - middle
        return min(hi, max(lo, move))
    }

    /// Forgets the photo stops and gallery mode (a new story, or none).
    private func resetPhotoStops() {
        gallery = nil
        galleryZoom = 1
        galleryPan = .zero
    }

    /// Read past the end of a story: on the edition at the next story (or its end), fading in from black. From
    /// a story opened in The Rabbit Hole, back to the story the reader went down from.
    /// Reading on past the end of a story: the edition at the next story. Down The Rabbit Hole, the next after
    /// the story the reader went down from (the owner, Dec. 10, 2026: back "to the next story card (in edition
    /// mode) in their sequence"); it was that story again.
    private func nextFromStory() {
        let from: Int = storyIndex ?? idx
        if stories.indices.contains(from) { passed.insert(stories[from].id) }
        landOn(min(count, from + 1))
    }

    /// "Back to your Late Edition" on a story down The Rabbit Hole: the edition at the next story after the one
    /// the reader went down from.
    func leaveRabbitHole() {
        guard inRabbitHole, phase == .open, black == 0, !swiping else { return }
        nextFromStory()
    }

    private func landOn(_ target: Int) {
        animator.cancel("scroll")
        blackSnap = true
        black = 1
        closeStory()
        snapPhotos = true
        idx = target
        to = nil
        p = 0
        dx = 0
        dragging = false
        photo = 0
        inPose = nil
        leg = nil
        poses = [:]
        if let pose = newPose(target, 0) { poses[0] = pose }
        preload(around: target)
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.blackMinSeconds + 0.1) { [weak self] in
            guard let self else { return }
            self.blackSnap = false
            self.black = 0
            self.snapPhotos = false
            self.step()
        }
    }

    // MARK: - Swiping sideways in a story

    /// The finger has moved `tx` sideways in the story: the column follows it, the other story's photo fades in
    /// and its edition card arcs in from the side.
    func storyPanChanged(_ tx: Double) {
        guard phase == .open, black == 0, !animator.isRunning("storySwipe") else { return }
        animator.cancel("scroll")
        swiping = true
        let dir: Double = tx < 0 ? 1 : -1
        let target: Int
        if let i = storyIndex {
            target = i + Int(dir)
        } else {
            // Down The Rabbit Hole, either way leads back to the story the reader went down from.
            target = idx
        }
        guard target >= 0, target < count else {
            swipe = Swipe(to: nil, story: nil, dir: dir, dx: tx * 0.25, pose: nil)
            return
        }
        let pose = (swipe?.to == target ? swipe?.pose : nil) ?? newPose(target, 0)
        swipe = Swipe(to: target, story: stories[target], dir: dir, dx: tx, pose: pose)
    }

    func storyPanEnded(velocity v: Double) {
        lastDrag = Date()
        guard let sw = swipe, !animator.isRunning("storySwipe") else {
            if swipe == nil { swiping = false }
            return
        }
        let flick = abs(v) > Motion.flickSpeed && (v < 0 ? 1.0 : -1.0) == sw.dir
        if sw.story != nil && (abs(sw.dx) > screen.width * Motion.storySwipeAt || flick) {
            swipeTo(sw)
        } else {
            swipeTween(to: 0) { [weak self] in
                self?.swipe = nil
                self?.swiping = false
            }
        }
    }

    private func swipeTween(to toDx: Double, done: @escaping () -> Void) {
        guard let sw = swipe else { return }
        let d0 = sw.dx
        animator.run("storySwipe", duration: Motion.storySwipeDuration(from: d0, to: toDx, width: screen.width), step: { [weak self] k in
            self?.swipe?.dx = d0 + (toDx - d0) * Motion.easeOut(k)
        }, done: done)
    }

    /// Once the other story's edition card is in the middle, the reader is on the edition at that story: the
    /// edition takes the same photo, pose and card, and the story fades away over it.
    private func swipeTo(_ sw: Swipe) {
        guard let target = sw.to else { return }
        swipeTween(to: -sw.dir * screen.width) { [weak self] in
            guard let self else { return }
            if sw.dir > 0, let i = self.storyIndex, self.stories.indices.contains(i) {
                self.passed.insert(self.stories[i].id)
            }
            self.snapPhotos = true
            self.idx = target
            self.to = nil
            self.p = 0
            self.dx = 0
            self.dragging = false
            self.photo = 0
            self.inPose = nil
            self.leg = nil
            self.poses = [:]
            if let pose = sw.pose { self.poses[0] = pose }
            self.phase = .handoff
            self.op = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + Motion.handoffSeconds) { [weak self] in
                guard let self, self.phase == .handoff else { return }
                self.closeStory()
                self.step()
            }
        }
    }
}

/// Where a story's cards and The Rabbit Hole sit in its scrolling column (from the top of its content).
struct StoryLayout: Equatable {
    enum Part: Equatable {
        case card(Int)
        case gap(Int)
        case end
    }

    /// The story's text cards, by passage.
    var cards: [Int: CGRect] = [:]
    /// The photos' gaps (gap k shows photo k), and their captions' heights.
    var gaps: [Int: CGRect] = [:]
    var captions: [Int: Double] = [:]
    /// The Rabbit Hole.
    var end: CGRect?

    /// The bottom of the story's last text card.
    var textBottom: Double? { cards.values.map { Double($0.maxY) }.max() }
}
