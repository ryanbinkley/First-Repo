#if DEBUG
import UIKit

/// A bad connection, for the test of photos that come late (testPhotosComeLate; feedback #187): the first demo story's
/// photos are then "adn.com's", at a made-up address, and this answers for adn.com. Its page signs them; the resizer
/// drops what's asked for first, then gives a red small picture and, much later, a green one to keep; and the original
/// never comes. What was asked for goes to the file the test names (PHOTO_TEST; the simulator's apps can write to the Mac's
/// /tmp). Not in the builds readers get.
final class PhotoTest: URLProtocol, @unchecked Sendable {
    static let diary: String? = ProcessInfo.processInfo.environment["PHOTO_TEST"]
    /// The made-up photos' files: the story's first photo, and its second, which is never on screen in the test's first
    /// half minute.
    static let files = ["MADEUPPHOTO0000000000000AA.JPG", "MADEUPPHOTO0000000000000BB.JPG"]
    static func original(_ k: Int) -> String { "https://cloudfront-us-east-1.images.arcpublishing.com/adn/" + files[k] }

    private static let lock = NSLock()
    private static var asked: [String: Int] = [:]
    private static let began = Date()

    static func use(in config: URLSessionConfiguration) {
        guard diary != nil else { return }
        config.protocolClasses = [PhotoTest.self] + (config.protocolClasses ?? [])
    }

    override class func canInit(with request: URLRequest) -> Bool { diary != nil }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let address: String = url.absoluteString
        let photo: String = Self.files.firstIndex { address.contains($0) }.map { "photo \($0 + 1)" } ?? "page"
        let what: String = photo == "page" ? "page" : photo + (address.contains("=640") ? " small"
            : address.contains("=2600") ? " full" : " original")
        let time: Int = Self.lock.withLock {
            Self.asked[what, default: 0] += 1
            return Self.asked[what] ?? 1
        }
        // The first of each is dropped after two seconds; the photo to keep a second time too, after ten, and then it takes
        // twelve (the app gives a download up after 15).
        let full: Bool = what.hasSuffix("full")
        let drop: Bool = what.hasSuffix("original") || (what != "page" && time == 1) || (full && time == 2)
        let wait: Double = time == 1 && drop ? 2 : full ? (drop ? 10 : 12) : 0.5
        Self.note("\(what), time \(time): \(drop ? "dropped" : "answered") in \(wait) s")
        DispatchQueue.global().asyncAfter(deadline: .now() + wait) { [self] in
            guard !drop, let ok = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
                client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
                return
            }
            client?.urlProtocol(self, didReceive: ok, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: what == "page" ? Self.page : Self.picture(small: what.hasSuffix("small")))
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    private static func note(_ line: String) {
        guard let diary else { return }
        lock.withLock {
            let text: String = (try? String(contentsOfFile: diary, encoding: .utf8)) ?? ""
            let at = String(format: "%.1f", Date().timeIntervalSince(began))
            try? (text + at + " " + line + "\n").write(toFile: diary, atomically: true, encoding: .utf8)
        }
    }

    private static var page: Data {
        let signature = String(repeating: "0123456789abcdef", count: 4)
        let photos: String = files.indices.map { #"{"auth":{"1":"\#(signature)"},"url":"\#(original($0))"}"# }.joined(separator: ",")
        return Data(#"<script>Fusion.globalContent={"content_elements":[\#(photos)]};Fusion.layout="x";</script>"#.utf8)
    }

    private static func picture(small: Bool) -> Data {
        let size = small ? CGSize(width: 640, height: 427) : CGSize(width: 2600, height: 1733)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { c in
            (small ? UIColor.red : UIColor.green).setFill()
            c.fill(CGRect(origin: .zero, size: size))
        }
    }
}
#endif
