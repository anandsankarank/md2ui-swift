//
//  MarkdownGridLayout.swift
//  MarkdownUI
//
import SwiftUI

struct MarkdownGridLayout: Layout {
    var columns: Int?
    var spacing: CGFloat
    var minCellWidth: CGFloat
    /// Resolved Dynamic Type size to adapt column count to. Callers pass `.large` (the
    /// standard size every other constant here was tuned for) to reproduce the original,
    /// non-adaptive geometry — this is how the `markdownAdaptiveDynamicTypeLayout` opt-out
    /// collapses back to legacy behavior without a second code path.
    var dynamicTypeSize: DynamicTypeSize

    init(
        columns: Int? = nil,
        spacing: CGFloat = 16,
        minCellWidth: CGFloat = 140,
        dynamicTypeSize: DynamicTypeSize = .large
    ) {
        self.columns = columns
        self.spacing = spacing
        self.minCellWidth = minCellWidth
        self.dynamicTypeSize = dynamicTypeSize
    }

    // MARK: - Layout Protocol

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }

        // 1. Handle Unspecified (nil) vs Specific Widths
        let containerWidth: CGFloat
        if let proposedWidth = proposal.width {
            containerWidth = proposedWidth
        } else {
            // Unspecified: calculate the ideal width based on the widest child
            let fallbackCols = columns ?? 2
            let maxChildWidth = subviews
                .map { $0.sizeThatFits(.unspecified).width }
                .max() ?? minCellWidth
            let maxIdealChildWidth = max(maxChildWidth, minCellWidth)
            containerWidth = (maxIdealChildWidth * CGFloat(fallbackCols)) + (CGFloat(fallbackCols - 1) * spacing)
        }

        if containerWidth <= 0 { return .zero }

        // 2. Calculate Layout
        let maxCols = effectiveColumns(in: containerWidth)
        let initialCellW = cellWidth(in: containerWidth, columns: maxCols)
        let activeIdxs = activeIndices(subviews, cellWidth: initialCellW)
        guard !activeIdxs.isEmpty else {
            return CGSize(width: containerWidth, height: 0)
        }

        // If fewer active items than computed columns (e.g. mutually exclusive conditionals),
        // adapt column count to active count so a single active item takes full width.
        let cols = max(1, min(maxCols, activeIdxs.count))
        let cellW = cellWidth(in: containerWidth, columns: cols)
        let numRows = rowCount(for: activeIdxs.count, columns: cols)
        var totalHeight: CGFloat = 0

        for row in 0..<numRows {
            let rHeight = calculateHeight(for: row, cellWidth: cellW, subviews: subviews, activeIndices: activeIdxs, columns: cols)
            totalHeight += rHeight
        }

        // Add vertical spacing between rows
        if numRows > 1 {
            totalHeight += CGFloat(numRows - 1) * spacing
        }

        return CGSize(width: containerWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }

        let maxCols = effectiveColumns(in: bounds.width)
        let initialCellW = cellWidth(in: bounds.width, columns: maxCols)
        let activeIdxs = activeIndices(subviews, cellWidth: initialCellW)
        guard !activeIdxs.isEmpty else { return }

        let cols = max(1, min(maxCols, activeIdxs.count))
        let cellW = cellWidth(in: bounds.width, columns: cols)
        let numRows = rowCount(for: activeIdxs.count, columns: cols)
        var rowY = bounds.minY

        var activePos = 0
        for row in 0..<numRows {
            let rHeight = calculateHeight(for: row, cellWidth: cellW, subviews: subviews, activeIndices: activeIdxs, columns: cols)

            for col in 0..<cols {
                guard activePos < activeIdxs.count else { break }
                let subviewIdx = activeIdxs[activePos]
                activePos += 1

                let x = bounds.minX + CGFloat(col) * (cellW + spacing)

                subviews[subviewIdx].place(
                    at: CGPoint(x: x, y: rowY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: cellW, height: rHeight)
                )
            }
            rowY += rHeight + spacing
        }

        // Place inactive / empty views outside the visible area with zero proposal
        let activeSet = Set(activeIdxs)
        for (i, subview) in subviews.enumerated() where !activeSet.contains(i) {
            subview.place(at: bounds.origin, proposal: .zero)
        }
    }

    // MARK: - Helpers

    func effectiveColumns(in containerWidth: CGFloat) -> Int {
        // At large accessibility sizes, collapse to a single column (list-like) regardless
        // of an explicit override — a fixed column count becomes unusable once text wraps
        // to several lines per cell, so accessibility takes priority over a style preference.
        if dynamicTypeSize.isAccessibilitySize && dynamicTypeSize >= .accessibility3 {
            return 1
        }
        if let explicit = columns, explicit > 0 {
            return explicit
        }
        // Solution 2: On compact mobile widths (container <= 500pt), collapse to 1 column
        // at any accessibility Dynamic Type size so enlarged text has room to reflow
        if containerWidth <= 500 && dynamicTypeSize.isAccessibilitySize {
            return 1
        }
        if containerWidth > 0 {
            let available = containerWidth + spacing
            let itemFootprint = (minCellWidth * dynamicTypeSize.markdownLayoutScaleFactor) + spacing
            return max(1, Int(available / itemFootprint))
        }
        return 2
    }

    private func activeIndices(_ subviews: Subviews, cellWidth: CGFloat) -> [Int] {
        var indices: [Int] = []
        for (i, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(ProposedViewSize(width: cellWidth, height: nil))
            if size.width > 0 || size.height > 0 {
                indices.append(i)
            }
        }
        return indices
    }

    private func cellWidth(in containerWidth: CGFloat, columns: Int) -> CGFloat {
        max(0, (containerWidth - CGFloat(columns - 1) * spacing) / CGFloat(columns))
    }

    private func rowCount(for itemCount: Int, columns: Int) -> Int {
        (itemCount + columns - 1) / columns
    }

    private func calculateHeight(for row: Int, cellWidth: CGFloat, subviews: Subviews, activeIndices: [Int], columns: Int) -> CGFloat {
        var maxH: CGFloat = 0
        for col in 0..<columns {
            let activePos = row * columns + col
            guard activePos < activeIndices.count else { break }
            let subviewIdx = activeIndices[activePos]

            // Ask the child how tall it wants to be given the fixed cell width
            let h = subviews[subviewIdx].sizeThatFits(ProposedViewSize(width: cellWidth, height: nil)).height
            maxH = max(maxH, h)
        }
        return maxH
    }
}
