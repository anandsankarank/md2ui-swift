//
//  MarkdownImageAttributes.swift
//  MarkdownUI
//
import CoreGraphics

/// A dimension value for an image — either an absolute point size or a percentage of the container width.
public enum MarkdownImageDimension: Sendable, Hashable {
    /// Fixed size in points.
    case absolute(CGFloat)
    /// Percentage of the available container width (0…100).
    case percentage(CGFloat)
    
    static func parse(_ string: String) -> MarkdownImageDimension? {
        if string.hasSuffix("%"), let n = Double(string.dropLast()) {
            return .percentage(CGFloat(n))
        }
        if let n = Double(string) { return .absolute(CGFloat(n)) }
        return nil
    }
}

/// Visual attributes carried by a block image.
///
/// Set via curly-brace attributes appended to the standard image syntax:
/// ```markdown
/// ![alt](url){style:circle size:80}
/// ![alt](url){style:rounded size:400x200}
/// ![alt](url){style:square width:50%}
/// ![alt](url){style:original height:200}
/// ```
///
/// Supported keys inside `{…}`:
/// | Key | Values |
/// |-----|--------|
/// | `style` | `rounded` (default) · `circle` · `square` · `original` |
/// | `size` | `80` (square) · `200x150` (W×H in points) |
/// | `width` | `200` (points) · `50%` (percent of container) |
/// | `height` | `150` (points) |
public struct MarkdownImageAttributes: Sendable, Hashable {

    /// Clip shape applied to the image.
    public enum Shape: String, Sendable, Hashable {
        /// Rounded-rectangle clip with an 8 pt corner radius — **default**.
        case rounded
        /// Circular clip; forces a 1:1 square crop.
        case circle
        /// Rectangular clip; forces a 1:1 square crop with no rounding.
        case square
        /// No clip; image renders at its natural aspect ratio.
        case original
    }

    public let shape: Shape
    /// Explicit width. `nil` = stretch to full available width.
    public let width: MarkdownImageDimension?
    /// Explicit height. `nil` = derived from aspect ratio / shape.
    public let height: MarkdownImageDimension?
    /// When `true`, the image escapes its container's padding to fill the container edge-to-edge
    /// (horizontal + top). Use inside group cards: `{style:original bleed:true}`.
    public let bleed: Bool

    public static let `default` = MarkdownImageAttributes(shape: .rounded, width: nil, height: nil, bleed: false)

    public init(shape: Shape = .rounded, width: MarkdownImageDimension? = nil, height: MarkdownImageDimension? = nil, bleed: Bool = false) {
        self.shape = shape
        self.width = width
        self.height = height
        self.bleed = bleed
    }

    /// Parses space-separated `key:value` pairs from the content inside `{…}`.
    ///
    /// Supported keys: `style`, `size`, `width`, `height`.
    static func parse(from string: String) -> MarkdownImageAttributes {
        var shape: Shape = .rounded
        var width: MarkdownImageDimension? = nil
        var height: MarkdownImageDimension? = nil
        var bleed = false

        for part in string.components(separatedBy: .whitespaces) where !part.isEmpty {
            let kv = part.components(separatedBy: ":")
            guard kv.count == 2 else { continue }
            let key = kv[0]; let value = kv[1]
            switch key {
            case "style":
                shape = Shape(rawValue: value) ?? .rounded
            case "size":
                if let xRange = value.range(of: "x") {
                    let wStr = String(value[value.startIndex..<xRange.lowerBound])
                    let hStr = String(value[xRange.upperBound...])
                    if let w = Double(wStr) { width  = .absolute(CGFloat(w)) }
                    if let h = Double(hStr) { height = .absolute(CGFloat(h)) }
                } else if let n = Double(value) {
                    width = .absolute(CGFloat(n)); height = .absolute(CGFloat(n))
                }
            case "width":
                width = MarkdownImageDimension.parse(value)
            case "height":
                height = MarkdownImageDimension.parse(value)
            case "bleed":
                bleed = (value == "true")
            default: break
            }
        }
        return MarkdownImageAttributes(shape: shape, width: width, height: height, bleed: bleed)
    }
}
