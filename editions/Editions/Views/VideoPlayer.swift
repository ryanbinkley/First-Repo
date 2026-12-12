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

    var body: some View {
        let list: [Video] = store.videos[story.id] ?? []
        if !list.isEmpty {
            VStack(spacing: 8) {
                ForEach(list) { video in
                    Button {
                        if VideoPlayer.play(video) { store.videoPlayed(video, story: story) }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 13, weight: .semibold))
                            Text(video.label(alone: list.count == 1))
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
                    .accessibilityLabel(video.label(alone: list.count == 1))
                    .accessibilityHint("Plays it over the story")
                    .accessibilityIdentifier("story-video")
                }
            }
            .padding(.top, 14)
        }
    }
}
