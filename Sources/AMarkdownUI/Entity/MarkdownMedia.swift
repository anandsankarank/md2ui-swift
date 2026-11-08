//
//  MarkdownMedia.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import Foundation

public enum MarkdownMediaKind: String, Equatable, Hashable, Sendable {
    case video
    case audio
    case embed
}

public struct MarkdownMedia: Equatable, Hashable, Sendable {
    public var id: String
    public var kind: MarkdownMediaKind
    public var url: String
    public var title: String?
    public var artist: String?
    public var posterUrl: String?
    public var aspectRatio: Double?
    public var width: Double?
    public var height: Double?
    public var autoplay: Bool
    public var loop: Bool
    public var muted: Bool
    public var controls: Bool
    public var style: String?

    public init(
        id: String = "",
        kind: MarkdownMediaKind,
        url: String,
        title: String? = nil,
        artist: String? = nil,
        posterUrl: String? = nil,
        aspectRatio: Double? = nil,
        width: Double? = nil,
        height: Double? = nil,
        autoplay: Bool = false,
        loop: Bool = false,
        muted: Bool = false,
        controls: Bool = true,
        style: String? = nil
    ) {
        self.id = id.isEmpty ? "media-\(kind.rawValue)-\(url)" : id
        self.kind = kind
        self.url = url
        self.title = title
        self.artist = artist
        self.posterUrl = posterUrl
        self.aspectRatio = aspectRatio
        self.width = width
        self.height = height
        self.autoplay = autoplay
        self.loop = loop
        self.muted = muted
        self.controls = controls
        self.style = style
    }

    public var resolvedURL: URL? {
        let trimmed = url.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("/") {
            return URL(fileURLWithPath: trimmed)
        }
        guard let u = URL(string: trimmed), u.scheme != nil else { return nil }
        return u
    }

    public var resolvedEmbedURL: URL? {
        let raw = url.trimmingCharacters(in: .whitespaces)
        guard !raw.isEmpty else { return nil }

        // YouTube normalization
        if raw.contains("youtube.com/watch") {
            if let urlComponents = URLComponents(string: raw),
               let videoId = urlComponents.queryItems?.first(where: { $0.name == "v" })?.value {
                return URL(string: "https://www.youtube.com/embed/\(videoId)?playsinline=1&enablejsapi=1")
            }
        } else if raw.contains("youtu.be/") {
            if let videoId = raw.components(separatedBy: "youtu.be/").last?.components(separatedBy: "?").first, !videoId.isEmpty {
                return URL(string: "https://www.youtube.com/embed/\(videoId)?playsinline=1&enablejsapi=1")
            }
        } else if raw.contains("youtube.com/shorts/") {
            if let videoId = raw.components(separatedBy: "youtube.com/shorts/").last?.components(separatedBy: "?").first, !videoId.isEmpty {
                return URL(string: "https://www.youtube.com/embed/\(videoId)?playsinline=1&enablejsapi=1")
            }
        } else if raw.contains("youtube.com/embed/") {
            if !raw.contains("playsinline=1") {
                let sep = raw.contains("?") ? "&" : "?"
                return URL(string: "\(raw)\(sep)playsinline=1&enablejsapi=1")
            }
            return URL(string: raw)
        } else if raw.contains("vimeo.com/") && !raw.contains("player.vimeo.com") {
            if let videoId = raw.components(separatedBy: "vimeo.com/").last?.components(separatedBy: "?").first, !videoId.isEmpty {
                return URL(string: "https://player.vimeo.com/video/\(videoId)")
            }
        }

        return resolvedURL
    }
}

// MARK: - Media Parser Utilities

public enum MarkdownMediaParser {
    public static func detectKind(alt: String, url: String) -> MarkdownMediaKind? {
        let lowerAlt = alt.lowercased().trimmingCharacters(in: .whitespaces)
        let lowerURL = url.lowercased().trimmingCharacters(in: .whitespaces)

        if lowerAlt.hasPrefix("video:") || lowerAlt == "video" { return .video }
        if lowerAlt.hasPrefix("audio:") || lowerAlt == "audio" { return .audio }
        if lowerAlt.hasPrefix("embed:") || lowerAlt == "embed" || lowerAlt.hasPrefix("youtube") || lowerAlt.hasPrefix("vimeo") { return .embed }

        // Auto-detect by extension
        if lowerURL.hasSuffix(".mp4") || lowerURL.hasSuffix(".mov") || lowerURL.hasSuffix(".m3u8") || lowerURL.hasSuffix(".webm") {
            return .video
        }
        if lowerURL.hasSuffix(".mp3") || lowerURL.hasSuffix(".m4a") || lowerURL.hasSuffix(".wav") || lowerURL.hasSuffix(".aac") {
            return .audio
        }
        if lowerURL.contains("youtube.com/") || lowerURL.contains("youtu.be/") || lowerURL.contains("vimeo.com/") {
            return .embed
        }
        return nil
    }

    public static func extractTitle(from alt: String) -> String? {
        let trimmed = alt.trimmingCharacters(in: .whitespaces)
        if let colonIdx = trimmed.firstIndex(of: ":") {
            let after = String(trimmed[trimmed.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
            return cleanQuotes(after)
        }
        let lower = trimmed.lowercased()
        if lower == "video" || lower == "audio" || lower == "embed" || lower == "youtube" || lower == "vimeo" {
            return nil
        }
        return trimmed.isEmpty ? nil : trimmed
    }

    public static func parseAspectRatio(_ string: String) -> Double? {
        let cleaned = string.trimmingCharacters(in: .whitespaces)
        if cleaned.contains("/") {
            let parts = cleaned.components(separatedBy: "/")
            if parts.count == 2, let w = Double(parts[0]), let h = Double(parts[1]), h > 0 {
                return w / h
            }
        } else if cleaned.contains(":") {
            let parts = cleaned.components(separatedBy: ":")
            if parts.count == 2, let w = Double(parts[0]), let h = Double(parts[1]), h > 0 {
                return w / h
            }
        }
        return Double(cleaned)
    }

    public static func cleanQuotes(_ s: String) -> String {
        var str = s.trimmingCharacters(in: .whitespaces)
        if (str.hasPrefix("\"") && str.hasSuffix("\"")) || (str.hasPrefix("'") && str.hasSuffix("'")), str.count >= 2 {
            str.removeFirst()
            str.removeLast()
        }
        return str
    }

    public static func parseAttributes(from text: String) -> [String: String] {
        var result: [String: String] = [:]
        var current = ""
        var inQuotes = false
        var quoteChar: Character = "\""
        var tokens: [String] = []

        for ch in text {
            if (ch == "\"" || ch == "'") {
                if inQuotes && ch == quoteChar {
                    inQuotes = false
                } else if !inQuotes {
                    inQuotes = true
                    quoteChar = ch
                }
                current.append(ch)
            } else if (ch == " " || ch == "\t" || ch == "\n") && !inQuotes {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty {
            tokens.append(current)
        }

        for token in tokens {
            if token.hasPrefix("http://") || token.hasPrefix("https://") || token.hasPrefix("/") {
                result["src"] = cleanQuotes(token)
                continue
            }

            if let delimIdx = token.firstIndex(of: ":") {
                let key = String(token[..<delimIdx]).lowercased().trimmingCharacters(in: .whitespaces)
                let val = String(token[token.index(after: delimIdx)...]).trimmingCharacters(in: .whitespaces)
                result[key] = cleanQuotes(val)
            } else {
                result[token.lowercased()] = "true"
            }
        }
        return result
    }

    public static func buildMedia(
        kind: MarkdownMediaKind,
        url: String,
        defaultTitle: String? = nil,
        attributes: [String: String]
    ) -> MarkdownMedia {
        let poster = attributes["poster"] ?? attributes["posterurl"] ?? attributes["thumb"] ?? attributes["thumbnail"]
        let width = attributes["width"].flatMap { Double($0) }
        let height = attributes["height"].flatMap { Double($0) }
        let ratioStr = attributes["ratio"] ?? attributes["aspectratio"] ?? attributes["aspect-ratio"]
        let ratio: Double? = {
            if let ratioStr, let r = parseAspectRatio(ratioStr) {
                return r
            }
            if let w = width, let h = height, w > 0, h > 0 {
                return w / h
            }
            return (kind == .video || kind == .embed ? (16.0 / 9.0) : nil)
        }()
        let autoplay = attributes["autoplay"] == "true" || attributes["autoplay"] == "1"
        let loop = attributes["loop"] == "true" || attributes["loop"] == "1"
        let muted = attributes["muted"] == "true" || attributes["muted"] == "1" || autoplay
        let controls = attributes["controls"] != "false" && attributes["controls"] != "0"
        let artist = attributes["artist"] ?? attributes["author"]
        let title = attributes["title"] ?? defaultTitle
        let style = attributes["style"]

        return MarkdownMedia(
            kind: kind,
            url: url,
            title: title,
            artist: artist,
            posterUrl: poster,
            aspectRatio: ratio,
            width: width,
            height: height,
            autoplay: autoplay,
            loop: loop,
            muted: muted,
            controls: controls,
            style: style
        )
    }
}

