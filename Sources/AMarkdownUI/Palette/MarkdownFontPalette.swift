//
//  MarkdownFontPalette.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//
import SwiftUI

public struct MarkdownFontPalette: Sendable {
    public enum MarkdownFont: Equatable, Hashable, Sendable {
        case largeTitle, title, title2, title3
        case headline, subheadline
        case body, callout, caption, caption2, footnote
        case custom(String)

        var font: Font? {
            switch self {
            case .largeTitle:   return .largeTitle
            case .title:        return .title
            case .title2:       return .title2
            case .title3:       return .title3
            case .headline:     return .headline
            case .subheadline:  return .subheadline
            case .body:         return .body
            case .callout:      return .callout
            case .caption:      return .caption
            case .caption2:     return .caption2
            case .footnote:     return .footnote
            case .custom:       return nil
            }
        }
        var name: String {
            switch self {
            case .largeTitle:           return "largetitle"
            case .title:                return "title"
            case .title2:               return "title2"
            case .title3:               return "title3"
            case .headline:             return "headline"
            case .subheadline:          return "subheadline"
            case .body:                 return "body"
            case .callout:              return "callout"
            case .caption:              return "caption"
            case .caption2:             return "caption2"
            case .footnote:             return "footnote"
            case .custom(let name):     return name
            }
        }

        static func font(for name: String) -> MarkdownFont {
            switch name {
            case "largetitle":  return .largeTitle
            case "title":       return .title
            case "title2":      return .title2
            case "title3":      return .title3
            case "headline":    return .headline
            case "subheadline": return .subheadline
            case "body":        return .body
            case "callout":     return .callout
            case "caption":     return .caption
            case "caption2":    return .caption2
            case "footnote":    return .footnote
            default:            return .custom(name)
            }
        }
    }

    var fonts: [String: Font]

    public init(_ fonts: [String: Font] = [:]) {
        self.fonts = Dictionary(
            uniqueKeysWithValues: fonts.map { ($0.key.lowercased(), $0.value) }
        )
    }

    public static let `default` = MarkdownFontPalette()

    func font(for markdownFont: MarkdownFont) -> Font? {
        if let font = fonts[markdownFont.name] {
            return font
        } else if case .custom(let name) = markdownFont {
            return fonts[name]
        }
        return markdownFont.font
    }
}

// MARK: - Font Palette Environment

private struct MarkdownFontPaletteKey: EnvironmentKey {
    static let defaultValue = MarkdownFontPalette.default
}

extension EnvironmentValues {
    var markdownFontPalette: MarkdownFontPalette {
        get { self[MarkdownFontPaletteKey.self] }
        set { self[MarkdownFontPaletteKey.self] = newValue }
    }
}

extension View {
    /// Overrides or extends the named fonts available to `{.style}text{}` spans
    /// inside any MarkdownView in the view hierarchy.
    public func markdownFontPalette(_ palette: MarkdownFontPalette) -> some View {
        environment(\.markdownFontPalette, palette)
    }
}
