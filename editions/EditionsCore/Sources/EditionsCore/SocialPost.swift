import Foundation

/// A post on X or Instagram that a story carries, as adn.com shows it: the live post, drawn by X's or Instagram's own
/// page code (the owner, Dec. 29, 2026). The feeds carry each one as a quote with the post's words and address. It goes
/// with the paragraph before it (`Run.post`), so the story's paragraphs, photo breaks and word count stay as they were.
public struct SocialPost: Codable, Hashable, Sendable {
    public enum Site: String, Codable, Sendable {
        case x, instagram
    }

    public var site: Site
    /// The post's own page, without the trackers adn.com's code adds: "https://x.com/name/status/123",
    /// "https://www.instagram.com/p/abc/".
    public var address: String
    /// Its words (X only: adn.com's code for an Instagram post doesn't have them).
    public var text: String
    public var name: String
    /// Without its @.
    public var handle: String
    /// When it was posted, as adn.com's code has it ("December 22, 2026"; X only).
    public var date: String

    public init(site: Site, address: String, text: String = "", name: String = "", handle: String = "", date: String = "") {
        self.site = site
        self.address = address
        self.text = text
        self.name = name
        self.handle = handle
        self.date = date
    }

    private enum CodingKeys: String, CodingKey { case site, address, text, name, handle, date }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        site = try c.decode(Site.self, forKey: .site)
        address = try c.decode(String.self, forKey: .address)
        text = (try? c.decodeIfPresent(String.self, forKey: .text)) ?? ""
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        handle = (try? c.decodeIfPresent(String.self, forKey: .handle)) ?? ""
        date = (try? c.decodeIfPresent(String.self, forKey: .date)) ?? ""
    }
}

// MARK: - From a story's markup

extension SocialPost {
    /// The posts in a piece of a story's markup, unescaped, in order.
    static func all(in html: String) -> [SocialPost] {
        let ns = html as NSString
        return Pattern.post.matches(html).compactMap { SocialPost(quote: ns.substring(with: $0.range)) }
    }

    /// A post from its quote (`<blockquote class="twitter-tweet">…`), unescaped; nil if it has no post's address.
    init?(quote: String) {
        let ns = quote as NSString
        let plain: String = Self.words(quote)
        // Instagram's: its address is in the quote's attributes, and its words say only who shared it.
        let tag: String = quote.firstIndex(of: ">").map { String(quote[..<$0]) } ?? ""
        if tag.contains("instagram-media") {
            guard let m = Pattern.instagramPost.firstMatch(quote), let kind = ns.group(m, 1), let code = ns.group(m, 2)
            else { return nil }
            self.init(site: .instagram, address: "https://www.instagram.com/\(kind)/\(code)/")
            if let by = Pattern.sharedBy.firstMatch(plain) {
                name = ((plain as NSString).group(by, 1) ?? "").trimmingCharacters(in: .whitespaces)
                handle = (plain as NSString).group(by, 2) ?? ""
            }
            return
        }
        // X's: its words in a paragraph, then who posted it, and a link to it with the date. Another post's address can
        // be among the words, so the last link is the one.
        guard let m = Pattern.xPost.matches(quote).last, let who = ns.group(m, 1), let id = ns.group(m, 2) else { return nil }
        self.init(site: .x, address: "https://x.com/\(who)/status/\(id)", handle: who)
        date = Self.words(ns.group(m, 3) ?? "")
        if let p = Pattern.postWords.firstMatch(quote) {
            var said: String = Self.words(ns.group(p, 1) ?? "")
            // The post's own pictures end its words as a link.
            while let pic = Pattern.postPicture.firstMatch(said) {
                said = (said as NSString).substring(to: pic.range.location).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            text = said
        }
        let tail: String = quote.range(of: "</p>", options: .backwards).map { Self.words(String(quote[$0.upperBound...])) } ?? plain
        if let by = Pattern.postedBy.firstMatch(tail) {
            name = ((tail as NSString).group(by, 1) ?? "").trimmingCharacters(in: .whitespaces)
            handle = (tail as NSString).group(by, 2) ?? who
        }
    }

    /// Markup's words, with its line breaks.
    private static func words(_ html: String) -> String {
        let broken: String = html.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: [.regularExpression, .caseInsensitive])
        // adn.com's code can lose the line break before a hashtag: "Words!#Tag".
        let spaced: String = broken.replacingOccurrences(of: "([^\\s>(])(<a\\s[^>]*>[#@])", with: "$1 $2", options: .regularExpression)
        let bare: String = spaced.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        return HTML.unescapeAll(bare).replacingOccurrences(of: "[ \\t]*\\n[ \\t]*", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - The live post

extension SocialPost {
    public var url: URL? { URL(string: address) }

    /// "X" or "Instagram".
    public var siteName: String { site == .x ? "X" : "Instagram" }

    /// The page the app shows the live post in: adn.com's code for it, and X's or Instagram's script, which puts the post
    /// in its place. Nothing shows until it has (the app shows the post's words). The page tells the app the post's
    /// height (`messageHandler`) once it's drawn and each time it changes, and before that how far it got: "page", "script"
    /// (or "no script"), "frame". X is asked not to use it for tracking.
    public var page: String {
        let quote: String
        let script: String
        switch site {
        case .x:
            quote = "<blockquote class=\"twitter-tweet\" data-dnt=\"true\" data-theme=\"light\"><a href=\"\(address)\"></a></blockquote>"
            script = "https://platform.twitter.com/widgets.js"
        case .instagram:
            quote = "<blockquote class=\"instagram-media\" data-instgrm-captioned data-instgrm-permalink=\"\(address)\" "
                + "data-instgrm-version=\"14\"><a href=\"\(address)\"></a></blockquote>"
            script = "https://www.instagram.com/embed.js"
        }
        return """
        <!DOCTYPE html>
        <html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
        <meta name="twitter:dnt" content="on">
        <style>
        html, body { margin: 0; padding: 0; background: transparent; overflow: hidden; -webkit-text-size-adjust: 100%; }
        #post { display: flow-root; }
        blockquote { visibility: hidden; margin: 0; }
        .twitter-tweet, .instagram-media { margin: 0 auto !important; min-width: 0 !important; }
        .instagram-media { width: 100% !important; box-sizing: border-box; }
        </style></head>
        <body><div id="post">\(quote)</div>
        <script>
        (function () {
          var told = 0, seen = 0, far = '';
          function tell(what) { window.webkit.messageHandlers.\(Self.messageHandler).postMessage(what); }
          function got(what) { if (what !== far) { far = what; tell(what); } }
          got('page');
          window.postScript = function (came) { if (far === 'page') got(came ? 'script' : 'no script'); };
          function look() {
            var frames = document.querySelectorAll('#post iframe'), drawn = false;
            if (frames.length) got('frame');
            for (var i = 0; i < frames.length; i++) {
              var s = getComputedStyle(frames[i]);
              if (s.visibility !== 'hidden' && s.position !== 'absolute' && frames[i].offsetHeight > 100) drawn = true;
            }
            if (!drawn) return;
            var h = Math.ceil(document.getElementById('post').getBoundingClientRect().height);
            if (h === seen && h !== told) { told = h; tell(h); }
            seen = h;
          }
          setInterval(look, 250);
        })();
        </script>
        <script async src="\(script)" charset="utf-8" onload="postScript(true)" onerror="postScript(false)"></script>
        </body></html>
        """
    }

    /// What the page's script calls to tell the app the post's height (a number), or how far it got (a word).
    public static let messageHandler = "postHeight"

    /// What `videoScript` calls to tell the app about a post's video.
    public static let videoHandler = "postVideo"

    /// Runs in X's and Instagram's frame in the page, before their own code.
    ///
    /// X's player takes the largest version of a video there is, up to 1920 by 1080, for a post about 960 pixels wide on an
    /// iPhone. It takes the largest of the versions X lists for the post, so those over 720 pixels on their short side are
    /// left out of the list, when there's a smaller one.
    ///
    /// It also tells the app, for the record, when a video is asked to play ("asked"), and what came of it ("playing",
    /// "refused" by iOS, "error"), each with the short side of the version in pixels (0 if it isn't known yet).
    public static let videoScript = """
    (function () {
      if (location.hostname !== 'platform.twitter.com' && location.hostname !== 'www.instagram.com') return;
      function tell(what, v) {
        try {
          window.webkit.messageHandlers.\(videoHandler).postMessage(what + ' ' + (v ? Math.min(v.videoWidth, v.videoHeight) : 0));
        } catch (e) {}
      }
      function side(v) {
        var m = /\\/(\\d+)x(\\d+)\\//.exec((v && (v.url || v.src)) || '');
        return m ? Math.min(+m[1], +m[2]) : 0;
      }
      function fitting(list) {
        if (!Array.isArray(list)) return list;
        var fit = list.filter(function (v) { return side(v) <= 720; });
        return fit.some(side) ? fit : list;
      }
      function tidied(post) {
        if (!post || typeof post !== 'object') return post;
        if (post.video) post.video.variants = fitting(post.video.variants);
        (Array.isArray(post.mediaDetails) ? post.mediaDetails : []).forEach(function (m) {
          if (m && m.video_info) m.video_info.variants = fitting(m.video_info.variants);
        });
        tidied(post.quoted_tweet);
        return post;
      }
      function looked(o) {
        try { return o && (o.mediaDetails || o.quoted_tweet) ? tidied(o) : o; } catch (e) { return o; }
      }
      var parse = JSON.parse, json = Response.prototype.json, play = HTMLMediaElement.prototype.play;
      JSON.parse = function () { return looked(parse.apply(this, arguments)); };
      Response.prototype.json = function () { return json.apply(this, arguments).then(looked); };
      HTMLMediaElement.prototype.play = function () {
        var v = this, p = play.apply(v, arguments);
        tell('asked', v);
        if (p) p.catch(function (e) { if (e && e.name === 'NotAllowedError') tell('refused', v); });
        return p;
      };
      document.addEventListener('click', function (e) {
        var t = e.target;
        if (t && t.closest && t.closest('[aria-label^="Play"], [data-testid="playButton"]')) tell('asked');
      }, true);
      ['playing', 'error'].forEach(function (what) {
        document.addEventListener(what, function (e) {
          if (e.target instanceof HTMLMediaElement) tell(what, e.target);
        }, true);
      });
    })();
    """
}

// MARK: - In a story

extension Story {
    /// Its text has a post from X or Instagram in it.
    public var hasPosts: Bool { paras.contains { $0.contains { $0.post != nil } } }

    /// This story with the posts of another copy of it, where this one has none: the homepage's feed leaves them out, and
    /// adn.com's latest stories and the section feeds have them. Each goes after the same words; a paragraph this copy
    /// doesn't have leaves its posts out.
    public func taking(postsOf other: Story) -> Story {
        guard !hasPosts, other.hasPosts else { return self }
        var s = self
        s.paras = SocialPost.moved(from: other.paras, to: paras)
        return s
    }
}

extension SocialPost {
    static func moved(from other: [[Run]], to paras: [[Run]]) -> [[Run]] {
        var out = paras
        var at = 0
        for p in other {
            let posts: [Run] = p.filter { $0.post != nil }
            let words: String = key(p)
            // The same paragraph, or the next with the same words: in order, so a line that comes twice takes its own.
            guard let k = out.indices.first(where: { $0 >= at && key(out[$0]) == words }) else { continue }
            at = k + 1
            guard !posts.isEmpty else { continue }
            if p.first?.post != nil, let start = p.firstIndex(where: { $0.post == nil }) {
                // Posts from before the story's first words, then the rest after them.
                out[k] = Array(p[..<start]) + out[k] + p[start...].filter { $0.post != nil }
            } else {
                out[k] += posts
            }
        }
        return out
    }

    private static func key(_ p: [Run]) -> String {
        p.map(\.text).joined().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

/// A paragraph as it's drawn: its words, and the posts that come with it, in order.
public enum ParagraphPart: Equatable, Sendable {
    case words([Run])
    case post(SocialPost)

    public static func parts(_ p: [Run]) -> [ParagraphPart] {
        var out: [ParagraphPart] = []
        for run in p {
            if let post = run.post {
                out.append(.post(post))
            } else if case .words(let runs)? = out.last {
                out[out.count - 1] = .words(runs + [run])
            } else {
                out.append(.words([run]))
            }
        }
        return out
    }
}
