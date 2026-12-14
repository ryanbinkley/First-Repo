import EditionsCore
import SwiftUI
import UIKit

/// For testing (the owner, Dec. 5, 2026; to come out before the app ships): a small button always in the
/// bottom-right corner. Tapping it takes a picture of the screen (without the button), notes where the app is
/// (the story, the photo and how it's framed, the scroll, gallery mode's zoom) and asks what should change.
/// Each note says who (the name given the first time, and the phone's ID) and when (the tester's clock and
/// time zone). TestFlight builds send notes to the owner's private feedback repo as they're saved; notes from
/// testers other than the owner wait there for the owner's review. Notes can also be shared as pictures.
enum Feedback {
    /// Set to false to take the button out.
    static let enabled = true

    /// The screen as it is now: the app's window drawn into a picture.
    @MainActor
    static func captureScreen() -> UIImage? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        guard let window = windows.first(where: { $0.isKeyWindow }) ?? windows.first else { return nil }
        let format = UIGraphicsImageRendererFormat()
        // Twice the points: sharp enough to read, small enough to send.
        format.scale = 2
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds, format: format)
        return renderer.image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }
}

/// One note: what the tester wrote, who they are, when, on what, and where the app was.
struct FeedbackItem: Codable, Identifiable {
    struct Line: Codable, Hashable {
        let key: String
        let value: String
    }

    /// When (in UTC) and from which phone: "2026-12-05-233012-ab12cd34". Also the note's folder name.
    let id: String
    let date: Date
    /// The tester's own clock: "Dec 5, 2026 at 2:30:12 PM AKST", and the time zone's name.
    let local: String
    let timeZone: String
    /// The name the tester gave, and their phone's ID (the same for every note from that phone).
    let from: String
    let phone: String
    /// The iPhone model ("iPhone17,1"), the iOS version and the app's version and build.
    let device: String
    let system: String
    let app: String
    var note: String
    var context: [Line]
    /// The issue it became in the feedback repo, once sent.
    var issue: Int?
    /// What Vision found in the photo on screen (adn.com photos only): with the caption, enough to replay the
    /// analysis exactly, whatever phone the note came from.
    var detections: Detections?
    /// The photo reframed by hand in the note, if it was: the framing chosen and the app's own, to compare.
    var reframe: FeedbackReframe?

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    /// Who, when and on what, as lines (for the shared pictures).
    var header: [Line] {
        [Line(key: "From", value: "\(from) (phone \(phone))"),
         Line(key: "When", value: local),
         Line(key: "App", value: "\(app) on \(device), iOS \(system)")]
    }

    /// The issue's text: the note, who, when and on what, the screenshot, and where the app was.
    func issueBody(repo: String, folder: String, hasScreenshot: Bool) -> String {
        var md = ""
        for line in note.split(separator: "\n", omittingEmptySubsequences: false) {
            md += "> \(line)\n"
        }
        let utc: String = ISO8601DateFormatter().string(from: date)
        md += "\n**From:** \(from) (phone `\(phone)`)  \n"
        md += "**When:** \(local) (\(utc))  \n"
        md += "**App:** \(app) on \(device), iOS \(system)\n\n"
        if hasScreenshot {
            md += "<img src=\"https://github.com/\(repo)/blob/main/\(folder)/screen.jpg?raw=true\" width=\"320\">\n\n"
        }
        md += "<details><summary>Where the app was</summary>\n\n| | |\n|---|---|\n"
        for line in context {
            md += "| \(Self.cell(line.key)) | \(Self.cell(line.value)) |\n"
        }
        md += "\n</details>\n\nFiles: [\(folder)](https://github.com/\(repo)/tree/main/\(folder))\n"
        if detections != nil {
            md += "\nWhat the phone found in the photo is in feedback.json (`detections`), to replay the analysis.\n"
        }
        return md
    }

    /// The issue's title: who, and the note's first words.
    var issueTitle: String {
        let first: String = note.split(separator: "\n").first.map(String.init) ?? note
        let short: String = first.count > 70 ? String(first.prefix(69)) + "…" : first
        return "\(from): \(short)"
    }

    private static func cell(_ s: String) -> String {
        s.replacingOccurrences(of: "|", with: "\\|").replacingOccurrences(of: "\n", with: " ")
    }
}

/// A photo reframed by hand in a feedback note: the framing chosen (none: back to the app's own), the app's own
/// framing of it then, and where it was reframed (in a story, at the photo's break, or on the edition).
struct FeedbackReframe: Codable {
    let photo: String
    let hand: HandFraming?
    let app: HandFraming
    let inStory: Bool
}

/// Who is testing: the name they give the first time (kept on the phone), and an ID made up once for the
/// phone, so notes from the same phone can be told apart even if the name changes.
enum Tester {
    private static let nameKey = "feedbackName"
    private static let phoneKey = "feedbackPhone"

    static var name: String {
        get { UserDefaults.standard.string(forKey: nameKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: nameKey) }
    }

    static var phone: String {
        if let id = UserDefaults.standard.string(forKey: phoneKey) { return id }
        let id: String = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8)).lowercased()
        UserDefaults.standard.set(id, forKey: phoneKey)
        return id
    }

    static func forgetName() {
        UserDefaults.standard.removeObject(forKey: nameKey)
    }

    /// The model, as Apple names it inside ("iPhone17,1"; the simulator says which iPhone it plays).
    static var device: String {
        if let sim = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return sim + " (simulator)" }
        var u = utsname()
        uname(&u)
        let id: String = withUnsafeBytes(of: u.machine) { raw in
            String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
        return id
    }

    static var system: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    static var app: String {
        let info = Bundle.main.infoDictionary
        let version: String = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build: String = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}

/// Where notes go: the private feedback repo on GitHub, with the upload key CI puts into TestFlight builds
/// (FEEDBACK_TOKEN; see Config/Editions.xcconfig). Builds without it keep notes on the phone, to share.
/// Each note: its screenshot and details as files in notes/<id>/, then an issue labeled "new".
struct FeedbackUpload {
    let token: String
    let repo: String

    static let configured: FeedbackUpload? = {
        let info = Bundle.main.infoDictionary
        let token: String = (info?["FeedbackToken"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        let repo: String = (info?["FeedbackRepo"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        guard !token.isEmpty, repo.contains("/") else { return nil }
        return FeedbackUpload(token: token, repo: repo)
    }()

    struct Refused: LocalizedError {
        let code: Int
        let what: String
        var errorDescription: String? {
            switch code {
            case 401: return "the upload key was refused; it may have expired"
            case 403, 404: return "the upload key can't write to the feedback repo"
            case 0: return "no answer from GitHub"
            default: return "GitHub answered \(code) for \(what)"
            }
        }
    }

    /// Sends one note and returns its issue's number.
    func send(_ item: FeedbackItem, screenshot: Data?) async throws -> Int {
        let folder = "notes/\(item.id)"
        if let screenshot {
            try await put("\(folder)/screen.jpg", screenshot, message: "Screenshot for \(item.id)")
        }
        var saved = item
        saved.issue = nil
        let json: Data = try FeedbackItem.encoder().encode(saved)
        try await put("\(folder)/feedback.json", json, message: "Note \(item.id) from \(item.from)")
        let body: [String: Any] = ["title": item.issueTitle,
                                   "body": item.issueBody(repo: repo, folder: folder, hasScreenshot: screenshot != nil),
                                   "labels": ["new"]]
        let (data, code) = try await call("issues", method: "POST", body: body)
        let answer = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard code == 201, let number = answer?["number"] as? Int else { throw Refused(code: code, what: "the issue") }
        return number
    }

    private func put(_ path: String, _ data: Data, message: String) async throws {
        let body: [String: Any] = ["message": message, "content": data.base64EncodedString()]
        let (_, code) = try await call("contents/\(path)", method: "PUT", body: body)
        // 422: the file is already there, from an earlier try that got this far.
        guard code == 200 || code == 201 || code == 422 else { throw Refused(code: code, what: path) }
    }

    private func call(_ path: String, method: String, body: [String: Any]) async throws -> (Data, Int) {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/\(path)") else { throw Refused(code: 0, what: path) }
        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        let code: Int = (response as? HTTPURLResponse)?.statusCode ?? 0
        return (data, code)
    }
}

/// The notes on the phone, in Documents/Feedback/<id>/ (feedback.json and screen.png), until deleted. Each is
/// sent to the feedback repo as soon as it can be; ones that couldn't be sent go next time the app opens.
@Observable
final class FeedbackStore {
    static let shared = FeedbackStore()

    private(set) var items: [FeedbackItem] = []
    private(set) var sending = false
    /// Why the last try to send didn't work, if it didn't.
    private(set) var problem: String?

    var waiting: Int { items.filter { $0.issue == nil }.count }

    private var folder: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("Feedback", isDirectory: true)
    }

    init() {
        load()
    }

    private func load() {
        let manager = FileManager.default
        guard let dirs = try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else {
            items = []
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var out: [FeedbackItem] = []
        for dir in dirs {
            let file = dir.appendingPathComponent("feedback.json")
            if let data = try? Data(contentsOf: file), let item = try? decoder.decode(FeedbackItem.self, from: data) {
                out.append(item)
            }
        }
        items = out.sorted { $0.date < $1.date }
    }

    func add(note: String, context: [FeedbackItem.Line], screenshot: UIImage?, detections: Detections?,
             reframe: FeedbackReframe? = nil) {
        let date = Date()
        let phone: String = Tester.phone
        let local = DateFormatter()
        local.dateStyle = .medium
        local.timeStyle = .long
        let item = FeedbackItem(id: Self.stamp(date) + "-" + phone, date: date, local: local.string(from: date),
                                timeZone: TimeZone.current.identifier, from: Tester.name, phone: phone,
                                device: Tester.device, system: Tester.system, app: Tester.app,
                                note: note, context: context, issue: nil, detections: detections,
                                reframe: reframe)
        let dir = folder.appendingPathComponent(item.id, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let png = screenshot?.pngData() {
            try? png.write(to: dir.appendingPathComponent("screen.png"))
        }
        save(item)
        items.append(item)
    }

    private func save(_ item: FeedbackItem) {
        let dir = folder.appendingPathComponent(item.id, isDirectory: true)
        if let data = try? FeedbackItem.encoder().encode(item) {
            try? data.write(to: dir.appendingPathComponent("feedback.json"))
        }
    }

    /// Sends the notes not sent yet, oldest first; stops at the first that fails (to try again later).
    @MainActor
    func sendPending() async {
        guard let upload = FeedbackUpload.configured, !sending else { return }
        sending = true
        defer { sending = false }
        for item in items where item.issue == nil {
            // A smaller picture to send: the screenshot as a JPEG.
            let jpeg: Data? = screenshot(item)?.jpegData(compressionQuality: 0.7)
            do {
                let number = try await upload.send(item, screenshot: jpeg)
                if let k = items.firstIndex(where: { $0.id == item.id }) {
                    items[k].issue = number
                    save(items[k])
                }
                problem = nil
            } catch {
                problem = error.localizedDescription
                return
            }
        }
    }

    func screenshot(_ item: FeedbackItem) -> UIImage? {
        let file = folder.appendingPathComponent(item.id).appendingPathComponent("screen.png")
        return UIImage(contentsOfFile: file.path)
    }

    /// Deletes the notes from the phone (sent ones stay in the feedback repo).
    func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
        items = []
    }

    /// The UI test's clean slate: no notes, and no name yet.
    func resetForDemo() {
        deleteAll()
        Tester.forgetName()
    }

    /// The files to share: each note as one picture, and all of them in feedback.json.
    func exportFiles() -> [URL] {
        let manager = FileManager.default
        let out = manager.temporaryDirectory.appendingPathComponent("ADN Editions feedback", isDirectory: true)
        try? manager.removeItem(at: out)
        try? manager.createDirectory(at: out, withIntermediateDirectories: true)
        var urls: [URL] = []
        for (n, item) in items.enumerated() {
            let picture = Self.picture(of: item, screenshot: screenshot(item))
            let url = out.appendingPathComponent(String(format: "feedback-%02d.png", n + 1))
            if let data = picture.pngData(), (try? data.write(to: url)) != nil {
                urls.append(url)
            }
        }
        let json = out.appendingPathComponent("feedback.json")
        if let data = try? FeedbackItem.encoder().encode(items), (try? data.write(to: json)) != nil {
            urls.append(json)
        }
        return urls
    }

    /// A note as one picture: the screenshot, then the note in bold and who, when and the details in small type.
    static func picture(of item: FeedbackItem, screenshot: UIImage?) -> UIImage {
        let width: CGFloat = 600
        var shotHeight: CGFloat = 0
        if let shot = screenshot, shot.size.width > 0 {
            shotHeight = width * shot.size.height / shot.size.width
        }
        let text = NSMutableAttributedString()
        let bold: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 24),
                                                   .foregroundColor: UIColor.black]
        let small: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedSystemFont(ofSize: 14, weight: .regular),
                                                    .foregroundColor: UIColor.darkGray]
        text.append(NSAttributedString(string: item.note + "\n\n", attributes: bold))
        for line in item.header + item.context {
            text.append(NSAttributedString(string: "\(line.key): \(line.value)\n", attributes: small))
        }
        let inner: CGFloat = width - 48
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        let box = text.boundingRect(with: CGSize(width: inner, height: .greatestFiniteMagnitude), options: options,
                                    context: nil)
        let textHeight: CGFloat = ceil(box.height) + 2
        let size = CGSize(width: width, height: shotHeight + textHeight + 48)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            screenshot?.draw(in: CGRect(x: 0, y: 0, width: width, height: shotHeight))
            text.draw(with: CGRect(x: 24, y: shotHeight + 24, width: inner, height: textHeight), options: options,
                      context: nil)
        }
    }

    /// "2026-12-05-233012" in UTC: when the note was taken, which also orders notes from different testers.
    private static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return f.string(from: date)
    }
}

/// A note being written: the screenshot and where the app was when the button was tapped.
struct FeedbackDraft: Identifiable {
    let id = UUID()
    let screenshot: UIImage?
    let context: [FeedbackItem.Line]
    let detections: Detections?
    let screen: ScreenSize
    /// The photo on screen, which the note can reframe by hand.
    let reframe: ReframeTarget?
}

/// The button, in the bottom-right corner over everything.
struct FeedbackButton: View {
    @Environment(EditionMotion.self) private var motion
    let screen: ScreenSize
    @State private var hidden = false
    @State private var draft: FeedbackDraft?

    var body: some View {
        Button {
            capture()
        } label: {
            Image(systemName: "text.bubble.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Color.black.opacity(0.45), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Feedback")
        .opacity(hidden ? 0 : 1)
        .position(x: screen.width - 24, y: screen.height - 40)
        .sheet(item: $draft) { draft in
            FeedbackSheet(draft: draft)
        }
    }

    /// Notes where the app is, hides the button, and takes the picture once it's gone from the screen.
    private func capture() {
        let context = motion.feedbackContext()
        let found: Detections? = motion.feedbackPhoto().flatMap { PhotoLab.shared.found[$0.src] }
        let target: ReframeTarget? = motion.feedbackReframe()
        hidden = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 80_000_000)
            let shot = Feedback.captureScreen()
            hidden = false
            draft = FeedbackDraft(screenshot: shot, context: context, detections: found, screen: screen,
                                  reframe: target)
        }
    }
}

/// What should change: a note on the screenshot, saved with who, when and where; and the notes saved so far.
struct FeedbackSheet: View {
    private enum Field { case name, note }

    let draft: FeedbackDraft
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var name = Tester.name
    @State private var sharing: [URL]?
    @State private var confirmDelete = false
    /// Reframing the photo by hand, and the framing chosen.
    @State private var reframing = false
    @State private var reframed: Reframed?
    @FocusState private var field: Field?
    private let feedback = FeedbackStore.shared

    private var ready: Bool {
        let n: String = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let w: String = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // A photo reframed says what should change by itself.
        return (!n.isEmpty || reframed != nil) && !w.isEmpty
    }

    /// A note written, or a photo reframed, with no name to send it from.
    private var needsName: Bool {
        let n: String = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let w: String = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return w.isEmpty && (!n.isEmpty || reframed != nil)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        Text("From")
                            .foregroundStyle(.secondary)
                        TextField("Your name", text: $name)
                            .textContentType(.name)
                            .submitLabel(.next)
                            .focused($field, equals: .name)
                            .onSubmit { field = .note }
                            .accessibilityIdentifier("feedback-name")
                    }
                    if needsName {
                        // Why Save is off (the owner, Dec. 13, 2026, on a new iPad: "The save button is greyed out").
                        Text("Add your name to save the note.")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .accessibilityIdentifier("feedback-needs-name")
                    }
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 8) {
                            if let shot = draft.screenshot {
                                thumbnail(shot)
                            }
                            if let after = reframed?.picture {
                                Image(systemName: "arrow.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                thumbnail(after)
                                    .accessibilityIdentifier("feedback-reframed")
                            }
                        }
                        TextField(reframed == nil ? "What should change?" : "Anything else? (optional)", text: $note,
                                  axis: .vertical)
                            .lineLimit(5...12)
                            .focused($field, equals: .note)
                            .accessibilityIdentifier("feedback-note")
                    }
                    if draft.reframe != nil {
                        Button {
                            field = nil
                            reframing = true
                        } label: {
                            Label(reframed == nil ? "Reframe the photo" : "Reframe it again", systemImage: "crop")
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("feedback-reframe")
                        if let r = reframed {
                            Text(r.hand == nil ? "Back to the app's own framing. Save to keep it on this phone."
                                               : "Reframed. Save to send it and see it this way on this phone.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(draft.context, id: \.self) { line in
                            Text("\(line.key): \(line.value)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Divider()
                    saved
                }
                .padding()
            }
            .navigationTitle("Feedback")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!ready)
                }
            }
        }
        .onAppear { field = name.isEmpty ? Field.name : Field.note }
        .sheet(isPresented: Binding(get: { sharing != nil }, set: { if !$0 { sharing = nil } })) {
            ActivityView(items: sharing ?? [])
        }
        .fullScreenCover(isPresented: $reframing) {
            if let t = draft.reframe {
                ReframeView(target: t, screen: draft.screen, start: reframeStart(t)) { done in
                    reframed = done
                }
            }
        }
    }

    private func thumbnail(_ picture: UIImage) -> some View {
        Image(uiImage: picture)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 84)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black.opacity(0.15)))
    }

    /// Reframing starts from the framing on screen, or from the one just chosen.
    private func reframeStart(_ t: ReframeTarget) -> HandFraming {
        if let r = reframed {
            return r.hand ?? ReframeView.appFraming(t, on: draft.screen)
        }
        return ReframeView.shownFraming(t, on: draft.screen)
    }

    private func save() {
        Tester.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var text: String = note.trimmingCharacters(in: .whitespacesAndNewlines)
        var context: [FeedbackItem.Line] = draft.context
        var shot: UIImage? = draft.screenshot
        var record: FeedbackReframe?
        if let r = reframed, let t = draft.reframe {
            let app: HandFraming = ReframeView.appFraming(t, on: draft.screen)
            let place: String = t.inStory ? "in the story, at the photo's break" : "on the edition"
            context.append(.init(key: "Reframed by hand", value: (r.hand?.line ?? "back to the app's own framing")
                                 + ", " + place))
            context.append(.init(key: "The app's framing", value: app.line))
            if text.isEmpty {
                text = r.hand == nil ? "Back to the app's own framing for this photo." : "Reframed the photo."
            }
            shot = Feedback.beforeAfter(draft.screenshot, r.picture,
                                        afterLabel: r.hand == nil ? "The app's framing" : "Reframed by hand")
            record = FeedbackReframe(photo: t.photo.src, hand: r.hand, app: app, inStory: t.inStory)
            PhotoLab.shared.setHand(r.hand, for: t.photo.src)
            recordReframe(r, t, app: app)
        }
        feedback.add(note: text, context: context, screenshot: shot, detections: draft.detections, reframe: record)
        dismiss()
        Task { @MainActor in
            await FeedbackStore.shared.sendPending()
        }
    }

    /// A photo reframed, for our CDP: the framing chosen beside the app's, with what the app knew of the photo,
    /// so the framing rules can be compared with what people choose, and improved.
    private func recordReframe(_ r: Reframed, _ t: ReframeTarget, app: HandFraming) {
        let screen: ScreenSize = draft.screen
        let p: Photo = PhotoLab.shared.automatic(t.photo)
        // On the iPad's landscape layout, the iPad's own framing (subject left of the deck, or in the window).
        let pad: PadLayout? = ReframeView.padLayout(on: screen)
        var auto: PhotoFrame = Framing.frame(p, on: screen)
        var reasons: String = Framing.reasons(p, on: screen).joined(separator: "; ")
        if let pad {
            let at = ReframeView.padPlace(pad, inStory: t.inStory)
            auto = PadFraming.frame(p, box: at.box, open: at.open)
            reasons = t.inStory ? "the iPad's: covering the story's window, the region in the middle"
                                : "the iPad's: the region in the open space left of the deck"
        }
        let r0 = p.region
        var data: [String: EventValue] = [
            "photo": .text(t.photo.src),
            "place": .text(t.inStory ? "story" : "edition"),
            "layout": .text(pad == nil ? "phone" : "ipad landscape"),
            "screen": .text("\(Int(screen.width))x\(Int(screen.height))"),
            "photo_size": .text("\(Int(p.width))x\(Int(p.height))"),
            "kind": .text("\(p.kind)"),
            "region": .list([r0.x0, r0.y0, r0.x1, r0.y1].map { String(format: "%.3f", $0) }),
            "app_zoom": .number(app.zoom),
            "app_focus_x": .number(app.focusX),
            "app_focus_y": .number(app.focusY),
            "app_fills": .flag(auto.fillsScreen),
            "reasons": .text(String(reasons.prefix(2000))),
        ]
        if let h = r.hand {
            data["zoom"] = .number(h.zoom)
            data["focus_x"] = .number(h.focusX)
            data["focus_y"] = .number(h.focusY)
        } else {
            data["back_to_app"] = .flag(true)
        }
        EventRecorder.shared.record("photo_reframed", story: t.storyID.isEmpty ? nil : t.storyID,
                                    edition: t.editionID, data)
    }

    /// Where the saved notes are: sent, waiting, or kept on the phone (builds without the upload key).
    private var status: String {
        let waiting: Int = feedback.waiting
        if FeedbackUpload.configured == nil {
            return "This build keeps notes on the phone. Share them to send them."
        }
        if feedback.sending { return "Sending…" }
        if waiting == 0 { return "All sent." }
        let count: String = waiting == 1 ? "1 note" : "\(waiting) notes"
        if let problem = feedback.problem {
            return "\(count) not sent yet (\(problem)). The app tries again each time it opens."
        }
        return "\(count) waiting to send."
    }

    /// The notes saved so far: where they are, share them (each as a picture, plus feedback.json), or delete
    /// them from the phone.
    @ViewBuilder
    private var saved: some View {
        let n: Int = feedback.items.count
        if n == 0 {
            Text(FeedbackUpload.configured == nil ? "Saved notes stay on the phone until you share them."
                                                  : "Saved notes are sent to the app's team right away.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else {
            Text(n == 1 ? "1 saved note" : "\(n) saved notes")
                .font(.subheadline.weight(.semibold))
            Text(status)
                .font(.footnote)
                .foregroundStyle(.secondary)
            if FeedbackUpload.configured != nil, feedback.waiting > 0, !feedback.sending {
                Button {
                    Task { @MainActor in
                        await FeedbackStore.shared.sendPending()
                    }
                } label: {
                    Label("Try sending again", systemImage: "arrow.clockwise")
                }
            }
            Button {
                sharing = feedback.exportFiles()
            } label: {
                Label("Share them", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Label("Delete them from this phone", systemImage: "trash")
            }
            .confirmationDialog("Delete all \(n) saved notes from this phone?", isPresented: $confirmDelete,
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) { feedback.deleteAll() }
            }
        }
    }
}

/// The system's share sheet.
struct ActivityView: UIViewControllerRepresentable {
    let items: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
