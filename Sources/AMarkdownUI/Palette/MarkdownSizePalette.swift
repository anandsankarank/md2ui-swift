//
//  MarkdownSizePalette.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/4/26.
//
import SwiftUI

public struct MarkdownSizePalette: Sendable {
    public enum MarkdownSize: Hashable, Equatable, Sendable {
        // Generic scale tokens
        case zero
        case xxsMinus
        case xxs
        case xs
        case sm
        case smPlus
        case md
        case lg
        case xl
        case xxl

        // Semantic group card tokens — override these to tune group appearance
        // without affecting other elements that share a generic scale token.
        case defaultCornerRadius
        case defaultBorderWidth
        case defaultShadowRadius
        case defaultVerticalSpacing
        case defaultHorizontalPadding
        case defaultVerticalPadding
        case defaultTextAreaMinHeight
        case custom(String)

        var name: String {
            switch self {
            case .zero: return "zero"
            case .xxsMinus: return "xxs-minus"
            case .xxs: return "xxs"
            case .xs: return "xs"
            case .sm: return "sm"
            case .smPlus: return "sm+plus"
            case .md: return "md"
            case .lg: return "lg"
            case .xl: return "xl"
            case .xxl: return "xxl"
            case .defaultCornerRadius: return "default-corner-radius"
            case .defaultBorderWidth: return "default-border-width"
            case .defaultShadowRadius: return "default-shadow-radius"
            case .defaultVerticalSpacing: return "default-vertical-spacing"
            case .defaultVerticalPadding: return "default-vertical-padding"
            case .defaultHorizontalPadding: return "default-horizontal-padding"
            case .defaultTextAreaMinHeight: return "default-text-area-min-height"
            case .custom(let name): return name
            }
        }

        static func size(for name: String) -> MarkdownSize {
            switch name.lowercased() {
            case "zero": return .zero
            case "xxs-minus": return .xxsMinus
            case "xxs": return .xxs
            case "xs": return .xs
            case "sm": return .sm
            case "sm+plus": return .smPlus
            case "md": return .md
            case "lg": return .lg
            case "xl": return .xl
            case "xxl": return .xxl
            default: return .custom(name)
            }
        }
    }

    var sizes: [String: CGFloat]

    public init(_ sizes: [String: CGFloat] = [:]) {
        self.sizes = Dictionary(
            uniqueKeysWithValues: sizes.map { ($0.key, $0.value) }
        )
    }

    public static let `default` = MarkdownSizePalette()

    func size(for markdownSize: MarkdownSize) -> CGFloat {
        if let custom = sizes[markdownSize.name] { return custom }
        switch markdownSize {
        case .zero:
            return 0
        case .xxsMinus:
            return 1
        case .xxs:
            return 2
        case .xs:
            return 4
        case .sm:
            return 8
        case .smPlus:
            return 12
        case .md:
            return 16
        case .lg:
            return 32
        case .xl:
            return 48
        case .xxl:
            return 64
        case .defaultCornerRadius:
            return 12
        case .defaultBorderWidth:
            return 1
        case .defaultShadowRadius:
            return 4
        case .defaultVerticalSpacing:
            return 12
        case .defaultHorizontalPadding:
            return 12
        case .defaultVerticalPadding:
            return 10
        case .defaultTextAreaMinHeight:
            return 110 // ~5 lines at standard body line height
        default:
            return 0
        }
    }
}

// MARK: - Size Palette Environment

private struct MarkdownSizePaletteKey: EnvironmentKey {
    static let defaultValue = MarkdownSizePalette.default
}

extension EnvironmentValues {
    var markdownSizePalette: MarkdownSizePalette {
        get { self[MarkdownSizePaletteKey.self] }
        set { self[MarkdownSizePaletteKey.self] = newValue }
    }
}

extension View {
    /// Overrides or extends the named sizes available to spacing inside any MarkdownView in the view hierarchy.
    public func markdownSizePalette(_ palette: MarkdownSizePalette) -> some View {
        environment(\.markdownSizePalette, palette)
    }
}
