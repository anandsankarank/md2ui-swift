//
//  MarkdownFlowLayout.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/16/26.
//

import SwiftUI

struct MarkdownFlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let containerWidth = proposal.width ?? .infinity
        let layoutInfo = computeLayout(in: containerWidth, subviews: subviews)
        return layoutInfo.containerSize
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let layoutInfo = computeLayout(in: bounds.width, subviews: subviews)

        for (index, subview) in subviews.enumerated() {
            let pos = layoutInfo.positions[index]
            let size = layoutInfo.itemSizes[index]

            subview.place(
                at: CGPoint(x: bounds.minX + pos.x, y: bounds.minY + pos.y),
                anchor: .topLeading,
                // CRITICAL FIX: Pass the calculated size so the Text view knows it needs to wrap
                proposal: ProposedViewSize(size)
            )
        }
    }

    // Now returns the individual item sizes alongside the positions so we can use them in placeSubviews
    private func computeLayout(in containerWidth: CGFloat, subviews: Subviews) -> (positions: [CGPoint], containerSize: CGSize, itemSizes: [CGSize]) {
        var positions: [CGPoint] = []
        var itemSizes: [CGSize] = []
        var curX: CGFloat = 0
        var rowY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var actualMaxWidth: CGFloat = 0

        for subview in subviews {
            let idealSize = subview.sizeThatFits(.unspecified)
            let size: CGSize
            if containerWidth.isFinite && idealSize.width > containerWidth {
                size = subview.sizeThatFits(ProposedViewSize(width: containerWidth, height: nil))
            } else {
                size = idealSize
            }

            if curX > 0 && curX + size.width > containerWidth {
                rowY += rowHeight + spacing
                curX = 0
                rowHeight = 0
            }

            positions.append(CGPoint(x: curX, y: rowY))
            itemSizes.append(size)

            curX += size.width + spacing
            rowHeight = max(rowHeight, size.height)

            actualMaxWidth = max(actualMaxWidth, curX - spacing)
        }

        let totalHeight = subviews.isEmpty ? 0 : rowY + rowHeight

        return (positions, CGSize(width: actualMaxWidth, height: totalHeight), itemSizes)
    }
}
