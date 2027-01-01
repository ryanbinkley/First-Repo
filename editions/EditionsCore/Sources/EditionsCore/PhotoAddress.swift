import Foundation

/// A photo's address at the size the app needs (the owner, Dec. 31, 2026, feedback #187: a story's photo that hadn't
/// come after minutes on a slow connection).
///
/// adn.com's feeds link the photographers' originals: 9 MB for a typical lead photo, 18 MB for the largest
/// (scripts/photo_sizes.py, Jan. 1, 2027). adn.com's resizer gives the same photo at the size the app keeps in about
/// 440 KB, and a small one to show meanwhile in about 40 KB. It wants each photo's signature, which the feeds leave
/// out and adn.com's pages carry: its homepage, for most of the lead photos in the homepage's feed, and a story's own
/// page, for all of the story's.
public enum PhotoAddress {
    /// The longest side of the picture the app keeps: enough for the framing's zoom on the largest phones.
    public static let full = 2600
    /// And of the small one, which shows until it comes.
    public static let small = 640

    private static let resizer = "https://www.adn.com/resizer/v2/"
    private static let publisher = "images.arcpublishing.com"

    /// The photo's file at adn.com's publisher, which its signature goes with; nil for a picture from anywhere else.
    public static func file(_ src: String) -> String? {
        guard let parts = URLComponents(string: src), parts.scheme == "https",
              let host = parts.host, host.hasSuffix(publisher) else { return nil }
        let path: [Substring] = parts.path.split(separator: "/")
        guard path.count == 2, path[0] == "adn", !path[1].isEmpty else { return nil }
        return String(path[1])
    }

    /// What its story says of a photo: whether its height is its longest side, and how long that side is (0: not said).
    public struct Shape: Equatable, Sendable {
        public var tall: Bool
        public var longest: Int

        public init(tall: Bool = false, longest: Int = 0) {
            self.tall = tall
            self.longest = longest
        }

        public init(_ p: Photo) {
            // The size a photo has when the feed gives none.
            let unsaid: Bool = p.width == 1600 && p.height == 1067
            self.init(tall: p.height > p.width, longest: unsaid ? 0 : Int(max(p.width, p.height)))
        }
    }

    /// The photo at `side` pixels on its longest side, or at its own size if it's smaller (the resizer would enlarge
    /// it): an original with its `signature`, or an address on the resizer that names no size (the story service's
    /// photos). Nil when there's no such address: one with a size already, an original without its signature, a picture
    /// from anywhere else.
    public static func sized(_ src: String, side: Int, shape: Shape = Shape(), signature: String? = nil) -> String? {
        let pixels: Int = shape.longest > 0 ? min(side, shape.longest) : side
        let size: String = (shape.tall ? "height=" : "width=") + String(pixels)
        if src.hasPrefix(resizer) {
            guard let items = URLComponents(string: src)?.queryItems, items.contains(where: { $0.name == "auth" }),
                  !items.contains(where: { $0.name == "width" || $0.name == "height" }) else { return nil }
            return src + "&" + size
        }
        guard let signature, let file = file(src) else { return nil }
        return resizer + file + "?auth=" + signature + "&" + size
    }

    /// The signatures in a page on adn.com, by the photo's file: its stories' photos, in the data the page carries.
    public static func signatures(html: String) -> [String: String] {
        var found: [String: String] = [:]
        func walk(_ v: Any) {
            if let d = v as? [String: Any] {
                if let auth = d["auth"] as? [String: Any], let url = d["url"] as? String, let file = file(url),
                   let version = auth.keys.max(by: { (Int($0) ?? 0) < (Int($1) ?? 0) }),
                   let signature = auth[version] as? String, isSignature(signature) {
                    found[file] = signature
                }
                for x in d.values { walk(x) }
            } else if let a = v as? [Any] {
                for x in a { walk(x) }
            }
        }
        for name in ["globalContent", "contentCache"] {
            if let data = FusionPage.data(name, html: html) { walk(data) }
        }
        return found
    }

    /// Letters and digits only, since it goes into an address as it is.
    private static func isSignature(_ s: String) -> Bool {
        s.count >= 16 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }
}
