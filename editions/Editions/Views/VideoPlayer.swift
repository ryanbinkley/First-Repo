import AVFoundation
import AVKit
import EditionsCore
import SwiftUI
import UIKit

/// The video player over the app (the owner, Dec. 11, 2026, feedback #94: "a video player that pops up over top of
/// the app to view it? Maybe triggered by a button"): the system's, full screen, playing at once, with its own
/// controls and close button, sound on even with the ring switch off. Closing it brings the reader back where they
/// were in the story.
@MainActor
enum VideoPlayer {
    /// False when there's nothing to play or nothing to show it from.
    static func play(_ video: Video) -> Bool {
        guard let url = video.url, let top = UIApplication.topController else { return false }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        let player = AVPlayer(url: url)
        let screen = AVPlayerViewController()
        screen.player = player
        // Picture in picture would need the app to play in the background.
        screen.allowsPictureInPicturePlayback = false
        screen.modalPresentationStyle = .fullScreen
        top.present(screen, animated: true) { player.play() }
        return true
    }
}

/// The story's videos, under its byline: a button for each, which opens the player (`VideoPlayer`). The story
/// service finds them after the story is on the phone, so they come in when it answers.
struct StoryVideos: View {
    @Environment(EditionStore.self) private var store
    let story: Story
    /// The first videos left out: on the iPad, the first plays in the photo's window (`PadWindowVideo`).
    var from: Int = 0

    var body: some View {
        let all: [Video] = store.videos[story.id] ?? []
        let list: [Video] = Array(all.dropFirst(from))
        if !list.isEmpty {
            VStack(spacing: 8) {
                ForEach(list) { video in
                    Button {
                        if VideoPlayer.play(video) { store.videoPlayed(video, story: story) }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 13, weight: .semibold))
                            Text(video.label(alone: all.count == 1))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .font(TextStyle.button.font)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.readFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(video.label(alone: all.count == 1))
                    .accessibilityHint("Plays it over the story")
                    .accessibilityIdentifier("story-video")
                }
            }
            .padding(.top, 14)
        }
    }
}

/// On the iPad, the story's video plays in its photo's window (the owner, Dec. 14, 2026: "Instead of a button in
/// the sidecar, the photo should have a Play symbol over the top of it, and hitting it plays the video in the spot
/// where the photo is ... the video play window is contained inside the photo frame"). Until then, a play symbol
/// over the photo, with the video's length; a tap anywhere on the photo plays it there, with the system's
/// controls, the rest of the screen as it was. It pauses when the story's cards cover the window, stops when the
/// story closes, and gives the photo back when it ends.
struct PadWindowVideo: View {
    let video: Video
    let size: CGSize
    let corner: Double
    let k: Double
    /// The story's cards cover the window.
    let covered: Bool
    let played: () -> Void

    @Environment(EditionMotion.self) private var motion
    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            if let player {
                PadInlineVideo(player: player)
                    .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                    .accessibilityIdentifier("pad-video")
            } else {
                Button {
                    play()
                } label: {
                    PadPlaySymbol(length: video.length, k: k)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(video.label(alone: true))
                .accessibilityHint("Plays it in the photo's place")
                .accessibilityIdentifier("pad-video-play")
            }
        }
        .frame(width: size.width, height: size.height)
        .onChange(of: covered) { _, now in
            if now { player?.pause() }
        }
        // Playing or not (`EditionMotion.padVideoPlaying`): a swipe sideways over it is its controls'.
        .onChange(of: player.map { ObjectIdentifier($0) }) { _, now in
            motion.padVideoPlaying = now != nil
        }
        .task(id: player.map { ObjectIdentifier($0) }) {
            await ended()
        }
        .onDisappear {
            player?.pause()
            player = nil
            motion.padVideoPlaying = false
        }
    }

    private func play() {
        guard let url = video.url else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        let p = AVPlayer(url: url)
        player = p
        p.play()
        played()
    }

    /// At the video's end, the photo and its play symbol again.
    private func ended() async {
        guard let item = player?.currentItem else { return }
        let done = NotificationCenter.default.notifications(named: AVPlayerItem.didPlayToEndTimeNotification,
                                                            object: item)
        for await _ in done {
            player = nil
            return
        }
    }
}

/// The play symbol over the photo: a round button, and the video's length under it.
private struct PadPlaySymbol: View {
    let length: String
    let k: Double

    var body: some View {
        VStack(spacing: 10 * k) {
            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.5))
                Circle()
                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 2)
                Image(systemName: "play.fill")
                    .font(.system(size: 30 * k, weight: .semibold))
                    .foregroundStyle(.white)
                    .offset(x: 3 * k)
            }
            .frame(width: 84 * k, height: 84 * k)
            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
            if !length.isEmpty {
                Text(length)
                    .font(TextStyle.label.font)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.5), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }
}

/// The system's player, in place: its own controls (and its button to go full screen), no picture in picture.
private struct PadInlineVideo: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let screen = AVPlayerViewController()
        screen.player = player
        screen.allowsPictureInPicturePlayback = false
        screen.entersFullScreenWhenPlaybackBegins = false
        screen.exitsFullScreenWhenPlaybackEnds = true
        screen.videoGravity = .resizeAspect
        screen.view.backgroundColor = .black
        return screen
    }

    func updateUIViewController(_ screen: AVPlayerViewController, context: Context) {
        if screen.player !== player { screen.player = player }
    }
}
