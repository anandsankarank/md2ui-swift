//
//  MarkdownRootBorderStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/12/26.
//

import SwiftUI

// MARK: - Root Border Configuration

/// Configuration for the border and container framing applied to the document root (`.content`)
/// when the document does not occupy the entire available screen width (e.g. on iPad or macOS).
public struct MarkdownRootBorderConfiguration: Equatable, Sendable {
    /// Whether root container bordering is active. Defaults to `true` (borders when contained).
    public var isEnabled: Bool
    /// Custom border stroke color. If `nil`, resolves to `colorPalette.color(for: .border)`.
    public var borderColor: Color?
    /// Width of the border stroke. Defaults to `1.0`.
    public var borderWidth: CGFloat
    /// Corner radius of the bordered container. Defaults to `16.0`.
    public var cornerRadius: CGFloat
    /// Internal padding between the border and the content when contained. Defaults to 24pt horizontal, 24pt vertical.
    public var padding: EdgeInsets
    /// Optional background color filled inside the bordered container. Defaults to `nil` (clear).
    public var backgroundColor: Color?
    /// Optional shadow radius for the bordered container. Defaults to `0`.
    public var shadowRadius: CGFloat
    /// Minimum width of the root container content when contained. Defaults to `720.0`.
    public var minWidth: CGFloat

    public init(
        isEnabled: Bool = true,
        borderColor: Color? = nil,
        borderWidth: CGFloat = 1.0,
        cornerRadius: CGFloat = 16.0,
        padding: EdgeInsets = EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24),
        backgroundColor: Color? = nil,
        shadowRadius: CGFloat = 0,
        minWidth: CGFloat = 720.0
    ) {
        self.isEnabled = isEnabled
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.backgroundColor = backgroundColor
        self.shadowRadius = shadowRadius
        self.minWidth = minWidth
    }

    public static let `default` = MarkdownRootBorderConfiguration()
    public static let disabled = MarkdownRootBorderConfiguration(isEnabled: false)
}

// MARK: - Environment

private struct MarkdownRootBorderKey: EnvironmentKey {
    static let defaultValue: MarkdownRootBorderConfiguration = .default
}

extension EnvironmentValues {
    /// Configuration for the border applied to the root document container when it is contained.
    public var markdownRootBorderConfiguration: MarkdownRootBorderConfiguration {
        get { self[MarkdownRootBorderKey.self] }
        set { self[MarkdownRootBorderKey.self] = newValue }
    }
}

// MARK: - View Modifiers

extension View {
    /// Configures the border displayed around the root document container when it does not occupy the full screen width.
    public func markdownRootBorder(
        enabled: Bool = true,
        borderColor: Color? = nil,
        borderWidth: CGFloat = 1.0,
        cornerRadius: CGFloat = 16.0,
        padding: EdgeInsets = EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24),
        backgroundColor: Color? = nil,
        shadowRadius: CGFloat = 0,
        minWidth: CGFloat = 720.0
    ) -> some View {
        self.environment(
            \.markdownRootBorderConfiguration,
            MarkdownRootBorderConfiguration(
                isEnabled: enabled,
                borderColor: borderColor,
                borderWidth: borderWidth,
                cornerRadius: cornerRadius,
                padding: padding,
                backgroundColor: backgroundColor,
                shadowRadius: shadowRadius,
                minWidth: minWidth
            )
        )
    }

    /// Configures the border displayed around the root document container with a full configuration object.
    public func markdownRootBorder(_ config: MarkdownRootBorderConfiguration) -> some View {
        self.environment(\.markdownRootBorderConfiguration, config)
    }
}

// MARK: - Layout Traits & Tagging

private struct MarkdownRootContentTagKey: LayoutValueKey {
    static let defaultValue: Int = 0 // 0 = content, 1 = decoration
}

// MARK: - Decoration View

struct MarkdownRootBorderDecorationView: View {
    let config: MarkdownRootBorderConfiguration
    @Environment(\.markdownColorPalette) private var colorPalette

    var body: some View {
        let strokeColor = config.borderColor ?? colorPalette.color(for: .border)
        let cr = config.cornerRadius

        RoundedRectangle(cornerRadius: cr)
            .stroke(strokeColor, lineWidth: config.borderWidth)
            .background(
                Group {
                    if let bg = config.backgroundColor {
                        RoundedRectangle(cornerRadius: cr).fill(bg)
                    } else {
                        Color.clear
                    }
                }
            )
            .shadow(
                color: config.shadowRadius > 0 ? Color.black.opacity(0.06) : .clear,
                radius: config.shadowRadius,
                x: 0,
                y: 2
            )
    }
}

// MARK: - Root Container Layout

/// A SwiftUI `Layout` that measures whether child content is contained within the available container
/// width (i.e. does not occupy the full screen width). When contained, it wraps the content with the
/// configured border decoration and padding. On compact screens (or full-bleed layouts), it passes
/// through without extra borders or padding.
public struct MarkdownRootContainerLayout: Layout {
    public var config: MarkdownRootBorderConfiguration

    public init(config: MarkdownRootBorderConfiguration) {
        self.config = config
    }

    public struct Cache {
        var isContained: Bool = false
        var contentSize: CGSize = .zero
        var layoutSize: CGSize = .zero
    }

    public func makeCache(subviews: Subviews) -> Cache {
        Cache()
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard let contentSubview = subviews.first(where: { $0[MarkdownRootContentTagKey.self] == 0 }) ?? subviews.first else {
            return .zero
        }

        guard let availableWidth = proposal.width, !availableWidth.isInfinite, availableWidth > 0 else {
            let s = contentSubview.sizeThatFits(proposal)
            cache.isContained = false
            cache.contentSize = s
            cache.layoutSize = s
            return s
        }

        // Measure content at full proposed width first to inspect unpadded layout width
        let rawContentSize = contentSubview.sizeThatFits(proposal)

        // Check if content width is strictly less than the available container width
        let isContained = config.isEnabled && (rawContentSize.width < availableWidth - 1.0)

        if isContained {
            let hPad = config.padding.leading + config.padding.trailing
            let vPad = config.padding.top + config.padding.bottom

            let maxInnerW = max(0, availableWidth - hPad)
            let desiredW = max(rawContentSize.width, min(config.minWidth, maxInnerW))
            let innerW = min(desiredW, maxInnerW)
            let innerSize = contentSubview.sizeThatFits(ProposedViewSize(width: innerW, height: nil))

            let finalW = innerSize.width + hPad
            let finalH = innerSize.height + vPad
            let finalSize = CGSize(width: finalW, height: finalH)

            cache.isContained = true
            cache.contentSize = innerSize
            cache.layoutSize = finalSize
            return finalSize
        } else {
            cache.isContained = false
            cache.contentSize = rawContentSize
            cache.layoutSize = rawContentSize
            return rawContentSize
        }
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        guard let contentSubview = subviews.first(where: { $0[MarkdownRootContentTagKey.self] == 0 }) ?? subviews.first else {
            return
        }
        let decorationSubview = subviews.first(where: { $0[MarkdownRootContentTagKey.self] == 1 })

        let availableWidth = bounds.width
        let isContained = cache.isContained || (config.isEnabled && (cache.contentSize.width > 0 && cache.contentSize.width < availableWidth - 1.0))

        if isContained {
            // Place border decoration over the full bounds
            decorationSubview?.place(
                at: bounds.origin,
                anchor: .topLeading,
                proposal: ProposedViewSize(bounds.size)
            )

            // Place content inset by padding
            let contentOrigin = CGPoint(
                x: bounds.minX + config.padding.leading,
                y: bounds.minY + config.padding.top
            )
            contentSubview.place(
                at: contentOrigin,
                anchor: .topLeading,
                proposal: ProposedViewSize(width: cache.contentSize.width, height: cache.contentSize.height)
            )
        } else {
            // Hide decoration
            decorationSubview?.place(
                at: bounds.origin,
                anchor: .topLeading,
                proposal: .zero
            )

            // Place content edge-to-edge
            contentSubview.place(
                at: bounds.origin,
                anchor: .topLeading,
                proposal: ProposedViewSize(bounds.size)
            )
        }
    }
}

// MARK: - Root Container View

/// Wraps the root document content (`.content`) and applies `MarkdownRootContainerLayout`.
public struct MarkdownRootContainer<Content: View>: View {
    @Environment(\.markdownRootBorderConfiguration) private var borderConfig
    @Environment(\.markdownContainerInset) private var outerInset
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.markdownLazyContent) private var isLazyContent
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        let isContained = borderConfig.isEnabled && (horizontalSizeClass != .compact)
        let containerInset = isContained ? borderConfig.padding : outerInset

        // MarkdownRootContainerLayout.sizeThatFits always measures the content subview
        // eagerly to decide whether it's "contained" — which, if content is a LazyVStack
        // (markdownLazyContent), forces every row to be realized up front and defeats
        // scroll-driven lazy loading. The contained/bordered look is skipped in that case.
        if isLazyContent {
            content
                .environment(\.markdownContainerInset, outerInset)
        } else {
            MarkdownRootContainerLayout(config: borderConfig) {
                content
                    .environment(\.markdownContainerInset, containerInset)
                    .layoutValue(key: MarkdownRootContentTagKey.self, value: 0)

                MarkdownRootBorderDecorationView(config: borderConfig)
                    .layoutValue(key: MarkdownRootContentTagKey.self, value: 1)
            }
        }
    }
}
