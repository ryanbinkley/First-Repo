import EditionsCore
import SwiftUI
import WebKit

/// A post from X or Instagram in a story, live, as on adn.com: X's or Instagram's own code draws it, with its pictures
/// and video (the owner, Dec. 29, 2026). Until it has, and for good if it can't (no connection, a deleted post), the post's
/// words show, from the story.
///
/// It loads as the reader nears it and is let go once they're well past, since a weekly roundup can have 15 of them. The
/// text never moves under the reader: a post takes its live height only while its top is on the screen or still to come;
/// one they had passed by then keeps its words until they come back up to it. A tap on a link in it opens in the app's
/// browser (`Links`); the page itself goes nowhere.
struct PostCard: View {
    @Environment(EditionStore.self) private var store
    @Environment(EditionMotion.self) private var motion
    @Environment(\.livePosts) private var live
    let post: SocialPost
    @State private var width: Double = 0
    @State private var place = PostPlace(steps: 9, clear: false)
    /// Close enough to load.
    @State private var near = false
    /// The height the live post says it has, and the one it's shown at.
    @State private var reported: Double?
    @State private var height: Double?
    @State private var drawn = false
    /// How far it got, as its page says: for the record, and the UI test.
    @State private var stage = "none"
    /// iOS stopped its process again and again; tried once more the next time the reader nears it.
    @State private var gaveUp = false
    /// Counts the times its web view was made (iOS can stop one's process to save memory).
    @State private var made = 0

    /// As wide as X draws one.
    private static let widest: CGFloat = 550

    var body: some View {
        words
            .opacity(drawn ? 0 : 1)
            .allowsHitTesting(!drawn)
            .accessibilityHidden(drawn)
            .frame(height: height.map { CGFloat($0) }, alignment: .top)
            .overlay(alignment: .top) { livePost }
            .clipped()
            .onGeometryChange(for: Double.self) { g in Double(g.size.width) } action: { w in
                width = w
                // As tall as it was the last time, from the start.
                if height == nil, let known = PostHeights.of(post, width: w) { height = known }
            }
            .frame(maxWidth: Self.widest)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: PostPlace.self) { g in
                PostPlace(g.frame(in: .scrollView(axis: .vertical)),
                          visible: g.bounds(of: .scrollView(axis: .vertical))?.height ?? 0)
            } action: { now in
                place = now
                moved()
            }
            .task(id: near ? made + 1 : 0) { await wait() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(drawn ? "post-live" : "post-words-\(stage)")
    }

    @ViewBuilder private var livePost: some View {
        if live, near, !gaveUp, width > 0 {
            LivePost(post: post) { h in
                reported = h
                settle()
            } got: { far in
                stage = far
            } open: { url in
                _ = Links.open(url, store: store, motion: motion)
            } video: { outcome, side, seconds in
                store.postVideo(post, outcome: outcome, side: side, seconds: seconds)
            } lost: {
                again()
            }
            .id(made)
            .frame(height: CGFloat(height ?? reported ?? 400))
            // Not quite clear until it's drawn: a web view no one could see might not draw.
            .opacity(drawn ? 1 : 0.02)
            .allowsHitTesting(drawn)
            .accessibilityHidden(!drawn)
        }
    }

    /// The post's words: who, what and when, and a way to the post.
    private var words: some View {
        Button {
            if let url = post.url { _ = Links.open(url, store: store, motion: motion) }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(post.name.isEmpty ? "A post on \(post.siteName)" : post.name)
                        .font(.custom("Lato-Bold", size: 15))
                        .foregroundStyle(Theme.black)
                    if !post.handle.isEmpty {
                        Text("@" + post.handle)
                            .font(.custom("Lato-Regular", size: 14))
                            .foregroundStyle(Theme.gray)
                            .lineLimit(1)
                    }
                }
                if !post.text.isEmpty {
                    Text(post.text)
                        .font(.custom("Lato-Regular", size: 17))
                        .lineSpacing(5)
                        .foregroundStyle(Theme.black)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(post.date.isEmpty ? "See it on \(post.siteName)" : "\(post.date), on \(post.siteName)")
                    .font(.custom("Lato-Regular", size: 14))
                    .foregroundStyle(Theme.link)
                    .underline()
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.buttonBorder, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the post on \(post.siteName)")
    }

    private func moved() {
        guard live else { return }
        if place.steps <= 1 {
            near = true
        } else if place.steps >= 3, near {
            // Let go, its room kept.
            near = false
            gaveUp = false
            drawn = false
            reported = nil
            stage = "none"
        }
        settle()
    }

    /// The live post in place of its words, once it's drawn and nothing the reader is looking at would move.
    private func settle() {
        guard near, let h = reported, h != height || !drawn else { return }
        guard h == height || place.clear else { return }
        PostHeights.keep(h, post, width: width)
        withAnimation(.easeOut(duration: 0.25)) {
            height = h
            drawn = true
        }
    }

    /// Its web page's process has stopped: once more, twice at most.
    private func again() {
        drawn = false
        reported = nil
        if made < 2 { made += 1 } else { gaveUp = true }
    }

    /// How long it took to come, for the record, or how long the reader was near it without it coming. However slow the
    /// connection is, it isn't given up: its words are there meanwhile.
    private func wait() async {
        guard live, near, !drawn else { return }
        let began = Date()
        var far = stage
        while reported == nil, !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 250_000_000)
            if near { far = stage }
        }
        store.postLoaded(post, came: reported != nil, stage: far, seconds: Date().timeIntervalSince(began))
    }
}

/// Where a post is in what the reader sees of the story.
private struct PostPlace: Equatable, Sendable {
    /// How far off it is, in screens, rounded up (0: some of it is on the screen).
    var steps: Int
    /// Its top is on the screen or below it: if it grows, only what's under it moves.
    var clear: Bool

    init(steps: Int, clear: Bool) {
        self.steps = steps
        self.clear = clear
    }

    /// `frame`: the post's, from the top of what shows of the story, `visible` tall.
    init(_ frame: CGRect, visible: CGFloat) {
        guard visible > 0 else {
            self.init(steps: 9, clear: false)
            return
        }
        let away: CGFloat = max(frame.minY - visible, -frame.maxY)
        self.init(steps: away <= 0 ? 0 : min(9, Int((away / visible).rounded(.up))), clear: frame.minY >= 0)
    }
}

/// How tall each live post was, by its width, while the app runs: the story opens with room for it the next time.
@MainActor
private enum PostHeights {
    private static var known: [String: Double] = [:]

    private static func key(_ post: SocialPost, _ width: Double) -> String { "\(Int(width.rounded())) \(post.address)" }

    static func of(_ post: SocialPost, width: Double) -> Double? { known[key(post, width)] }

    static func keep(_ height: Double, _ post: SocialPost, width: Double) { known[key(post, width)] = height }
}

/// The post in a web view of its own (`SocialPost.page`).
private struct LivePost: UIViewRepresentable {
    let post: SocialPost
    let sized: (Double) -> Void
    let got: (String) -> Void
    let open: (URL) -> Void
    /// What came of a video that was asked to play: the outcome, its short side in pixels, and the seconds since.
    let video: (String, Int, Double) -> Void
    let lost: () -> Void

    /// adn.com's page is where the post is, as far as X and Instagram can tell.
    private static let base = URL(string: "https://www.adn.com/")!
    /// Nothing X or Instagram leaves is kept once the app closes.
    private static let data = WKWebsiteDataStore.nonPersistent()

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = Self.data
        config.allowsInlineMediaPlayback = true
        // A video plays when it's tapped. As in Safari, one without sound may start by itself.
        config.mediaTypesRequiringUserActionForPlayback = .audio
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        config.userContentController.add(context.coordinator, name: SocialPost.messageHandler)
        config.userContentController.add(context.coordinator, name: SocialPost.videoHandler)
        config.userContentController.addUserScript(
            WKUserScript(source: SocialPost.videoScript, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        #if DEBUG
        PostDiary.keep(config)
        #endif
        let web = PostWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsLinkPreview = false
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        // The story scrolls, not the post.
        web.scrollView.isScrollEnabled = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.loadHTMLString(post.page, baseURL: Self.base)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) { context.coordinator.parent = self }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.stopLoading()
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.configuration.userContentController.removeScriptMessageHandler(forName: SocialPost.messageHandler)
        web.configuration.userContentController.removeScriptMessageHandler(forName: SocialPost.videoHandler)
        coordinator.videoEnded("left")
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: LivePost
        /// When a video was asked to play that hasn't yet.
        private var asked: Date?
        private var side = 0

        init(_ parent: LivePost) { self.parent = parent }

        /// For the record: how long a video took to start, or that it didn't.
        func videoEnded(_ outcome: String) {
            guard let asked else { return }
            self.asked = nil
            parent.video(outcome, side, Date().timeIntervalSince(asked))
        }

        private func videoSaid(_ words: String) {
            let said = words.split(separator: " ")
            guard let what = said.first else { return }
            if said.count > 1, let s = Int(said[1]), s > 0 { side = s }
            switch what {
            case "asked":
                guard asked == nil else { return }
                let now = Date()
                asked = now
                // A reader who gives up may just close the app: said while they wait, too.
                Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 10_000_000_000)
                    guard let self, self.asked == now else { return }
                    self.parent.video("waiting", self.side, Date().timeIntervalSince(now))
                }
            case "playing", "refused", "error":
                videoEnded(String(what))
            default:
                return
            }
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == SocialPost.videoHandler {
                if let words = message.body as? String { videoSaid(words) }
                return
            }
            // Only the app's own page says so, not X's or Instagram's frame in it.
            guard message.frameInfo.isMainFrame else { return }
            if let far = message.body as? String {
                parent.got(String(far.prefix(12)))
            } else if let h = message.body as? Double, h > 0 {
                parent.sized(min(h, 4000))
            }
        }

        /// The app's page and what X and Instagram load in it; a link the reader taps opens in the app's browser.
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let frame = action.targetFrame else {
                tapped(action.request.url)
                return .cancel
            }
            if action.navigationType == .linkActivated {
                tapped(action.request.url)
                return .cancel
            }
            guard frame.isMainFrame else { return .allow }
            return action.request.url == LivePost.base ? .allow : .cancel
        }

        /// A link that asks for a window of its own.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            tapped(action.request.url)
            return nil
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { parent.lost() }

        private func tapped(_ url: URL?) {
            guard let url, url.scheme == "https" || url.scheme == "http" else { return }
            parent.open(url)
        }
    }
}

/// iOS draws only the part of a web page that shows, and one that doesn't scroll itself isn't told when the story does: the
/// lower part of a long post stayed blank. This one looks again each time the story moves.
private final class PostWebView: WKWebView {
    private var scrolled: NSKeyValueObservation?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        scrolled = nil
        guard window != nil else { return }
        var above: UIView? = superview
        while let view = above, !(view is UIScrollView) { above = view.superview }
        scrolled = (above as? UIScrollView)?.observe(\.contentOffset) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.setNeedsLayout() }
        }
    }
}

#if DEBUG
/// For the UI test of a post's video: what X's and Instagram's players ask of iOS, and its answers, a line each, in the
/// file the test names (POST_DIARY; the simulator's apps can write to the Mac's /tmp).
@MainActor
private final class PostDiary: NSObject, WKScriptMessageHandler {
    private static let settings = ProcessInfo.processInfo.environment
    private static let shared = PostDiary()
    private let began = Date()

    static func keep(_ config: WKWebViewConfiguration) {
        guard settings["POST_DIARY"] != nil else { return }
        // As builds up to 316 had it, or with X's own choice of the video's version.
        if settings["POST_PLAY"] == "all" { config.mediaTypesRequiringUserActionForPlayback = .all }
        if settings["POST_PLAY"] != "now" { config.userContentController.removeAllUserScripts() }
        config.userContentController.add(shared, name: "postDiary")
        config.userContentController.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false))
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let path = Self.settings["POST_DIARY"], let line = message.body as? String else { return }
        let at = String(format: "%.1f", Date().timeIntervalSince(began))
        let text = Data("\(at)s \(message.frameInfo.request.url?.host() ?? "?") \(line)\n".utf8)
        if let file = FileHandle(forWritingAtPath: path) {
            _ = try? file.seekToEnd()
            try? file.write(contentsOf: text)
            try? file.close()
        } else {
            try? text.write(to: URL(fileURLWithPath: path))
        }
    }

    private static let script = """
    (function () {
      function log() {
        window.webkit.messageHandlers.postDiary.postMessage(Array.prototype.slice.call(arguments).join(' ').slice(0, 300));
      }
      function where(v) {
        var b = v.buffered, to = b.length ? b.end(b.length - 1).toFixed(1) : 0;
        return 'at ' + v.currentTime.toFixed(1) + ' loaded to ' + to + ' ready ' + v.readyState + ' net ' + v.networkState
          + (v.muted ? ' muted' : ' sound') + (v.paused ? ' paused' : ' on') + (v.error ? ' error ' + v.error.code : '');
      }
      log('start', 'MediaSource', typeof MediaSource, 'ManagedMediaSource', typeof ManagedMediaSource);
      var play = HTMLMediaElement.prototype.play;
      HTMLMediaElement.prototype.play = function () {
        var v = this;
        log('play()', where(v), (v.currentSrc || v.src || 'no source').slice(0, 120));
        var p = play.apply(v, arguments);
        if (p) p.then(function () { log('allowed', where(v)); }, function (e) { log('refused', e.name, e.message); });
        return p;
      };
      ['loadstart', 'loadedmetadata', 'canplay', 'playing', 'waiting', 'stalled', 'error', 'pause'].forEach(function (what) {
        document.addEventListener(what, function (e) {
          if (e.target instanceof HTMLMediaElement) log(what, where(e.target));
        }, true);
      });
      ['touchend', 'click'].forEach(function (what) {
        document.addEventListener(what, function (e) { log(what, e.target.tagName, e.target.getAttribute('data-testid') || ''); }, true);
      });
      new PerformanceObserver(function (l) {
        l.getEntries().forEach(function (r) {
          if (/m3u8|mp4|m4s|m4a|\\.ts/.test(r.name)) {
            log('got', r.name.split('?')[0].slice(-60), 'in', Math.round(r.duration), 'ms', r.transferSize, 'bytes');
          }
        });
      }).observe({ entryTypes: ['resource'] });
      setInterval(function () {
        document.querySelectorAll('video').forEach(function (v) { log('video', where(v)); });
      }, 5000);
    })();
    """
}
#endif

private struct LivePostsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// In the story the reader is in, where posts from X and Instagram are live. A copy of its text that's only measured,
    /// or stretching open over it, has their words.
    var livePosts: Bool {
        get { self[LivePostsKey.self] }
        set { self[LivePostsKey.self] = newValue }
    }
}
