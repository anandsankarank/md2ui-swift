//
//  AdaptiveContainerLayout.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/11/26.
//

import SwiftUI

/// A custom SwiftUI Layout for vertical containers (such as cards, columns, and document content)
/// that inspects child elements in the context of the container's available width.
///
/// It distinguishes:
/// - **Content-Driven Children**: inputs clamped to 540pt, paragraphs clamped to 720pt, intrinsic chips/labels
///   which determine the optimal reading/form measure.
/// - **Container-Following Children**: standard dividers (`---`) and tables (`| ... |`) marked with
///   `markdownIgnoreInContainerSizing`, which are excluded from width calculation and forced to fit the resolved content width.
/// - **Full-Bleed Children**: hero banners (`::: hero`) and full dividers (`===`) marked with `markdownBleed`,
///   which expand edge-to-edge to fill the available width.
public struct AdaptiveVerticalLayout: Layout {
    public var spacing: CGFloat
    public var alignment: HorizontalAlignment
    public var maxContainerWidth: CGFloat?
    /// An explicit floor on the resolved container width. Useful when a container's
    /// width-driving children (e.g. small buttons) would otherwise resolve a width too
    /// narrow for a `markdownIgnoreInContainerSizing` sibling (e.g. a table) to render
    /// without wrapping — the table is still excluded from the *max* calculation (so it
    /// never forces blowout), but this raises the floor the resolved width can't go below.
    public var minContainerWidth: CGFloat?
    public var isFullWidth: Bool
    /// When true, this layout reports the full proposed height as its own ideal size
    /// (instead of just its content's natural height) whenever that proposal is taller
    /// than its content needs — e.g. a carousel/grid cell matched to a taller sibling.
    /// This is what lets `placeSubviews` see real "slack" to bottom-pin a trailing
    /// action block against; without it, an ancestor `.frame(maxHeight: .infinity)`
    /// only stretches itself and aligns this layout's natural size within it, so no
    /// slack is ever visible here. Mirrors `markdownFillContainerHeight`.
    public var isFullHeight: Bool

    public init(
        spacing: CGFloat = 16,
        alignment: HorizontalAlignment = .leading,
        maxContainerWidth: CGFloat? = nil,
        minContainerWidth: CGFloat? = nil,
        isFullWidth: Bool = false,
        isFullHeight: Bool = false
    ) {
        self.spacing = spacing
        self.alignment = alignment
        self.maxContainerWidth = maxContainerWidth
        self.minContainerWidth = minContainerWidth
        self.isFullWidth = isFullWidth
        self.isFullHeight = isFullHeight
    }

    /// Caches `computeResolvedInnerWidth`'s result (keyed by the proposed width) across the
    /// `sizeThatFits`/`placeSubviews` pair SwiftUI calls for the same layout pass, since that
    /// computation does two `sizeThatFits` calls per non-ignored child and otherwise gets
    /// redone from scratch by each method — doubling measurement cost for every card/column
    /// in a document, compounding with nesting depth.
    public struct Cache {
        var resolvedWidth: CGFloat?
        var resolvedInnerWidth: CGFloat = 0
    }

    public func makeCache(subviews: Subviews) -> Cache {
        Cache()
    }

    private func cachedResolvedInnerWidth(in availableWidth: CGFloat, subviews: Subviews, cache: inout Cache) -> CGFloat {
        if let resolvedWidth = cache.resolvedWidth, resolvedWidth == availableWidth {
            return cache.resolvedInnerWidth
        }
        let resolved = computeResolvedInnerWidth(in: availableWidth, subviews: subviews)
        cache.resolvedWidth = availableWidth
        cache.resolvedInnerWidth = resolved
        return resolved
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard !subviews.isEmpty else { return .zero }

        if let containerWidth = proposal.width, !containerWidth.isInfinite, containerWidth > 0 {
            // computeResolvedInnerWidth's result is never used below when isFullWidth is true
            // (every child is proposed containerWidth directly) — skip the expensive pass entirely.
            let resolvedInnerWidth = isFullWidth
                ? containerWidth
                : cachedResolvedInnerWidth(in: containerWidth, subviews: subviews, cache: &cache)
            let layoutWidth = isFullWidth ? containerWidth : resolvedInnerWidth

            var totalHeight: CGFloat = 0
            for subview in subviews {
                let offerWidth = isFullWidth ? containerWidth : resolvedInnerWidth
                let childSize = subview.sizeThatFits(ProposedViewSize(width: offerWidth, height: nil))
                totalHeight += childSize.height + spacing
            }
            totalHeight = max(0, totalHeight - spacing)

            if isFullHeight, let proposedHeight = proposal.height, !proposedHeight.isInfinite {
                totalHeight = max(totalHeight, proposedHeight)
            }

            return CGSize(width: layoutWidth, height: totalHeight)
        } else {
            // Unconstrained measurement (proposal.width is nil or infinite)
            var maxChildIdealWidth: CGFloat = 0
            for subview in subviews {
                if subview[MarkdownIgnoreInContainerSizingKey.self] || subview[MarkdownBleedLayoutKey.self] {
                    continue
                }
                let unconstrained = subview.sizeThatFits(ProposedViewSize(width: nil, height: nil))
                maxChildIdealWidth = max(maxChildIdealWidth, unconstrained.width)
            }

            var targetWidth: CGFloat = maxChildIdealWidth > 0 ? maxChildIdealWidth : 540
            if let maxCap = maxContainerWidth, maxCap > 0 {
                targetWidth = min(targetWidth, maxCap)
            }
            if let minCap = minContainerWidth, minCap > 0 {
                targetWidth = max(targetWidth, minCap)
            }

            var totalHeight: CGFloat = 0
            for subview in subviews {
                let childSize = subview.sizeThatFits(ProposedViewSize(width: targetWidth, height: nil))
                totalHeight += childSize.height + spacing
            }
            totalHeight = max(0, totalHeight - spacing)

            return CGSize(width: targetWidth, height: totalHeight)
        }
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        guard !subviews.isEmpty else { return }

        // Same logic as sizeThatFits: isFullWidth containers never consult resolvedInnerWidth
        // below (every non-bleed child still gets bounds.width), and the cache lets a width
        // match against the sizeThatFits call SwiftUI just made for this same pass skip
        // recomputation entirely instead of re-running it from scratch.
        let resolvedInnerWidth = isFullWidth
            ? bounds.width
            : cachedResolvedInnerWidth(in: bounds.width, subviews: subviews, cache: &cache)

        let widths: [CGFloat] = subviews.map { subview in
            let isBleed = subview[MarkdownBleedLayoutKey.self]
            return (isFullWidth || isBleed) ? bounds.width : resolvedInnerWidth
        }
        let heights: [CGFloat] = zip(subviews, widths).map { subview, width in
            subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }

        func xPos(for width: CGFloat) -> CGFloat {
            switch alignment {
            case .center:   return bounds.minX + (bounds.width - width) / 2
            case .trailing: return bounds.maxX - width
            default:        return bounds.minX
            }
        }

        // A trailing action block (see `MarkdownBottomAlignedInContainerKey`) is pinned to the
        // container's bottom edge instead of stacking immediately after its predecessor, but
        // only when this layout was actually given more height than its content needs (e.g. a
        // carousel card matched to a taller sibling) — otherwise every other child already
        // fills the available height and there is no "bottom" to pin to that differs from
        // where normal top-down stacking would already place it.
        let isLastBottomAligned = subviews.last?[MarkdownBottomAlignedInContainerKey.self] ?? false
        let totalNeeded = heights.reduce(0, +) + spacing * CGFloat(max(0, subviews.count - 1))
        let hasSlack = bounds.height > totalNeeded + 0.5

        var curY = bounds.minY
        for (index, subview) in subviews.enumerated() {
            let childWidth = widths[index]
            let childHeight = heights[index]
            let isPinnedToBottom = isLastBottomAligned && hasSlack && index == subviews.count - 1
            let y = isPinnedToBottom ? bounds.maxY - childHeight : curY

            subview.place(
                at: CGPoint(x: xPos(for: childWidth), y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: childWidth, height: childHeight)
            )
            curY += childHeight + spacing
        }
    }

    /// Resolves the optimal content width based on child elements in this container.
    public func computeResolvedInnerWidth(in availableWidth: CGFloat, subviews: Subviews) -> CGFloat {
        var maxContentWidth: CGFloat = 0

        for subview in subviews {
            // Container-following elements (Dividers, Tables, Code blocks, Carousels, Auto-Flex) are explicitly ignored when computing container width
            if subview[MarkdownIgnoreInContainerSizingKey.self] {
                continue
            }

            // Full-bleed elements (hero sections, full bleed dividers) span full width and shouldn't clamp inner content
            if subview[MarkdownBleedLayoutKey.self] {
                continue
            }

            let unconstrained = subview.sizeThatFits(ProposedViewSize(width: nil, height: nil))
            let constrained = subview.sizeThatFits(ProposedViewSize(width: availableWidth, height: nil))

            // If an element stretches to fill the offered container width (e.g. flexible layouts, accordions,
            // or full-width buttons), its minimum required content width is its unconstrained intrinsic width.
            // If an element does not stretch to availableWidth, its constrained width is its content width.
            let effectiveWidth: CGFloat
            if constrained.width >= availableWidth - 1.0 {
                effectiveWidth = unconstrained.width
            } else {
                effectiveWidth = constrained.width
            }

            if effectiveWidth > 0 {
                maxContentWidth = max(maxContentWidth, effectiveWidth)
            }
        }

        var targetWidth: CGFloat
        if maxContentWidth > 0 {
            targetWidth = min(availableWidth, maxContentWidth)
        } else {
            // Default standard form measure
            targetWidth = min(availableWidth, 540)
        }

        if let maxCap = maxContainerWidth, maxCap > 0 {
            targetWidth = min(targetWidth, maxCap)
        }
        if let minCap = minContainerWidth, minCap > 0 {
            targetWidth = max(targetWidth, min(minCap, availableWidth))
        }

        return targetWidth
    }
}

/// Backward compatibility alias for AdaptiveVerticalLayout.
public typealias AdaptiveContainerLayout = AdaptiveVerticalLayout

/// A custom vertical stack view that applies `AdaptiveVerticalLayout`.
///
/// It dynamically inspects child elements:
/// - Container-following elements (standard dividers and tables marked with `markdownIgnoreInContainerSizing`)
///   are excluded from container width calculations and forced to fit the resolved content width.
/// - Full-bleed elements (hero sections, full-bleed dividers marked with `markdownBleed`)
///   expand to fill the container's available width.
/// - Content-driven elements (paragraphs, headings, form inputs) determine the adaptive content column width.
public struct AdaptiveVStack<Content: View>: View {
    @Environment(\.markdownContentSpacing) private var envSpacing
    @Environment(\.markdownMaxParagraphWidth) private var maxParagraphWidth
    @Environment(\.markdownMaxCardWidth) private var maxCardWidth
    @Environment(\.markdownMinContentWidth) private var envMinContentWidth
    @Environment(\.markdownLayoutContext) private var layoutContext

    public var alignment: HorizontalAlignment
    public var spacing: CGFloat?
    public var maxContainerWidth: CGFloat?
    public var minContainerWidth: CGFloat?
    public var isFullWidth: Bool
    public var isFullHeight: Bool
    public let content: Content

    public init(
        alignment: HorizontalAlignment = .leading,
        spacing: CGFloat? = nil,
        maxContainerWidth: CGFloat? = nil,
        minContainerWidth: CGFloat? = nil,
        isFullWidth: Bool = false,
        isFullHeight: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.maxContainerWidth = maxContainerWidth
        self.minContainerWidth = minContainerWidth
        self.isFullWidth = isFullWidth
        self.isFullHeight = isFullHeight
        self.content = content()
    }

    public var body: some View {
        let resolvedSpacing = spacing ?? envSpacing
        let fill = isFullWidth || layoutContext.fillsContainerWidth
        let resolvedMaxCap = maxContainerWidth ?? maxCardWidth ?? (fill ? nil : maxParagraphWidth)
        let resolvedMinCap = minContainerWidth ?? envMinContentWidth
        AdaptiveVerticalLayout(
            spacing: resolvedSpacing,
            alignment: alignment,
            maxContainerWidth: resolvedMaxCap,
            minContainerWidth: resolvedMinCap,
            isFullWidth: fill,
            isFullHeight: isFullHeight
        ) {
            content
        }
    }
}

public typealias AdaptiveVerticalStack = AdaptiveVStack
public typealias MarkdownVerticalStack = AdaptiveVStack
