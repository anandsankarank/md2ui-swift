//
//  MarkdownMetricView.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import SwiftUI

public struct MarkdownMetricDeltaBadge: View {
    public let delta: MarkdownMetricDelta

    public init(delta: MarkdownMetricDelta) {
        self.delta = delta
    }

    public var body: some View {
        Text(delta.displayText.replacingOccurrences(of: " ", with: "\u{00A0}"))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .markdownMetricBadge(delta: delta)
    }
}

public struct MarkdownMetricView: View {
    public let level: Int
    public let text: AttributedString
    public let delta: MarkdownMetricDelta

    public init(level: Int, text: AttributedString, delta: MarkdownMetricDelta) {
        self.level = level
        self.text = text
        self.delta = delta
    }

    public var body: some View {
        MarkdownTextView(text: text)
            .markdownMetric(
                level: level,
                delta: delta,
                badge: MarkdownMetricDeltaBadge(delta: delta)
            )
    }
}
