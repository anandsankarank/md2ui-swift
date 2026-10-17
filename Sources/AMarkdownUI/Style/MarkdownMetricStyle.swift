//
//  MarkdownMetricStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import SwiftUI

// MARK: - Metric Badge Modifier
public struct MarkdownMetricBadgeModifier: ViewModifier {
    public let delta: MarkdownMetricDelta

    public init(delta: MarkdownMetricDelta) {
        self.delta = delta
    }

    public func body(content: Content) -> some View {
        content
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .font(.system(.footnote, design: .rounded).weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(backgroundColor)
            .foregroundColor(foregroundColor)
            .clipShape(Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(delta.accessibilityDescription)
    }

    private var backgroundColor: Color {
        switch delta.sentiment {
        case .positive: return Color.green.opacity(0.15)
        case .negative: return Color.red.opacity(0.15)
        case .neutral:  return Color.secondary.opacity(0.15)
        case .warning:  return Color.orange.opacity(0.15)
        case .info:     return Color.blue.opacity(0.15)
        }
    }

    private var foregroundColor: Color {
        switch delta.sentiment {
        case .positive: return Color.green
        case .negative: return Color.red
        case .neutral:  return Color.secondary
        case .warning:  return Color.orange
        case .info:     return Color.blue
        }
    }
}

// MARK: - Metric Period Caption Modifier
public struct MarkdownMetricPeriodModifier: ViewModifier {
    public init() {}

    public func body(content: Content) -> some View {
        content
            .font(.caption)
            .foregroundColor(.secondary)
    }
}

// MARK: - Metric Style (Container ViewModifier)
public struct MarkdownMetricStyle<Badge: View>: ViewModifier {
    public let level: Int
    public let delta: MarkdownMetricDelta
    public let badge: Badge

    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownSizePalette) private var sizePalette

    public init(level: Int, delta: MarkdownMetricDelta, badge: Badge) {
        self.level = level
        self.delta = delta
        self.badge = badge
    }

    public func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    content
                        .font(numeralFont)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    badge
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .layoutPriority(1)
                }

                VStack(alignment: .leading, spacing: 6) {
                    content
                        .font(numeralFont)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    badge
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }

            if let period = delta.period, !period.isEmpty {
                Text(period)
                    .modifier(MarkdownMetricPeriodModifier())
            }
        }
    }

    private var numeralFont: Font {
        if let size = delta.size?.lowercased() {
            switch size {
            case "large", "lg": return .largeTitle.bold()
            case "medium", "md": return .title2.bold()
            case "small", "sm": return .headline.bold()
            default: break
            }
        }
        switch level {
        case 1: return .largeTitle.bold()
        case 2: return .title.bold()
        case 3: return .title2.bold()
        case 4: return .title3.bold()
        case 5: return .headline.bold()
        default: return .subheadline.bold()
        }
    }
}

extension View {
    /// Decorates a primary metric numeral with its child delta badge and period caption layout.
    public func markdownMetric<Badge: View>(
        level: Int,
        delta: MarkdownMetricDelta,
        badge: Badge
    ) -> some View {
        self.modifier(MarkdownMetricStyle(level: level, delta: delta, badge: badge))
    }

    /// Decorates text as a rounded metric delta trend badge.
    public func markdownMetricBadge(delta: MarkdownMetricDelta) -> some View {
        self.modifier(MarkdownMetricBadgeModifier(delta: delta))
    }

    /// Decorates comparison period text.
    public func markdownMetricPeriod() -> some View {
        self.modifier(MarkdownMetricPeriodModifier())
    }
}
