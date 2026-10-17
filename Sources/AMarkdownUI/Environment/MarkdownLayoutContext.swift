//
//  MarkdownLayoutContext.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/11/26.
//

import SwiftUI

/// Represents the spatial layout context governing child blocks in MarkdownUI.
public enum MarkdownLayoutContext: Equatable, Hashable, Sendable {
    /// Vertical document reading flow (VStack / Root prose).
    /// Enforces 65–75 CPL readability clamp (~720pt) on wide screens.
    case vertical

    /// Horizontal side-by-side row (HStack).
    /// Paragraphs hug natural bounds (maxWidth: nil).
    case horizontal

    /// Wrapping flow layout for chips/tags (MarkdownFlowLayout).
    /// Paragraphs hug natural bounds (maxWidth: nil).
    case flex

    /// Uniform multi-column grid (MarkdownGridLayout).
    /// Paragraphs wrap to cell proposal (maxWidth: nil).
    case grid

    /// Adaptive multi-column flex wrap (AdaptiveFlexLayout).
    /// Paragraphs preserve natural intrinsic measurement (maxWidth: nil).
    case auto

    /// Horizontal card pager (MarkdownCarouselContainer).
    /// Paragraphs wrap to card page width (maxWidth: nil).
    case carousel
}

private struct MarkdownLayoutContextKey: EnvironmentKey {
    static let defaultValue: MarkdownLayoutContext = .vertical
}

extension EnvironmentValues {
    /// The spatial layout context currently governing child block layout.
    public var markdownLayoutContext: MarkdownLayoutContext {
        get { self[MarkdownLayoutContextKey.self] }
        set { self[MarkdownLayoutContextKey.self] = newValue }
    }
}

extension MarkdownLayoutContext {
    /// Indicates whether the current layout context is a wrapping flow layout (chips/tags).
    public var isFlow: Bool {
        self == .flex
    }

    /// Indicates whether child cards should stretch to fill container height (uniform card height).
    public var fillsContainerHeight: Bool {
        self == .grid || self == .carousel
    }

    /// Indicates whether child cards expand to fill the allocated container width.
    public var fillsContainerWidth: Bool {
        switch self {
        case .vertical, .grid, .carousel:
            return true
        case .horizontal, .flex, .auto:
            return false
        }
    }
}

