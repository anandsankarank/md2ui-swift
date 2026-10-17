//
//  MarkdownCarouselLayout.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/7/26.
//

import SwiftUI

struct MarkdownCarouselLayout: Layout {
    var spacing: CGFloat
    var itemWidthRatio: CGFloat = 0.84
    var regularWidth: CGFloat? = 320
    var isRegularSizeClass: Bool = false
    var containerWidth: CGFloat? = nil

    struct CacheData {
        var calculatedItemWidth: CGFloat = 0
        var maxHeight: CGFloat = 0
    }

    func makeCache(subviews: Subviews) -> CacheData {
        CacheData()
    }

    func updateCache(_ cache: inout CacheData, subviews: Subviews) {
        cache = CacheData()
    }

    func resolveItemWidth(availableWidth: CGFloat, count: Int) -> CGFloat {
        guard count > 1 else {
            // If only one child is present, it occupies the full container width
            return availableWidth
        }
        if isRegularSizeClass, let rw = regularWidth, rw > 0, rw < availableWidth {
            return rw
        }
        // Wide screen / landscape phone (> 500pt)
        if availableWidth > 500 {
            if count == 2 {
                // Exactly 2 cards: split available width evenly across both cards (no dead space)
                return max(1, (availableWidth - spacing) / 2)
            } else {
                // 3 or more cards: 2 full cards visible + 3rd card peeking (~44% width)
                let landscapeRatio: CGFloat = 0.44
                return max(1, availableWidth * landscapeRatio)
            }
        }
        // Portrait / compact width (<= 500pt): single card visible + next card peeking (~84% width)
        let ratio = min(max(itemWidthRatio, 0.3), 1.0)
        return max(1, availableWidth * ratio)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout CacheData) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let effectiveWidth = containerWidth ?? proposal.width ?? 320
        let itemW = resolveItemWidth(availableWidth: effectiveWidth, count: subviews.count)
        cache.calculatedItemWidth = itemW

        // Measure natural height of every subview at itemW
        var maxH: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: itemW, height: nil))
            if size.height > maxH {
                maxH = size.height
            }
        }
        cache.maxHeight = maxH

        let totalWidth = (itemW * CGFloat(subviews.count)) + (spacing * CGFloat(max(0, subviews.count - 1)))
        return CGSize(width: totalWidth, height: maxH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout CacheData) {
        guard !subviews.isEmpty else { return }
        if cache.calculatedItemWidth == 0 || cache.maxHeight == 0 {
            _ = sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
        }
        let effectiveWidth = containerWidth ?? (bounds.width > 0 ? bounds.width : (proposal.width ?? 320))
        let itemW = cache.calculatedItemWidth > 0 ? cache.calculatedItemWidth : resolveItemWidth(availableWidth: effectiveWidth, count: subviews.count)
        let heightToUse = cache.maxHeight > 0 ? cache.maxHeight : bounds.height

        var curX = bounds.minX
        for subview in subviews {
            subview.place(
                at: CGPoint(x: curX, y: bounds.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: itemW, height: heightToUse)
            )
            curX += itemW + spacing
        }
    }
}
