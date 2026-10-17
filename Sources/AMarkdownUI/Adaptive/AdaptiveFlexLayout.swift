//
//  AdaptiveFlexLayout.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/10/26.
//

import SwiftUI

/// A container-aware adaptive flex layout that dynamically partitions subviews into rows:
/// - Items with intrinsic width `> thresholdRatio * containerWidth` (default 70%) occupy a full row (`100%`).
/// - Items with intrinsic width `≤ thresholdRatio` fit side-by-side with adjacent items if space permits.
/// - When multiple items share a row, they proportionally flex-grow (Option B) to fill the full width of the row evenly.
/// - Solitary items below the threshold hug their content without awkwardly stretching across large screens.
public struct AdaptiveFlexLayout: Layout {
    public var spacing: CGFloat
    public var thresholdRatio: CGFloat
    public var alignment: HorizontalAlignment
    /// Resolved Dynamic Type size. Callers pass `.large` (the standard size the 70%
    /// threshold was tuned for) to reproduce the original geometry exactly — at `.large`
    /// the per-item minimum-width floor below is inert, so this is a pure additive
    /// behavior at larger sizes, not a second maintained code path.
    public var dynamicTypeSize: DynamicTypeSize

    public init(
        spacing: CGFloat = 16,
        thresholdRatio: CGFloat = 0.70,
        alignment: HorizontalAlignment = .leading,
        dynamicTypeSize: DynamicTypeSize = .large
    ) {
        self.spacing = spacing
        self.thresholdRatio = thresholdRatio
        self.alignment = alignment
        self.dynamicTypeSize = dynamicTypeSize
    }

    public struct PartitionedRow: Equatable, Sendable {
        public let itemIndices: [Int]
        public let isFullWidth: Bool
        public let allocatedWidths: [CGFloat]

        public init(itemIndices: [Int], isFullWidth: Bool, allocatedWidths: [CGFloat]) {
            self.itemIndices = itemIndices
            self.isFullWidth = isFullWidth
            self.allocatedWidths = allocatedWidths
        }
    }

    public struct ComputedItemPlacement {
        public let subviewIndex: Int
        public let frame: CGRect
        public let proposal: ProposedViewSize
    }

    public struct LayoutResult {
        public let placements: [ComputedItemPlacement]
        public let containerSize: CGSize
    }

    /// Pure mathematical partition function used by the layout and testable in isolation.
    ///
    /// `dynamicTypeSize` is inert at `.large` and below (the floor evaluates to 0, so no row
    /// is ever demoted) — it only takes effect above `.large`, where sharing a row would
    /// otherwise squeeze each item below a readable width for the current text size.
    public static func partition(
        naturalWidths: [CGFloat],
        containerWidth: CGFloat,
        spacing: CGFloat = 16,
        thresholdRatio: CGFloat = 0.70,
        dynamicTypeSize: DynamicTypeSize = .large
    ) -> [PartitionedRow] {
        guard !naturalWidths.isEmpty else { return [] }

        let isInfiniteWidth = containerWidth.isInfinite || containerWidth <= 0
        let effectiveWidth = isInfiniteWidth ? 1000 : containerWidth
        let threshold = effectiveWidth * thresholdRatio

        struct RawRow {
            var indices: [Int]
            var widths: [CGFloat]
            var isFullWidth: Bool
        }

        var rawRows: [RawRow] = []
        var currentIndices: [Int] = []
        var currentWidths: [CGFloat] = []
        var currentNaturalTotal: CGFloat = 0

        for (idx, width) in naturalWidths.enumerated() {
            let isFull = !isInfiniteWidth && (width > threshold || width.isInfinite)
            if isFull {
                if !currentIndices.isEmpty {
                    rawRows.append(RawRow(indices: currentIndices, widths: currentWidths, isFullWidth: false))
                    currentIndices = []
                    currentWidths = []
                    currentNaturalTotal = 0
                }
                rawRows.append(RawRow(indices: [idx], widths: [width], isFullWidth: true))
            } else {
                let requiredSpacing = currentIndices.isEmpty ? 0 : spacing
                if !currentIndices.isEmpty && (currentNaturalTotal + requiredSpacing + width > effectiveWidth) {
                    rawRows.append(RawRow(indices: currentIndices, widths: currentWidths, isFullWidth: false))
                    currentIndices = [idx]
                    currentWidths = [width]
                    currentNaturalTotal = width
                } else {
                    currentIndices.append(idx)
                    currentWidths.append(width)
                    currentNaturalTotal += requiredSpacing + width
                }
            }
        }

        if !currentIndices.isEmpty {
            rawRows.append(RawRow(indices: currentIndices, widths: currentWidths, isFullWidth: false))
        }

        // Below .large this is always 0 (never demotes); above .large it grows with the
        // type-size scale factor, matching the floor a shared cell needs to stay readable.
        let minItemWidth: CGFloat = dynamicTypeSize > .large ? 120 * dynamicTypeSize.markdownLayoutScaleFactor : 0

        // Allocate widths according to Option B (Flex-Grow)
        return rawRows.flatMap { raw -> [PartitionedRow] in
            if raw.isFullWidth {
                return [PartitionedRow(itemIndices: raw.indices, isFullWidth: true, allocatedWidths: [effectiveWidth])]
            } else if raw.indices.count > 1 {
                let count = CGFloat(raw.indices.count)
                let totalSpacing = spacing * (count - 1)
                let availableWidth = max(0, effectiveWidth - totalSpacing)
                let baseItemWidth = (availableWidth / count).rounded(.down)

                // Sharing this row would squeeze each item below the readable floor for the
                // current type size — demote every item to its own full-width row instead of
                // forcing the cramped equal split.
                if baseItemWidth < minItemWidth {
                    return raw.indices.map { idx in
                        PartitionedRow(itemIndices: [idx], isFullWidth: true, allocatedWidths: [effectiveWidth])
                    }
                }

                var allocated: [CGFloat] = []
                var accumulated: CGFloat = 0
                for i in 0..<raw.indices.count {
                    let w = (i == raw.indices.count - 1) ? (effectiveWidth - accumulated) : baseItemWidth
                    allocated.append(w)
                    accumulated += w + spacing
                }
                return [PartitionedRow(itemIndices: raw.indices, isFullWidth: false, allocatedWidths: allocated)]
            } else {
                // Solo item <= 70%: Hugs intrinsic content size!
                let soloWidth = min(raw.widths[0], effectiveWidth)
                return [PartitionedRow(itemIndices: raw.indices, isFullWidth: false, allocatedWidths: [soloWidth])]
            }
        }
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let containerWidth = proposal.width ?? .infinity
        let result = computeLayout(in: containerWidth, subviews: subviews)
        return result.containerSize
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = computeLayout(in: bounds.width, subviews: subviews)

        for placement in result.placements {
            guard placement.subviewIndex < subviews.count else { continue }
            let subview = subviews[placement.subviewIndex]
            subview.place(
                at: CGPoint(x: bounds.minX + placement.frame.minX, y: bounds.minY + placement.frame.minY),
                anchor: .topLeading,
                proposal: placement.proposal
            )
        }
    }

    public func computeLayout(in containerWidth: CGFloat, subviews: Subviews) -> LayoutResult {
        guard !subviews.isEmpty else {
            return LayoutResult(placements: [], containerSize: .zero)
        }

        let isInfiniteWidth = containerWidth.isInfinite || containerWidth <= 0
        let effectiveWidth = isInfiniteWidth ? 1000 : containerWidth

        // Step 1: Measure natural sizes
        var naturalWidths: [CGFloat] = []
        for subview in subviews {
            let natural = subview.sizeThatFits(ProposedViewSize(width: nil, height: nil))
            let w = (natural.width <= 0 || natural.width.isInfinite)
                ? subview.sizeThatFits(ProposedViewSize(width: effectiveWidth, height: nil)).width
                : natural.width
            naturalWidths.append(w)
        }

        // Step 2: Partition into rows using 70% threshold and Option B flex-grow
        let partitionedRows = Self.partition(
            naturalWidths: naturalWidths,
            containerWidth: effectiveWidth,
            spacing: spacing,
            thresholdRatio: thresholdRatio,
            dynamicTypeSize: dynamicTypeSize
        )

        // Step 3: Compute frames and placements
        var placements: [ComputedItemPlacement] = []
        var curY: CGFloat = 0
        var maxObservedWidth: CGFloat = 0

        for row in partitionedRows {
            if row.isFullWidth {
                let idx = row.itemIndices[0]
                let width = row.allocatedWidths[0]
                let subview = subviews[idx]
                let proposal = ProposedViewSize(width: width, height: nil)
                let fitted = subview.sizeThatFits(proposal)

                let frame = CGRect(x: 0, y: curY, width: width, height: fitted.height)
                placements.append(ComputedItemPlacement(subviewIndex: idx, frame: frame, proposal: proposal))

                maxObservedWidth = max(maxObservedWidth, width)
                curY += fitted.height + spacing
            } else if row.itemIndices.count > 1 {
                // Option B: Multiple items share the row and fill it evenly
                var rowHeight: CGFloat = 0
                var curX: CGFloat = 0
                var rowItemFrames: [(idx: Int, proposal: ProposedViewSize, width: CGFloat, height: CGFloat)] = []

                for (i, idx) in row.itemIndices.enumerated() {
                    let allocatedWidth = row.allocatedWidths[i]
                    let subview = subviews[idx]
                    let proposal = ProposedViewSize(width: allocatedWidth, height: nil)
                    let fitted = subview.sizeThatFits(proposal)
                    rowHeight = max(rowHeight, fitted.height)

                    rowItemFrames.append((idx: idx, proposal: proposal, width: allocatedWidth, height: fitted.height))
                }

                for item in rowItemFrames {
                    let frame = CGRect(x: curX, y: curY, width: item.width, height: rowHeight)
                    placements.append(ComputedItemPlacement(subviewIndex: item.idx, frame: frame, proposal: item.proposal))
                    curX += item.width + spacing
                }

                maxObservedWidth = max(maxObservedWidth, effectiveWidth)
                curY += rowHeight + spacing
            } else {
                // Solo item <= 70% threshold: Hugs intrinsic content size!
                let idx = row.itemIndices[0]
                let width = row.allocatedWidths[0]
                let subview = subviews[idx]
                let proposal = ProposedViewSize(width: width, height: nil)
                let fitted = subview.sizeThatFits(proposal)

                let startX: CGFloat
                switch alignment {
                case .center:
                    startX = max(0, (effectiveWidth - width) / 2)
                case .trailing:
                    startX = max(0, effectiveWidth - width)
                default:
                    startX = 0
                }

                let frame = CGRect(x: startX, y: curY, width: width, height: fitted.height)
                placements.append(ComputedItemPlacement(subviewIndex: idx, frame: frame, proposal: proposal))

                maxObservedWidth = max(maxObservedWidth, startX + width)
                curY += fitted.height + spacing
            }
        }

        let totalHeight = max(0, curY - (partitionedRows.isEmpty ? 0 : spacing))
        let finalContainerWidth = isInfiniteWidth ? maxObservedWidth : effectiveWidth

        return LayoutResult(placements: placements, containerSize: CGSize(width: finalContainerWidth, height: totalHeight))
    }
}
