//
//  MarkdownBackgroundPalette.swift
//  MarkdownUI
//
import SwiftUI

/// A named registry of `MarkdownBackground` values used to resolve group `bg:` attributes.
///
/// Resolution order when a group has a `bg:` attribute:
/// 1. **`MarkdownBackgroundPalette`** — checked first. A name registered here can be a
///    solid color or any gradient type.
/// 2. **`MarkdownColorPalette`** — built-in and custom solid colors.
/// 3. **Style default** — each `style:` variant provides its own built-in background.
///
/// ```swift
/// MarkdownView(markdown: content)
///     .markdownBackgroundPalette(MarkdownBackgroundPalette([
///         "brand":  .linear(colors: [.blue, .purple],
///                           startPoint: .topLeading, endPoint: .bottomTrailing),
///         "sunset": .vertical(.orange, .pink, .purple),
///         "ocean":  .horizontal(.teal, .blue),
///         "frost":  .radial(colors: [.white, .cyan.opacity(0.4)],
///                           center: .center, startRadius: 0, endRadius: 100),
///     ]))
/// ```
public struct MarkdownBackgroundPalette: Sendable {
    var backgrounds: [String: MarkdownBackground]

    public enum MarkdownBackground: @unchecked Sendable {
        /// A solid fill color.
        case solid(Color)
        /// A linear gradient from `startPoint` to `endPoint`.
        case linear(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint)
        /// A radial gradient expanding from `center`.
        case radial(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat)
        /// An angular (conic) gradient centered at `center`.
        case angular(colors: [Color], center: UnitPoint)

        /// Converts this background to `AnyShapeStyle` for use in `.background()`.
        public func resolvedShapeStyle() -> AnyShapeStyle {
            switch self {
            case .solid(let color):
                return AnyShapeStyle(color)
            case .linear(let colors, let start, let end):
                return AnyShapeStyle(LinearGradient(colors: colors, startPoint: start, endPoint: end))
            case .radial(let colors, let center, let startRadius, let endRadius):
                return AnyShapeStyle(RadialGradient(colors: colors, center: center,
                                                    startRadius: startRadius, endRadius: endRadius))
            case .angular(let colors, let center):
                return AnyShapeStyle(AngularGradient(gradient: Gradient(colors: colors), center: center))
            }
        }
    }

    public init(_ backgrounds: [String: MarkdownBackground] = [:]) {
        var normalized: [String: MarkdownBackground] = [:]
        for (key, value) in backgrounds {
            normalized[key.lowercased()] = value
        }
        self.backgrounds = normalized
    }

    public static let `default` = MarkdownBackgroundPalette()

    // MARK: - Built-in named backgrounds

    /// Built-in gradient backgrounds that work without any host-app registration.
    /// Custom entries in `backgrounds` override these when the names collide.
    private static let builtIn: [String: MarkdownBackground] = [
        "positivegradient": .vertical(.green.opacity(0.22), .green.opacity(0.05)),
        "negativegradient": .vertical(.red.opacity(0.18), .red.opacity(0.04)),
        "neutralgradient":  .vertical(.gray.opacity(0.14), .gray.opacity(0.04)),
        "warninggradient":  .vertical(.orange.opacity(0.20), .orange.opacity(0.04)),
    ]

    /// Returns the background for `name` (case-insensitive).
    ///
    /// Resolution order:
    /// 1. Custom entries supplied by the host app via `MarkdownBackgroundPalette([…])`
    /// 2. Built-in library defaults (`positiveGradient`, `negativeGradient`, `neutralGradient`, `warningGradient`)
    /// 3. `nil` — caller falls back to `MarkdownColorPalette`
    func background(for name: String) -> MarkdownBackground? {
        let key = name.lowercased()
        return backgrounds[key] ?? Self.builtIn[key]
    }
}



// MARK: - Convenience factories

public extension MarkdownBackgroundPalette.MarkdownBackground {
    /// Top-to-bottom linear gradient.
    static func vertical(_ colors: Color...) -> MarkdownBackgroundPalette.MarkdownBackground {
        .linear(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    /// Leading-to-trailing linear gradient.
    static func horizontal(_ colors: Color...) -> MarkdownBackgroundPalette.MarkdownBackground {
        .linear(colors: colors, startPoint: .leading, endPoint: .trailing)
    }

    /// Top-leading to bottom-trailing diagonal gradient.
    static func diagonal(_ colors: Color...) -> MarkdownBackgroundPalette.MarkdownBackground {
        .linear(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}


// MARK: - Environment key

private struct MarkdownBackgroundPaletteKey: EnvironmentKey {
    static let defaultValue = MarkdownBackgroundPalette.default
}

extension EnvironmentValues {
    var markdownBackgroundPalette: MarkdownBackgroundPalette {
        get { self[MarkdownBackgroundPaletteKey.self] }
        set { self[MarkdownBackgroundPaletteKey.self] = newValue }
    }
}

extension View {
    /// Registers named background fills (solid colors or gradients) for group `bg:` resolution.
    ///
    /// Names registered here take precedence over `MarkdownColorPalette`. Use this to assign
    /// gradient or custom backgrounds to token names that markdown `bg:` can reference.
    public func markdownBackgroundPalette(_ palette: MarkdownBackgroundPalette) -> some View {
        environment(\.markdownBackgroundPalette, palette)
    }
}
