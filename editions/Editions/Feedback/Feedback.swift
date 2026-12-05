import EditionsCore
import SwiftUI
import UIKit

/// For testing (the owner, Dec. 5, 2026; to come out before the app ships): a small button always in the
/// bottom-right corner. Tapping it takes a picture of the screen (without the button), notes where the app is
/// (the story, the photo and how it's framed, the scroll, gallery mode's zoom) and asks what should change.
/// Notes collect on the phone until they're sent: each as one picture, the screenshot with the note and the
/// details under it, plus all of them in feedback.json. Nothing leaves the phone unless the tester sends it.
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

/// One note: what the tester wrote, when, and where the app was.
struct FeedbackItem: Codable, Identifiable {
    struct Line: Codable, Hashable {
        let key: String
        let value: String
    }

    let id: String
    let date: Date
    var note: String
    var context: [Line]
}

/// The notes on the phone, in Documents/Feedback/<id>/ (feedback.json and screen.png).
@Observable
final class FeedbackStore {
    static let shared = FeedbackStore()

    private(set) var items: [FeedbackItem] = []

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

    func add(note: String, context: [FeedbackItem.Line], screenshot: UIImage?) {
        let date = Date()
        let id = Self.stamp(date)
        let item = FeedbackItem(id: id, date: date, note: note, context: context)
        let dir = folder.appendingPathComponent(id, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let png = screenshot?.pngData() {
            try? png.write(to: dir.appendingPathComponent("screen.png"))
        }
        if let data = try? Self.encoder().encode(item) {
            try? data.write(to: dir.appendingPathComponent("feedback.json"))
        }
        items.append(item)
    }

    func screenshot(_ item: FeedbackItem) -> UIImage? {
        let file = folder.appendingPathComponent(item.id).appendingPathComponent("screen.png")
        return UIImage(contentsOfFile: file.path)
    }

    func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
        items = []
    }

    /// The files to send: each note as one picture, and all of them in feedback.json.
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
        if let data = try? Self.encoder().encode(items), (try? data.write(to: json)) != nil {
            urls.append(json)
        }
        return urls
    }

    /// A note as one picture: the screenshot, then the note in bold and the details in small type.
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
        for line in item.context {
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

    private static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    /// "2026-12-05-070123": when the note was taken, which also orders them.
    private static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return f.string(from: date)
    }
}

/// A note being written: the screenshot and where the app was when the button was tapped.
struct FeedbackDraft: Identifiable {
    let id = UUID()
    let screenshot: UIImage?
    let context: [FeedbackItem.Line]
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
        hidden = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 80_000_000)
            let shot = Feedback.captureScreen()
            hidden = false
            draft = FeedbackDraft(screenshot: shot, context: context)
        }
    }
}

/// What should change: a note on the screenshot, saved with the rest; and the notes saved so far, to send.
struct FeedbackSheet: View {
    let draft: FeedbackDraft
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var sending: [URL]?
    @State private var confirmDelete = false
    @FocusState private var typing: Bool
    private let feedback = FeedbackStore.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 12) {
                        if let shot = draft.screenshot {
                            Image(uiImage: shot)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 84)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black.opacity(0.15)))
                        }
                        TextField("What should change?", text: $note, axis: .vertical)
                            .lineLimit(5...12)
                            .focused($typing)
                            .accessibilityIdentifier("feedback-note")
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
                    Button("Save") {
                        feedback.add(note: note, context: draft.context, screenshot: draft.screenshot)
                        dismiss()
                    }
                    .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .onAppear { typing = true }
        .sheet(isPresented: Binding(get: { sending != nil }, set: { if !$0 { sending = nil } })) {
            ActivityView(items: sending ?? [])
        }
    }

    /// The notes saved so far: send them all (each as a picture, plus feedback.json), or delete them.
    @ViewBuilder
    private var saved: some View {
        let n: Int = feedback.items.count
        if n == 0 {
            Text("Saved notes stay on the phone until you send them.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else {
            Text(n == 1 ? "1 saved note" : "\(n) saved notes")
                .font(.subheadline.weight(.semibold))
            Button {
                sending = feedback.exportFiles()
            } label: {
                Label("Send them", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Label("Delete the saved notes", systemImage: "trash")
            }
            .confirmationDialog("Delete all \(n) saved notes?", isPresented: $confirmDelete, titleVisibility: .visible) {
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
