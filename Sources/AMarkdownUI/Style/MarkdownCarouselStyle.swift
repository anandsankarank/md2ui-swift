//
//  MarkdownCarouselStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/7/26.
//

import SwiftUI

public struct MarkdownCarouselConfiguration: Sendable, Equatable {
    /// Ratio of container width occupied by each card when multiple items exist on compact widths (default: 0.84 for peeking).
    public var itemWidthRatio: CGFloat
    /// Fixed card width in points for regular size classes (iPad / desktop). Default: 320.
    public var regularWidth: CGFloat?
    /// Whether to display interactive page indicators (dots/pills) below the carousel. Default: true.
    public var showsIndicators: Bool
    /// Whether to show navigation chevron buttons (< and >). Default: false.
    public var showsControls: Bool
    /// Auto-scroll advance interval in seconds. nil disables auto-scroll. Default: nil.
    public var autoScrollInterval: Double?
    /// Whether navigating past the last item loops back to the start. Default: false.
    public var loop: Bool

    public init(
        itemWidthRatio: CGFloat = 0.84,
        regularWidth: CGFloat? = 320,
        showsIndicators: Bool = true,
        showsControls: Bool = false,
        autoScrollInterval: Double? = nil,
        loop: Bool = false
    ) {
        self.itemWidthRatio = itemWidthRatio
        self.regularWidth = regularWidth
        self.showsIndicators = showsIndicators
        self.showsControls = showsControls
        self.autoScrollInterval = autoScrollInterval
        self.loop = loop
    }
}

// MARK: - Environment Key

private struct MarkdownCarouselConfigurationKey: EnvironmentKey {
    static let defaultValue = MarkdownCarouselConfiguration()
}

extension EnvironmentValues {
    public var markdownCarouselConfiguration: MarkdownCarouselConfiguration {
        get { self[MarkdownCarouselConfigurationKey.self] }
        set { self[MarkdownCarouselConfigurationKey.self] = newValue }
    }
}

// MARK: - View Extension

extension View {
    /// Configures the carousel behavior and visual indicators for any carousel layout groups within this view hierarchy.
    public func markdownCarouselStyle(
        itemWidthRatio: CGFloat = 0.84,
        regularWidth: CGFloat? = 320,
        showsIndicators: Bool = true,
        showsControls: Bool = false,
        autoScrollInterval: Double? = nil,
        loop: Bool = false
    ) -> some View {
        self.environment(
            \.markdownCarouselConfiguration,
            MarkdownCarouselConfiguration(
                itemWidthRatio: itemWidthRatio,
                regularWidth: regularWidth,
                showsIndicators: showsIndicators,
                showsControls: showsControls,
                autoScrollInterval: autoScrollInterval,
                loop: loop
            )
        )
    }

    /// Configures the carousel behavior using a predefined configuration struct.
    public func markdownCarouselStyle(_ configuration: MarkdownCarouselConfiguration) -> some View {
        self.environment(\.markdownCarouselConfiguration, configuration)
    }
}
