//
//  MarkdownColorPalette.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//
import SwiftUI

/// A mapping of color names to `Color` values used to resolve `{name}text{}` spans.
///
/// Custom entries override built-in names, and you can introduce entirely new names:
/// ```swift
/// .markdownColorPalette(MarkdownColorPalette(["brand": .accentColor, "danger": .red]))
/// ```
public struct MarkdownColorPalette: Sendable {
    public enum MarkdownColor: Equatable, Hashable, Sendable {
        case clear
        case red, blue, green, purple, orange, yellow, pink, teal, indigo
        case black, white, gray
        case primary, secondary, accent, tertiary
        case block
        case border
        case shadow
        case cardBackground
        case positiveBackground
        case positiveBorder
        case neutralBackground
        case neutralBorder
        case negativeBackground
        case negativeBorder
        case selectedBackground
        case defaultBackground
        case selectedTextColor
        case defaultTextColor
        case codeBackground
        case codeText
        case custom(String)

        var color: Color {
            switch self {
            case .clear:      return .clear
            case .red:        return .red
            case .blue:       return .blue
            case .green:      return .green
            case .purple:     return .purple
            case .orange:     return .orange
            case .yellow:     return .yellow
            case .pink:       return .pink
            case .teal:       return .teal
            case .indigo:     return .indigo
            case .black:      return .black
            case .white:      return .white
            case .gray:       return .gray
            case .primary:    return .primary
            case .secondary:  return .secondary
            case .accent:     return .accentColor
            case .tertiary:   return .markdownTertiaryLabel
            case .block:      return .black
            case .border:     return .gray.opacity(0.2)
            case .shadow:     return .black.opacity(0.06)
            case .cardBackground:
                #if os(macOS)
                return Color(NSColor.windowBackgroundColor)
                #else
                return Color(UIColor.secondarySystemGroupedBackground)
                #endif
            case .positiveBackground: return .green.opacity(0.12)
            case .positiveBorder:     return .green.opacity(0.35)
            case .neutralBackground:  return .gray.opacity(0.1)
            case .neutralBorder:      return .gray.opacity(0.25)
            case .negativeBackground: return .red.opacity(0.09)
            case .negativeBorder:     return .red.opacity(0.3)
            case .defaultBackground:
                #if os(macOS)
                return Color(NSColor.windowBackgroundColor)
                #else
                return Color(UIColor.systemBackground)
                #endif
            case .selectedBackground: return .primary
            case .defaultTextColor:   return .primary
            case .selectedTextColor:
                #if os(macOS)
                return Color(NSColor.windowBackgroundColor)
                #else
                return Color(UIColor.systemBackground)
                #endif
            case .codeBackground:
                #if os(macOS)
                return Color(NSColor.quaternaryLabelColor).opacity(0.25)
                #else
                return Color(UIColor.secondarySystemFill)
                #endif
            case .codeText:
                return .primary
            case .custom(let token):
                if token.hasPrefix("#"), let hexColor = Color(hex: token) {
                    return hexColor
                }
                return .primary
            }
        }

        static func color(for name: String) -> MarkdownColor {
            switch name.lowercased() {
            case "clear":           return .clear
            case "red":             return .red
            case "blue":            return .blue
            case "green":           return .green
            case "purple":          return .purple
            case "orange":          return .orange
            case "yellow":          return .yellow
            case "pink":            return .pink
            case "teal":            return .teal
            case "indigo":          return .indigo
            case "black":           return .black
            case "white":           return .white
            case "gray":    return .gray
            case "primary":         return .primary
            case "secondary":       return .secondary
            case "accent":          return .accent
            case "tertiary":        return .tertiary
            case "block":           return .block
            case "border":          return .border
            case "shadow":              return .shadow
            case "cardbackground":      return .cardBackground
            case "positivebackground":  return .positiveBackground
            case "positiveborder":      return .positiveBorder
            case "neutralbackground":   return .neutralBackground
            case "neutralborder":       return .neutralBorder
            case "negativebackground":  return .negativeBackground
            case "negativeborder":      return .negativeBorder
            case "defaultbackground":   return .defaultBackground
            case "selectedbackground":  return .selectedBackground
            case "defaulttextcolor":    return .defaultTextColor
            case "selectedtextcolor":   return .selectedTextColor
            case "codebackground":      return .codeBackground
            case "codetext":            return .codeText
            default:                    return .custom(name)
            }
        }

        var name: String {
            switch self {
            case .clear:            return "clear"
            case .red:              return "red"
            case .blue:             return "blue"
            case .green:            return "green"
            case .purple:           return "purple"
            case .orange:           return "orange"
            case .yellow:           return "yellow"
            case .pink:             return "pink"
            case .teal:             return "teal"
            case .indigo:           return "indigo"
            case .black:            return "black"
            case .white:            return "white"
            case .gray:             return "gray"
            case .primary:          return "primary"
            case .secondary:        return "secondary"
            case .accent:           return "accent"
            case .tertiary:         return "tertiary"
            case .block:            return "block"
            case .border:           return "border"
            case .shadow:               return "shadow"
            case .cardBackground:       return "cardBackground"
            case .positiveBackground:   return "positiveBackground"
            case .positiveBorder:     return "positiveBorder"
            case .neutralBackground:  return "neutralBackground"
            case .neutralBorder:      return "neutralBorder"
            case .negativeBackground: return "negativeBackground"
            case .negativeBorder:     return "negativeBorder"
            case .defaultTextColor:   return "defaultTextColor"
            case .defaultBackground:  return "defaultBackground"
            case .selectedTextColor:  return "selectedTextColor"
            case .selectedBackground: return "selectedBackground"
            case .codeBackground:     return "codeBackground"
            case .codeText:           return "codeText"
            case .custom(let name):   return name
            }
        }
    }

    var colors: [String: Color]

    public init(_ colors: [String: Color] = [:]) {
        self.colors = colors
    }

    public static let `default` = MarkdownColorPalette()

    public func color(for markdownColor: MarkdownColor) -> Color {
        if let color = colors[markdownColor.name] {
            return color
        } 
        return markdownColor.color
    }

    public func color(for name: String) -> Color {
        if let color = colors[name] {
            return color
        }
        return MarkdownColor.color(for: name).color
    }
}

extension Color {
    public init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard !cleaned.isEmpty, cleaned.allSatisfy(\.isHexDigit) else { return nil }
        var int: UInt64 = 0
        guard Scanner(string: cleaned).scanHexInt64(&int) else { return nil }
        let r, g, b, a: Double
        switch cleaned.count {
        case 3: // RGB (12-bit)
            r = Double((int >> 8) & 0xF) / 15.0
            g = Double((int >> 4) & 0xF) / 15.0
            b = Double(int & 0xF) / 15.0
            a = 1.0
        case 4: // RGBA (16-bit)
            r = Double((int >> 12) & 0xF) / 15.0
            g = Double((int >> 8) & 0xF) / 15.0
            b = Double((int >> 4) & 0xF) / 15.0
            a = Double(int & 0xF) / 15.0
        case 6: // RRGGBB (24-bit)
            r = Double((int >> 16) & 0xFF) / 255.0
            g = Double((int >> 8) & 0xFF) / 255.0
            b = Double(int & 0xFF) / 255.0
            a = 1.0
        case 8: // RRGGBBAA (32-bit)
            r = Double((int >> 24) & 0xFF) / 255.0
            g = Double((int >> 16) & 0xFF) / 255.0
            b = Double((int >> 8) & 0xFF) / 255.0
            a = Double(int & 0xFF) / 255.0
        default:
            return nil
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    static var markdownTertiaryLabel: Color {
        #if os(macOS)
        return Color(NSColor.tertiaryLabelColor)
        #else
        return Color(UIColor.tertiaryLabel)
        #endif
    }
}

// MARK: - Color Palette Environment

private struct MarkdownColorPaletteKey: EnvironmentKey {
    static let defaultValue = MarkdownColorPalette.default
}

extension EnvironmentValues {
    var markdownColorPalette: MarkdownColorPalette {
        get { self[MarkdownColorPaletteKey.self] }
        set { self[MarkdownColorPaletteKey.self] = newValue }
    }
}

extension View {
    /// Overrides or extends the named colors available to `{name}text{}` spans
    /// inside any MarkdownView in the view hierarchy.
    public func markdownColorPalette(_ palette: MarkdownColorPalette) -> some View {
        environment(\.markdownColorPalette, palette)
    }
}
