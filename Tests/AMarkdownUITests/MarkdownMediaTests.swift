//
//  MarkdownMediaTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/20/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

private final class MediaSAXRecorder: MarkdownSAXParserDelegate, @unchecked Sendable {
    var mediaItems: [MarkdownMedia] = []

    func parserDidStartDocument() {}
    func parserDidEndDocument() {}
    func parserDidStartElement(_ tag: MarkdownTag) {
        if case .media(let media) = tag {
            mediaItems.append(media)
        }
    }
    func parserDidEndElement(_ tag: MarkdownTag) {}
    func parserFoundCharacters(_ text: String) {}
}

@Suite("Rich Media & Embeds Component Tests")
@MainActor
struct MarkdownMediaTests {

    private func parseMedia(from markdown: String) -> [MarkdownMedia] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let recorder = MediaSAXRecorder()
        parser.delegate = recorder
        parser.parse()
        return recorder.mediaItems
    }

    private func parseBlocks(from markdown: String) -> [ParsedBlockType] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks
    }

    @Test func testExtendedTagVideoParsing() {
        let md = #"![video: "Product Demo"](https://example.com/demo.mp4){poster:"https://example.com/thumb.jpg" ratio:16/9 loop autoplay}"#
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        let media = items[0]
        #expect(media.kind == .video)
        #expect(media.url == "https://example.com/demo.mp4")
        #expect(media.title == "Product Demo")
        #expect(media.posterUrl == "https://example.com/thumb.jpg")
        #expect(media.aspectRatio != nil)
        if let ratio = media.aspectRatio {
            #expect(abs(ratio - (16.0 / 9.0)) < 0.001)
        }
        #expect(media.loop == true)
        #expect(media.autoplay == true)
        #expect(media.muted == true) // autoplay defaults to muted
    }

    @Test func testExtendedTagAudioParsing() {
        let md = #"![audio: "Podcast Episode 1"](https://example.com/podcast.mp3){artist:"Jane Doe"}"#
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        let media = items[0]
        #expect(media.kind == .audio)
        #expect(media.url == "https://example.com/podcast.mp3")
        #expect(media.title == "Podcast Episode 1")
        #expect(media.artist == "Jane Doe")
    }

    @Test func testExtendedTagEmbedParsing() {
        let md = #"![embed: "Tutorial"](https://www.youtube.com/watch?v=dQw4w9WgXcQ){ratio:16/9}"#
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        let media = items[0]
        #expect(media.kind == .embed)
        #expect(media.url == "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
        #expect(media.title == "Tutorial")
    }

    @Test func testAutoDetectionVideoExtensions() {
        let md = "![Demo](https://cdn.example.com/keynote.mp4)"
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        #expect(items[0].kind == .video)
        #expect(items[0].title == "Demo")
    }

    @Test func testAutoDetectionAudioExtensions() {
        let md = "![Audio Track](https://cdn.example.com/music.m4a)"
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        #expect(items[0].kind == .audio)
        #expect(items[0].title == "Audio Track")
    }

    @Test func testAutoDetectionYouTubeDomain() {
        let md = "![Quick Look](https://youtu.be/dQw4w9WgXcQ)"
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        #expect(items[0].kind == .embed)
        #expect(items[0].title == "Quick Look")
    }

    @Test func testBlockContainerVideoParsing() {
        let md = """
        ::: video https://example.com/keynote.mov
        poster: https://example.com/poster.jpg
        ratio: 16:9
        loop: true
        Keynote Presentation
        :::
        """
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        let media = items[0]
        #expect(media.kind == .video)
        #expect(media.url == "https://example.com/keynote.mov")
        #expect(media.posterUrl == "https://example.com/poster.jpg")
        #expect(media.loop == true)
        #expect(media.title == "Keynote Presentation")
    }

    @Test func testBlockContainerAudioParsing() {
        let md = """
        ::: audio https://example.com/ambient.mp3
        title: Ambient Forest
        artist: Nature Audio
        :::
        """
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        let media = items[0]
        #expect(media.kind == .audio)
        #expect(media.url == "https://example.com/ambient.mp3")
        #expect(media.title == "Ambient Forest")
        #expect(media.artist == "Nature Audio")
    }

    @Test func testSingleLineMediaBlockContainer() {
        let md = #"::: video https://example.com/demo.mp4 poster:"https://example.com/thumb.jpg" :::"#
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        let media = items[0]
        #expect(media.kind == .video)
        #expect(media.url == "https://example.com/demo.mp4")
        #expect(media.posterUrl == "https://example.com/thumb.jpg")
    }

    @Test func testAccumulatorProducesParsedBlockTypeMedia() {
        let md = """
        # Media Showcase
        ![video: "Demo"](https://example.com/demo.mp4)
        """
        let blocks = parseBlocks(from: md)
        let mediaBlocks = blocks.compactMap { block -> MarkdownMedia? in
            if case .media(let m) = block { return m }
            return nil
        }
        #expect(mediaBlocks.count == 1)
        #expect(mediaBlocks[0].kind == .video)
        #expect(mediaBlocks[0].title == "Demo")
    }

    @Test func testMarkdownViewRendersMediaCleanly() {
        let md = """
        ::: card
        ### Featured Stream
        ![video: "Stream"](https://example.com/stream.m3u8){poster:"https://example.com/thumb.jpg"}
        :::
        """
        _ = MarkdownView(markdown: md)
    }

    @Test func testMarkdownMediaStyleDirectApplication() {
        let media = MarkdownMedia(kind: .video, url: "https://example.com/demo.mp4", title: "Demo")
        _ = Text("Preview").markdownMedia(media: media)
    }

    @Test func testConsumingAppCustomMediaBlockStyleIntercept() {
        let md = "![video](https://example.com/demo.mp4)"
        let blocks = parseBlocks(from: md)
        #expect(blocks.contains { if case .media = $0 { return true } else { return false } })
    }

    @Test func testResolvedURL() {
        let validMedia = MarkdownMedia(kind: .video, url: "https://example.com/test.mp4")
        #expect(validMedia.resolvedURL != nil)
        #expect(validMedia.resolvedURL?.absoluteString == "https://example.com/test.mp4")

        let localMedia = MarkdownMedia(kind: .video, url: "/path/to/local.mov")
        #expect(localMedia.resolvedURL != nil)
        #expect(localMedia.resolvedURL?.isFileURL == true)

        let emptyMedia = MarkdownMedia(kind: .video, url: "   ")
        #expect(emptyMedia.resolvedURL == nil)

        let invalidMedia = MarkdownMedia(kind: .video, url: "not a url")
        #expect(invalidMedia.resolvedURL == nil)
    }

    @Test func testResolvedEmbedURLYouTubeAndVimeo() {
        let ytWatch = MarkdownMedia(kind: .embed, url: "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
        #expect(ytWatch.resolvedEmbedURL?.absoluteString == "https://www.youtube.com/embed/dQw4w9WgXcQ?playsinline=1&enablejsapi=1")

        let ytShort = MarkdownMedia(kind: .embed, url: "https://youtu.be/dQw4w9WgXcQ")
        #expect(ytShort.resolvedEmbedURL?.absoluteString == "https://www.youtube.com/embed/dQw4w9WgXcQ?playsinline=1&enablejsapi=1")

        let vimeo = MarkdownMedia(kind: .embed, url: "https://vimeo.com/123456789")
        #expect(vimeo.resolvedEmbedURL?.absoluteString == "https://player.vimeo.com/video/123456789")
    }

    @Test func testPlaceholderRenderedForInvalidURL() {
        let invalidMedia = MarkdownMedia(kind: .video, url: "", title: "Broken Video")
        _ = EmptyView().markdownMedia(media: invalidMedia)
    }

    @Test func testFunctionalViewsInstantiation() {
        let testURL = URL(string: "https://example.com/demo.mp4")!
        let videoView = MarkdownVideoView(url: testURL, autoplay: false, loop: false, muted: false)
        #expect(videoView.url == testURL)
        #expect(!videoView.autoplay)

        let embedView = MarkdownEmbedView(url: testURL)
        #expect(embedView.url == testURL)
    }

    @Test func testYouTubeShortsAndEmbedNormalization() {
        let shortsMedia = MarkdownMedia(kind: .embed, url: "https://www.youtube.com/shorts/abcdef12345")
        #expect(shortsMedia.resolvedEmbedURL?.absoluteString == "https://www.youtube.com/embed/abcdef12345?playsinline=1&enablejsapi=1")

        let rawEmbedMedia = MarkdownMedia(kind: .embed, url: "https://www.youtube.com/embed/abcdef12345")
        #expect(rawEmbedMedia.resolvedEmbedURL?.absoluteString == "https://www.youtube.com/embed/abcdef12345?playsinline=1&enablejsapi=1")

        let helperShorts = MarkdownEmbedHelper.normalizedEmbedURL(from: URL(string: "https://www.youtube.com/shorts/abcdef12345")!)
        #expect(helperShorts.absoluteString == "https://www.youtube.com/embed/abcdef12345?playsinline=1&enablejsapi=1")
    }

    @Test func testWidthAndHeightAttributesParsing() {
        let md = #"![embed](https://example.com/widget){width:400 height:300}"#
        let items = parseMedia(from: md)
        #expect(items.count == 1)
        let media = items[0]
        #expect(media.width == 400)
        #expect(media.height == 300)
        if let ratio = media.aspectRatio {
            #expect(abs(ratio - (400.0 / 300.0)) < 0.001)
        }
    }

    @Test func testIsVideoURLDetection() {
        #expect(MarkdownEmbedHelper.isVideoURL(URL(string: "https://www.youtube.com/watch?v=123")!))
        #expect(MarkdownEmbedHelper.isVideoURL(URL(string: "https://youtu.be/123")!))
        #expect(MarkdownEmbedHelper.isVideoURL(URL(string: "https://player.vimeo.com/video/123")!))
        #expect(MarkdownEmbedHelper.isVideoURL(URL(string: "https://example.com/clip.mp4")!))
        #expect(!MarkdownEmbedHelper.isVideoURL(URL(string: "https://developer.apple.com")!))
        #expect(!MarkdownEmbedHelper.isVideoURL(URL(string: "https://example.com/dashboard")!))
    }

    @Test func testEmbeddedWebAndVideoRendering() {
        let webMedia = MarkdownMedia(kind: .embed, url: "https://example.com/embed-doc", title: "Doc Frame")
        let renderedWeb = EmptyView().markdownMedia(media: webMedia)
        _ = renderedWeb

        let videoMedia = MarkdownMedia(kind: .video, url: "https://example.com/demo.mp4", width: 480, height: 270)
        let renderedVideo = EmptyView().markdownMedia(media: videoMedia)
        _ = renderedVideo
    }
}



