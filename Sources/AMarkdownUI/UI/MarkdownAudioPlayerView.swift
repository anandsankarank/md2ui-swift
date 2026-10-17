//
//  MarkdownAudioPlayerView.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import SwiftUI
import AVFoundation

struct MarkdownAudioPlayerView: View {
    let media: MarkdownMedia

    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var currentTime: Double = 0
    @State private var duration: Double = 0
    @State private var timeObserverToken: Any?

    var body: some View {
        MarkdownAudioPlayerStyleView(
            configuration: MarkdownAudioConfiguration(
                media: media,
                isPlaying: isPlaying,
                currentTime: currentTime,
                duration: duration,
                timeDisplay: timeDisplay,
                progress: progressFraction,
                togglePlayPause: togglePlayPause,
                seek: seek
            )
        )
        .onAppear {
            setupPlayer()
        }
        .onDisappear {
            teardownPlayer()
        }
    }

    private var progressFraction: Double {
        guard duration > 0 else { return 0 }
        return max(0, min(1, currentTime / duration))
    }

    private var timeDisplay: String {
        guard duration > 0 else { return "0:00" }
        return "\(formatTime(currentTime)) / \(formatTime(duration))"
    }

    private func formatTime(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }

    private func setupPlayer() {
        guard let url = media.resolvedURL else { return }
        let newPlayer = AVPlayer(url: url)

        // Observe duration
        let interval = CMTime(seconds: 0.5, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserverToken = newPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak newPlayer] time in
            guard let player = newPlayer, let item = player.currentItem else { return }
            Task { @MainActor in
                self.currentTime = time.seconds
                if let itemDuration = item.duration.seconds as Double?, !itemDuration.isNaN, itemDuration > 0 {
                    self.duration = itemDuration
                }
            }
        }

        // Loop observer
        if media.loop {
            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: newPlayer.currentItem,
                queue: .main
            ) { [weak newPlayer] _ in
                newPlayer?.seek(to: .zero)
                newPlayer?.play()
            }
        }

        self.player = newPlayer
        if media.autoplay {
            newPlayer.play()
            isPlaying = true
        }
    }

    private func teardownPlayer() {
        if let token = timeObserverToken {
            player?.removeTimeObserver(token)
            timeObserverToken = nil
        }
        player?.pause()
        player = nil
        isPlaying = false
    }

    private func togglePlayPause() {
        guard let player = player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    private func seek(to fraction: Double) {
        guard let player = player, duration > 0 else { return }
        let target = max(0, min(duration, duration * fraction))
        let time = CMTime(seconds: target, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        player.seek(to: time)
        currentTime = target
    }
}
