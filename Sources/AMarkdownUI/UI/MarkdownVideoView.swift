//
//  MarkdownVideoView.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import SwiftUI
import AVKit

struct MarkdownVideoView: View {
    let url: URL
    let autoplay: Bool
    let loop: Bool
    let muted: Bool

    @State private var player: AVPlayer?

    init(url: URL, autoplay: Bool = false, loop: Bool = false, muted: Bool = false) {
        self.url = url
        self.autoplay = autoplay
        self.loop = loop
        self.muted = muted
        let newPlayer = AVPlayer(url: url)
        if muted {
            newPlayer.isMuted = true
        }
        _player = State(initialValue: newPlayer)
    }

    init(media: MarkdownMedia) {
        let resolved = media.resolvedURL ?? URL(fileURLWithPath: "")
        self.init(url: resolved, autoplay: media.autoplay, loop: media.loop, muted: media.muted)
    }

    var body: some View {
        VideoPlayer(player: player)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                setupPlayback()
            }
            .onDisappear {
                player?.pause()
            }
            .onChange(of: url) { newURL in
                updatePlayer(with: newURL)
            }
    }

    private func setupPlayback() {
        guard let player = player else { return }
        if muted {
            player.isMuted = true
        }
        if loop, let item = player.currentItem {
            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: item,
                queue: .main
            ) { [weak player] _ in
                player?.seek(to: .zero)
                player?.play()
            }
        }
        if autoplay {
            player.play()
        }
    }

    private func updatePlayer(with newURL: URL) {
        let newPlayer = AVPlayer(url: newURL)
        if muted {
            newPlayer.isMuted = true
        }
        self.player = newPlayer
        if autoplay {
            newPlayer.play()
        }
    }
}
