//
//  MarkdownLayoutTraits.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/11/26.
//

import SwiftUI

/// Marks an element as container-following so its space requirement is ignored when
/// calculating the container width, and it is forced to fit the resolved content width.
public struct MarkdownIgnoreInContainerSizingKey: LayoutValueKey {
    public static let defaultValue: Bool = false
}

/// Marks an element as full-bleed within an adaptive vertical layout so that it expands to fill
/// the entire container / screen width even when other sibling elements hug the content reading measure.
public struct MarkdownBleedLayoutKey: LayoutValueKey {
    public static let defaultValue: Bool = false
}

/// Marks an element to be pinned to the bottom edge of its enclosing `AdaptiveVerticalLayout`
/// whenever that layout is given more height than its content actually needs (e.g. a carousel
/// card matched to a taller sibling's height) — automatically applied to a trailing action
/// block by `MarkdownBlockView.renderBlocks`, never authored directly in markdown.
public struct MarkdownBottomAlignedInContainerKey: LayoutValueKey {
    public static let defaultValue: Bool = false
}

extension View {
    /// Marks this view as ignored during parent container width calculation.
    /// Container-following elements (such as standard dividers and tables) fit the resolved
    /// content width rather than dictating the container width.
    public func markdownIgnoreInContainerSizing(_ ignore: Bool = true) -> some View {
        self.layoutValue(key: MarkdownIgnoreInContainerSizingKey.self, value: ignore)
    }

    /// Marks this view as full-bleed within an adaptive vertical layout so that it spans edge-to-edge.
    public func markdownBleedLayout(_ bleed: Bool = true) -> some View {
        self.layoutValue(key: MarkdownBleedLayoutKey.self, value: bleed)
    }

    /// Marks this view to be pinned to the bottom of its enclosing adaptive vertical layout
    /// when that layout has leftover height (see `MarkdownBottomAlignedInContainerKey`).
    public func markdownBottomAlignedInContainer(_ bottomAligned: Bool = true) -> some View {
        self.layoutValue(key: MarkdownBottomAlignedInContainerKey.self, value: bottomAligned)
    }
}

extension DynamicTypeSize {
    /// A heuristic linear scale factor (not an Apple-published constant) used to grow
    /// fixed layout geometry — minimum cell widths, per-item width floors — in step with
    /// Dynamic Type so grid/flex layouts don't keep computing the same cell counts once
    /// text no longer fits the space those constants were tuned for at `.large`.
    var markdownLayoutScaleFactor: CGFloat {
        switch self {
        case .xSmall:         return 0.9
        case .small:          return 0.95
        case .medium:         return 1.0
        case .large:          return 1.0
        case .xLarge:         return 1.1
        case .xxLarge:        return 1.2
        case .xxxLarge:       return 1.3
        case .accessibility1: return 1.5
        case .accessibility2: return 1.7
        case .accessibility3: return 1.9
        case .accessibility4: return 2.1
        case .accessibility5: return 2.3
        @unknown default:     return 1.0
        }
    }
}
