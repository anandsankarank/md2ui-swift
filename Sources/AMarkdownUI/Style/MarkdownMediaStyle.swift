//
//  MarkdownMediaStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import SwiftUI

// MARK: - Audio Configuration & Style Renderer

public struct MarkdownAudioConfiguration: Sendable {
    public let media: MarkdownMedia
    public let isPlaying: Bool
    public let currentTime: Double
    public let duration: Double
    public let timeDisplay: String
    public let progress: Double
    public let togglePlayPause: @MainActor () -> Void
    public let seek: @MainActor (Double) -> Void

    public init(
        media: MarkdownMedia,
        isPlaying: Bool,
        currentTime: Double,
        duration: Double,
        timeDisplay: String,
        progress: Double,
        togglePlayPause: @escaping @MainActor () -> Void,
        seek: @escaping @MainActor (Double) -> Void
    ) {
        self.media = media
        self.isPlaying = isPlaying
        self.currentTime = currentTime
        self.duration = duration
        self.timeDisplay = timeDisplay
        self.progress = progress
        self.togglePlayPause = togglePlayPause
        self.seek = seek
    }
}

public struct MarkdownAudioPlayerStyleView: View {
    public let configuration: MarkdownAudioConfiguration

    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette

    public init(configuration: MarkdownAudioConfiguration) {
        self.configuration = configuration
    }

    public var body: some View {
        HStack(spacing: 14) {
            // Artwork / Icon
            artworkView

            // Title & Info & Scrubber
            VStack(alignment: .leading, spacing: 4) {
                trackHeaderView
                scrubberView
            }

            // Play / Pause Button
            playButtonView
        }
    }

    @ViewBuilder
    private var artworkView: some View {
        ZStack {
            Circle()
                .fill(colorPalette.color(for: .accent).opacity(0.12))
                .frame(width: 44, height: 44)

            if let poster = configuration.media.posterUrl, let url = URL(string: poster) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image(systemName: "music.note")
                            .foregroundStyle(colorPalette.color(for: .accent))
                    }
                }
                .frame(width: 44, height: 44)
                .clipShape(Circle())
            } else {
                Image(systemName: configuration.isPlaying ? "waveform" : "music.note")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(colorPalette.color(for: .accent))
            }
        }
    }

    @ViewBuilder
    private var trackHeaderView: some View {
        // Title gets its own wrapping line rather than sharing a row with the artist/time —
        // at larger Dynamic Type sizes a single shared HStack has no room left for any of the
        // three once the title's font grows, which is what was truncating all of them.
        VStack(alignment: .leading, spacing: 2) {
            Text(configuration.media.title ?? "Audio Track")
                .font(fontPalette.font(for: .subheadline))
                .fontWeight(.medium)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 4) {
                if let artist = configuration.media.artist, !artist.isEmpty {
                    Text(artist)
                        .font(fontPalette.font(for: .caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Text(configuration.timeDisplay)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private var scrubberView: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.2))
                    .frame(height: 4)

                Capsule()
                    .fill(colorPalette.color(for: .accent))
                    .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(configuration.progress))), height: 4)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard geo.size.width > 0 else { return }
                        let fraction = Double(value.location.x / geo.size.width)
                        configuration.seek(max(0, min(1, fraction)))
                    }
            )
        }
        .frame(height: 10)
    }

    @ViewBuilder
    private var playButtonView: some View {
        Button(action: {
            configuration.togglePlayPause()
        }) {
            ZStack {
                Circle()
                    .fill(colorPalette.color(for: .accent))
                    .frame(width: 36, height: 36)

                Image(systemName: configuration.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .offset(x: configuration.isPlaying ? 0 : 1)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Media Style Modifier
public struct MarkdownMediaStyle: ViewModifier {
    public let media: MarkdownMedia
    @Environment(\.markdownColorPalette) private var colorPalette

    public init(media: MarkdownMedia) {
        self.media = media
    }

    public func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            decoratedContent(content)

            if let title = media.title, !title.isEmpty, media.kind != .audio {
                captionView(title)
            }
        }
        .frame(maxWidth: (media.width == nil || (media.width ?? 0) == 0) ? .infinity : nil, alignment: .leading)
    }

    @ViewBuilder
    private func decoratedContent(_ content: Content) -> some View {
        let isPlain = media.style == "plain" || media.style == "borderless"
        let cornerRadius: CGFloat = 12

        switch media.kind {
        case .video, .embed:
            if media.resolvedURL != nil || (media.kind == .embed && media.resolvedEmbedURL != nil) {
                let ratio = media.aspectRatio ?? (16.0 / 9.0)
                let base = Color.clear
                    .aspectRatio(ratio, contentMode: .fit)
                    .overlay(
                        content
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    )

                let hasExplicitWidth = (media.width != nil && (media.width ?? 0) > 0)
                Group {
                    if let w = media.width, let h = media.height, w > 0, h > 0 {
                        base.frame(width: w, height: h)
                    } else if let w = media.width, w > 0 {
                        base.frame(maxWidth: w)
                    } else if let h = media.height, h > 0 {
                        base.frame(height: h)
                    } else {
                        base.frame(maxWidth: .infinity)
                    }
                }
                .markdownIgnoreInContainerSizing(!hasExplicitWidth)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay {
                    if !isPlain {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(colorPalette.color(for: .neutralBorder), lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                }
            } else {
                placeholderView(cornerRadius: cornerRadius, isPlain: isPlain)
            }

        case .audio:
            if media.resolvedURL != nil {
                content
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius + 2, style: .continuous)
                            .fill(colorPalette.color(for: .neutralBackground))
                    )
                    .overlay {
                        if !isPlain {
                            RoundedRectangle(cornerRadius: cornerRadius + 2, style: .continuous)
                                .stroke(colorPalette.color(for: .neutralBorder), lineWidth: 1)
                                .allowsHitTesting(false)
                        }
                    }
            } else {
                placeholderView(cornerRadius: cornerRadius, isPlain: isPlain)
            }
        }
    }

    @ViewBuilder
    private func placeholderView(cornerRadius: CGFloat, isPlain: Bool) -> some View {
        let iconName: String = {
            switch media.kind {
            case .video: return "video.slash"
            case .embed: return "play.rectangle"
            case .audio: return "music.note"
            }
        }()
        let defaultTitle: String = {
            switch media.kind {
            case .video: return "Video unavailable"
            case .embed: return "Embed unavailable"
            case .audio: return "Audio unavailable"
            }
        }()

        VStack(spacing: 8) {
            Image(systemName: iconName)
                .font(.title2)
                .foregroundStyle(.secondary)
            Text(media.title ?? defaultTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(media.aspectRatio ?? (media.kind == .audio ? (4.0 / 1.0) : (16.0 / 9.0)), contentMode: .fit)
        .background(colorPalette.color(for: .neutralBackground))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            if !isPlain {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(colorPalette.color(for: .neutralBorder), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    @ViewBuilder
    private func captionView(_ title: String) -> some View {
        Text(title)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }
}

// MARK: - View Extension for Media Decoration

extension View {
    /// Applies the standard MarkdownUI media decoration — aspect ratio, rounded corners,
    /// container strokes, card backgrounds, placeholders, and title captions.
    /// Call inside a custom `.markdownBlockStyle` closure to build on or override defaults.
    public func markdownMedia(media: MarkdownMedia) -> some View {
        self.modifier(MarkdownMediaStyle(media: media))
    }
}
