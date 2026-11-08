//
//  MarkdownGroupStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/8/26.
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Content Spacing Environment Key

private struct MarkdownContentSpacingKey: EnvironmentKey {
    static let defaultValue: CGFloat = 8
}

// MARK: - Group Alignment Environment Key

private struct MarkdownGroupAlignmentKey: EnvironmentKey {
    static let defaultValue: TextAlignment = .leading
}


// MARK: - Fill Container Height Environment Key
// Injected by MarkdownCarouselContainer and grid so child cards stretch to uniform height.
private struct MarkdownFillContainerHeightKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

// MARK: - Fill Container Width Environment Key
// Injected by MarkdownCarouselContainer and grid so child cards expand to fill allocated width.
private struct MarkdownFillContainerWidthKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

// MARK: - Group Item Count Environment Key
// Injected by MarkdownBlockView for groups so layouts like carousel know the child count.
private struct MarkdownGroupItemCountKey: EnvironmentKey {
    static let defaultValue: Int = 0
}

// MARK: - Group Theme Overrides Environment Key

private struct MarkdownGroupThemeOverridesKey: EnvironmentKey {
    static let defaultValue: [MarkdownGroup.Style: MarkdownGroupThemeConfiguration] = [:]
}


extension EnvironmentValues {
    /// The resolved inter-element spacing of the nearest enclosing group layout.
    public var markdownContentSpacing: CGFloat {
        get { self[MarkdownContentSpacingKey.self] }
        set { self[MarkdownContentSpacingKey.self] = newValue }
    }

    /// The text alignment inherited from the nearest enclosing group theme.
    public var markdownGroupAlignment: TextAlignment {
        get { self[MarkdownGroupAlignmentKey.self] }
        set { self[MarkdownGroupAlignmentKey.self] = newValue }
    }


    var markdownFillContainerHeight: Bool {
        get { self[MarkdownFillContainerHeightKey.self] }
        set { self[MarkdownFillContainerHeightKey.self] = newValue }
    }

    var markdownFillContainerWidth: Bool {
        get { self[MarkdownFillContainerWidthKey.self] }
        set { self[MarkdownFillContainerWidthKey.self] = newValue }
    }

    public var markdownGroupItemCount: Int {
        get { self[MarkdownGroupItemCountKey.self] }
        set { self[MarkdownGroupItemCountKey.self] = newValue }
    }

    var markdownGroupThemeOverrides: [MarkdownGroup.Style: MarkdownGroupThemeConfiguration] {
        get { self[MarkdownGroupThemeOverridesKey.self] }
        set { self[MarkdownGroupThemeOverridesKey.self] = newValue }
    }

}

// MARK: - TextAlignment helpers

extension TextAlignment {
    var horizontalAlignment: HorizontalAlignment {
        switch self {
        case .leading:  return .leading
        case .trailing: return .trailing
        case .center:   return .center
        }
    }
    var frameAlignment: Alignment {
        switch self {
        case .leading:  return .leading
        case .trailing: return .trailing
        case .center:   return .center
        }
    }
}

// MARK: - Design System Group Theme Configuration

public struct MarkdownGroupThemeConfiguration: Sendable {
    public var layout: MarkdownGroup.Layout
    public var spacing: CGFloat
    public var alignment: TextAlignment
    public var verticalAlignment: VerticalAlignment
    public var padding: EdgeInsets
    public var cornerRadius: CGFloat
    public var borderWidth: CGFloat
    public var shadowRadius: CGFloat
    public var bleed: Bool
    public var full: Bool
    public var backgroundColor: Color?
    public var backgroundToken: MarkdownColorPalette.MarkdownColor?
    public var borderColor: Color?
    public var borderToken: MarkdownColorPalette.MarkdownColor?
    public var shadowColor: Color?
    public var shadowToken: MarkdownColorPalette.MarkdownColor?
    public var bgOverlay: MarkdownGroup.BgOverlay
    public var columns: Int?
    public var minCellWidth: CGFloat?

    public init(
        layout: MarkdownGroup.Layout = .column,
        spacing: CGFloat = 16,
        alignment: TextAlignment = .leading,
        verticalAlignment: VerticalAlignment = .center,
        padding: EdgeInsets = EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
        cornerRadius: CGFloat = 12,
        borderWidth: CGFloat = 1,
        shadowRadius: CGFloat = 4,
        bleed: Bool = false,
        full: Bool = false,
        backgroundColor: Color? = nil,
        backgroundToken: MarkdownColorPalette.MarkdownColor? = nil,
        borderColor: Color? = nil,
        borderToken: MarkdownColorPalette.MarkdownColor? = nil,
        shadowColor: Color? = nil,
        shadowToken: MarkdownColorPalette.MarkdownColor? = nil,
        bgOverlay: MarkdownGroup.BgOverlay = .dark,
        columns: Int? = nil,
        minCellWidth: CGFloat? = nil
    ) {
        self.layout = layout
        self.spacing = spacing
        self.alignment = alignment
        self.verticalAlignment = verticalAlignment
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.borderWidth = borderWidth
        self.shadowRadius = shadowRadius
        self.bleed = bleed
        self.full = full
        self.backgroundColor = backgroundColor
        self.backgroundToken = backgroundToken
        self.borderColor = borderColor
        self.borderToken = borderToken
        self.shadowColor = shadowColor
        self.shadowToken = shadowToken
        self.bgOverlay = bgOverlay
        self.columns = columns
        self.minCellWidth = minCellWidth
    }

    public static func defaultConfiguration(for style: MarkdownGroup.Style) -> MarkdownGroupThemeConfiguration {
        switch style {
        case .card:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 16,
                alignment: .leading,
                padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
                cornerRadius: 12,
                borderWidth: 1,
                shadowRadius: 4,
                full: false,
                backgroundToken: .cardBackground,
                borderToken: .border,
                shadowToken: .shadow,
                bgOverlay: .dark
            )
        case .positiveCard:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 16,
                alignment: .leading,
                padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
                cornerRadius: 12,
                borderWidth: 1,
                shadowRadius: 4,
                full: false,
                backgroundToken: .positiveBackground,
                borderToken: .positiveBorder,
                shadowToken: .shadow,
                bgOverlay: .dark
            )
        case .negativeCard:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 16,
                alignment: .leading,
                padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
                cornerRadius: 12,
                borderWidth: 1,
                shadowRadius: 4,
                full: false,
                backgroundToken: .negativeBackground,
                borderToken: .negativeBorder,
                shadowToken: .shadow,
                bgOverlay: .dark
            )
        case .neutralCard:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 16,
                alignment: .leading,
                padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
                cornerRadius: 12,
                borderWidth: 1,
                shadowRadius: 4,
                full: false,
                backgroundToken: .neutralBackground,
                borderToken: .neutralBorder,
                shadowToken: .shadow,
                bgOverlay: .dark
            )
        case .hero:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 16,
                alignment: .center,
                padding: EdgeInsets(top: 24, leading: 20, bottom: 24, trailing: 20),
                cornerRadius: 16,
                borderWidth: 0,
                shadowRadius: 0,
                bleed: true,
                full: true,
                backgroundToken: .cardBackground,
                bgOverlay: .dark
            )
        case .carousel:
            return MarkdownGroupThemeConfiguration(
                layout: .carousel,
                spacing: 12,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                full: true,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .grid:
            return MarkdownGroupThemeConfiguration(
                layout: .grid,
                spacing: 12,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                full: true,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .flow:
            return MarkdownGroupThemeConfiguration(
                layout: .flow,
                spacing: 8,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                full: true,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .auto:
            return MarkdownGroupThemeConfiguration(
                layout: .auto,
                spacing: 16,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                full: true,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .row:
            return MarkdownGroupThemeConfiguration(
                layout: .row,
                spacing: 12,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                full: true,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .column:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 16,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                full: true,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .plain:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 16,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .spacer:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 0,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .liveContent:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 0,
                padding: EdgeInsets(),
                cornerRadius: 0,
                borderWidth: 0,
                shadowRadius: 0,
                backgroundToken: .clear,
                bgOverlay: .none
            )
        case .skeleton:
            return MarkdownGroupThemeConfiguration(
                layout: .skeleton,
                spacing: 16,
                alignment: .leading,
                padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
                cornerRadius: 12,
                borderWidth: 1,
                shadowRadius: 4,
                full: false,
                backgroundToken: .cardBackground,
                borderToken: .border,
                shadowToken: .shadow,
                bgOverlay: .dark
            )
        case .tableview:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 0,
                alignment: .leading,
                padding: EdgeInsets(),
                cornerRadius: 12,
                borderWidth: 1,
                shadowRadius: 4,
                full: false,
                backgroundToken: .cardBackground,
                borderToken: .border,
                shadowToken: .shadow,
                bgOverlay: .dark
            )
        case .chart, .barChart, .horizontalBarChart, .lineChart, .areaChart, .pointChart, .pieChart, .progressChart:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 12,
                alignment: .leading,
                padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
                cornerRadius: 12,
                borderWidth: 1,
                shadowRadius: 4,
                full: false,
                backgroundToken: .cardBackground,
                borderToken: .border,
                shadowToken: .shadow,
                bgOverlay: .dark
            )
        case .custom:
            return MarkdownGroupThemeConfiguration(
                layout: .column,
                spacing: 16,
                alignment: .leading,
                padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
                cornerRadius: 12,
                borderWidth: 1,
                shadowRadius: 4,
                backgroundToken: .cardBackground,
                borderToken: .border,
                shadowToken: .shadow,
                bgOverlay: .dark
            )
        }
    }
}

// MARK: - View Modifiers & Extensions

extension View {
    /// Configures layout and presentation parameters for standard or custom group styles.
    public func markdownGroupTheme(
        _ style: MarkdownGroup.Style,
        configure: @escaping (inout MarkdownGroupThemeConfiguration) -> Void
    ) -> some View {
        transformEnvironment(\.markdownGroupThemeOverrides) { overrides in
            var config = overrides[style] ?? MarkdownGroupThemeConfiguration.defaultConfiguration(for: style)
            configure(&config)
            overrides[style] = config
        }
    }


    /// Applies the group layout and visual treatment.
    public func markdownGroupStyle(
        _ group: MarkdownGroup
    ) -> some View {
        self.modifier(
            MarkdownGroupStyle(
                group: group
            )
        )
    }

    /// Applies the group layout and visual treatment.
    public func markdownGroupStyle(
        _ style: MarkdownGroup.Style,
        bgImage: String? = nil
    ) -> some View {
        self.modifier(
            MarkdownGroupStyle(
                style: style,
                bgImage: bgImage
            )
        )
    }
}

// MARK: - Markdown Group Style (Internal)

struct MarkdownGroupStyle: ViewModifier {
    let group: MarkdownGroup?
    let style: MarkdownGroup.Style
    let bgImage: String?

    @Environment(\.markdownCustomGroupStyles) private var customGroupStyles

    init(
        group: MarkdownGroup? = nil,
        style: MarkdownGroup.Style = .plain,
        bgImage: String? = nil
    ) {
        self.group = group
        self.style = group?.style ?? style
        self.bgImage = group?.bgImage ?? bgImage
    }

    func body(content: Content) -> some View {
        if case .custom(let name, let attrs) = style {
            let styleId = MarkdownStyleIdentifier(name)
            if let resolver = customGroupStyles[styleId.rawValue] ?? customGroupStyles[styleId.name] {
                let config = MarkdownGroupConfiguration(
                    id: group?.id ?? "",
                    style: styleId,
                    attributes: attrs.isEmpty ? (group?.attributes ?? [:]) : attrs,
                    content: AnyView(content),
                    body: group?.body ?? MarkdownCustomBody("")
                )
                if let customView = resolver(config) {
                    return AnyView(customView)
                }
            }
            // Fallback for unhandled custom group style
            return AnyView(
                MarkdownGroupContentView(
                    style: .plain,
                    bgImage: bgImage
                ) {
                    content
                }
                .markdownIgnoreInContainerSizing(false)
            )
        }

        // Built-in Core Archetypes (.card, .hero, .carousel, .row, .column, etc.)
        return AnyView(
            MarkdownGroupContentView(
                group: group,
                style: style,
                bgImage: bgImage
            ) {
                content
            }
        )
    }
}

// MARK: - Group Content Layout View

struct MarkdownGroupContentView<Content: View>: View {
    let group: MarkdownGroup?
    let style: MarkdownGroup.Style
    let bgImage: String?
    @ViewBuilder let content: () -> Content

    init(
        group: MarkdownGroup? = nil,
        style: MarkdownGroup.Style = .plain,
        bgImage: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.group = group
        self.style = style
        self.bgImage = bgImage
        self.content = content
    }

    @Environment(\.markdownGroupThemeOverrides) private var themeOverrides
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownBackgroundPalette) private var backgroundPalette
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.markdownContentSpacing) private var enclosingSpacing
    @Environment(\.markdownFillContainerWidth) private var fillContainerWidth
    @Environment(\.markdownFillContainerHeight) private var fillContainerHeight
    @Environment(\.markdownMaxCardWidth) private var maxCardWidth
    @Environment(\.markdownParentBlockType) private var parentBlockType
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.markdownGroupItemCount) private var groupItemCount
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.markdownAdaptiveDynamicTypeLayout) private var adaptiveDynamicTypeLayout

    /// `.large` reproduces the original fixed geometry exactly — passing it through when
    /// the opt-out is active collapses every Dynamic-Type-aware code path back to legacy
    /// behavior with no second code path to maintain.
    private var effectiveTypeSize: DynamicTypeSize {
        adaptiveDynamicTypeLayout ? dynamicTypeSize : .large
    }

    @State private var dynamicLuminance: Double? = nil
    @State private var loadedBackgroundImage: MarkdownPlatformImage? = nil

    var body: some View {
        let isTableView = (style == .tableview) || (style == .card && (group?.rawBody.contains("{chevron}") == true || group?.attributes["tableview"] != nil))
        let hasTableIcons = isTableView && ((group?.rawBody.contains { $0.isEmoji } == true) || (group?.rawBody.contains("icon:") == true))

        let theme: MarkdownGroupThemeConfiguration = {
            var t = themeOverrides[style] ?? MarkdownGroupThemeConfiguration.defaultConfiguration(for: style)
            if isTableView {
                t.padding = EdgeInsets()
                t.spacing = 0
                t.cornerRadius = 12
                t.borderWidth = 1
            } else if layoutContext.isFlow && (style == .card || style == .plain) {
                t.padding = EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
                t.cornerRadius = 8
                t.borderWidth = 1
                t.shadowRadius = 0
                t.full = false
                t.backgroundToken = .cardBackground
                t.borderToken = .border
            }
            return t
        }()

        let resolvedURL: URL? = {
            guard let raw = bgImage?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
            var cleaned = raw
            if (cleaned.hasPrefix("\"") && cleaned.hasSuffix("\"")) || (cleaned.hasPrefix("'") && cleaned.hasSuffix("'")) {
                cleaned = String(cleaned.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if let direct = URL(string: cleaned) { return direct }
            if let encoded = cleaned.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let u = URL(string: encoded) {
                return u
            }
            return nil
        }()

        let hasExplicitBackground: Bool = {
            if resolvedURL != nil { return true }
            if theme.backgroundColor != nil { return true }
            if let token = theme.backgroundToken, token != .clear { return true }
            return false
        }()

        let isDark = computeIsDark(theme: theme, hasImage: resolvedURL != nil)

        let effectiveLuminance: Double? = {
            if resolvedURL != nil {
                if let dyn = dynamicLuminance {
                    return ImageLuminanceAnalyzer.shared.effectiveLuminance(imageLuminance: dyn, overlay: theme.bgOverlay)
                }
                return nil
            }
            if let bg = theme.backgroundColor {
                return ImageLuminanceAnalyzer.shared.luminance(for: bg, colorScheme: colorScheme)
            }
            if let token = theme.backgroundToken, token != .clear {
                return ImageLuminanceAnalyzer.shared.luminance(for: colorPalette.color(for: token), colorScheme: colorScheme)
            }
            return nil
        }()

        let effectiveLayout: MarkdownGroup.Layout = {
            if let customLayout = group?.attributes["layout"] {
                return MarkdownGroup.Layout.layout(for: customLayout)
            }
            return theme.layout
        }()

        let isSkeleton = (style == .skeleton || effectiveLayout == .skeleton)
        let layoutView = groupLayout(
            layout: effectiveLayout,
            theme: theme,
            content: content
        )
        .environment(\.markdownContentSpacing, theme.spacing)
        .environment(\.markdownGroupAlignment, theme.alignment)
        .environment(\.markdownIsInsideTableView, isTableView)
        .environment(\.markdownTableViewHasIcons, hasTableIcons)

        let skeletonAwareLayoutView: AnyView = {
            if isSkeleton && effectiveLayout != .skeleton {
                return AnyView(layoutView.modifier(MarkdownShimmerModifier()))
            }
            return AnyView(layoutView)
        }()

        let configuredLayoutView = skeletonAwareLayoutView
            .modifier(ConditionalDarkBackgroundModifier(
                hasExplicitBackground: hasExplicitBackground,
                isDark: isDark,
                luminance: effectiveLuminance
            ))

        let decorated = applyCardDecoration(
            configuredLayoutView,
            theme: theme,
            resolvedURL: resolvedURL,
            isDark: isDark,
            hasExplicitBackground: hasExplicitBackground,
            isSkeleton: isSkeleton
        )

        let isIgnored = (effectiveLayout == .carousel || effectiveLayout == .auto || effectiveLayout == .grid || style == .hero)
        return decorated.markdownIgnoreInContainerSizing(isIgnored)
    }

    @ViewBuilder
    private func groupLayout(
        layout: MarkdownGroup.Layout,
        theme: MarkdownGroupThemeConfiguration,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        switch layout {
        case .row:
            // At large accessibility sizes a fixed-height row of several text elements has
            // no room to wrap — reflow to a vertical stack instead of squeezing/clipping.
            if effectiveTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: theme.spacing) {
                    content()
                        .environment(\.markdownLayoutContext, .vertical)
                        .environment(\.markdownFillContainerWidth, true)
                }
            } else {
                HStack(alignment: theme.verticalAlignment, spacing: theme.spacing) {
                    content()
                        .environment(\.markdownLayoutContext, .horizontal)
                        .environment(\.markdownFillContainerWidth, false)
                }
            }
        case .flow:
            MarkdownFlowLayout(spacing: theme.spacing) {
                content()
                    .environment(\.markdownLayoutContext, .flex)
                    .environment(\.markdownFillContainerWidth, false)
            }
        case .grid:
            // Column count is a host-level style concern (theme.columns), not something
            // authored in markdown — grids auto-compute their column count otherwise.
            let isCompact = (horizontalSizeClass == .compact)
            let resolvedCols: Int? = theme.columns ?? group?.attributes["columns"].flatMap(Int.init)
            let resolvedSpacing: CGFloat = isCompact ? min(theme.spacing, 12) : theme.spacing
            let resolvedMinWidth: CGFloat = {
                if let tm = theme.minCellWidth { return tm }
                if let sm = group?.attributes["min-cell-width"], let d = Double(sm) { return CGFloat(d) }
                if let sm = group?.attributes["min-width"], let d = Double(sm) { return CGFloat(d) }
                return 140
            }()
            MarkdownGridLayout(
                columns: resolvedCols,
                spacing: resolvedSpacing,
                minCellWidth: resolvedMinWidth,
                dynamicTypeSize: effectiveTypeSize
            ) {
                content()
                    .environment(\.markdownLayoutContext, .grid)
                    .environment(\.markdownFillContainerWidth, true)
                    .environment(\.markdownFillContainerHeight, true)
            }
        case .carousel:
            MarkdownCarouselContainer(spacing: theme.spacing) {
                content()
                    .environment(\.markdownLayoutContext, .carousel)
                    .environment(\.markdownFillContainerHeight, true)
                    .environment(\.markdownFillContainerWidth, true)
            }
            .markdownIgnoreInContainerSizing(true)
        case .auto:
            AdaptiveFlexLayout(spacing: theme.spacing, thresholdRatio: 0.70, dynamicTypeSize: effectiveTypeSize) {
                content()
                    .environment(\.markdownLayoutContext, .auto)
                    .environment(\.markdownFillContainerWidth, true)
            }
            .markdownIgnoreInContainerSizing(true)
        case .skeleton:
            let isVertical = (layoutContext == .vertical)
            let fillWidth = !layoutContext.isFlow && (fillContainerWidth || theme.full || isVertical)
            let hasEmptyContent = (groupItemCount == 0 && (group?.rawBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true))
            AdaptiveVStack(
                alignment: theme.alignment.horizontalAlignment,
                spacing: theme.spacing,
                maxContainerWidth: maxCardWidth,
                isFullWidth: fillWidth,
                isFullHeight: fillContainerHeight
            ) {
                if hasEmptyContent {
                    VStack(alignment: theme.alignment.horizontalAlignment, spacing: 10) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.gray.opacity(0.35))
                            .frame(height: 16)
                            .frame(maxWidth: 180)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.gray.opacity(0.35))
                            .frame(height: 12)
                            .frame(maxWidth: .infinity)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.gray.opacity(0.35))
                            .frame(height: 12)
                            .frame(maxWidth: 240)
                    }
                    .padding(.vertical, 4)
                } else {
                    content()
                        .environment(\.markdownFillContainerHeight, false)
                        .environment(\.markdownFillContainerWidth, true)
                }
            }
            .frame(maxWidth: fillWidth ? .infinity : nil, alignment: theme.alignment.frameAlignment)
            .modifier(MarkdownShimmerModifier())
        default:
            let isVertical = (layoutContext == .vertical)
            let fillWidth = !layoutContext.isFlow && (fillContainerWidth || theme.full || isVertical)
            AdaptiveVStack(
                alignment: theme.alignment.horizontalAlignment,
                spacing: theme.spacing,
                maxContainerWidth: maxCardWidth,
                isFullWidth: fillWidth,
                isFullHeight: fillContainerHeight
            ) {
                content()
                    .environment(\.markdownFillContainerHeight, false)
                    .environment(\.markdownFillContainerWidth, true)
            }
            .frame(maxWidth: fillWidth ? .infinity : nil, alignment: theme.alignment.frameAlignment)
        }
    }

    @ViewBuilder
    private func applyCardDecoration<V: View>(
        _ view: V,
        theme: MarkdownGroupThemeConfiguration,
        resolvedURL: URL?,
        isDark: Bool,
        hasExplicitBackground: Bool,
        isSkeleton: Bool = false
    ) -> some View {
        let isCompact = (horizontalSizeClass == .compact)
        let cr = (isCompact && theme.bleed) ? 0 : theme.cornerRadius
        let isVertical = (layoutContext == .vertical)
        let isGrid = (layoutContext == .grid)
        let fillWidth = !layoutContext.isFlow && (fillContainerWidth || theme.full || isVertical)
        let resolvedPadding: EdgeInsets = {
            if isCompact && isGrid {
                return EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
            }
            return theme.padding
        }()
        let padded = view
            .markdownPadding(resolvedPadding)
            .frame(
                maxWidth: fillWidth ? .infinity : nil,
                maxHeight: fillContainerHeight ? .infinity : nil,
                alignment: resolvedAlignment(for: theme)
            )

        if let imageURL = resolvedURL {
            padded
                .background(
                    ZStack {
                        Group {
                            if let loadedBackgroundImage {
                                #if canImport(UIKit)
                                Image(uiImage: loadedBackgroundImage)
                                    .resizable()
                                #elseif canImport(AppKit)
                                Image(nsImage: loadedBackgroundImage)
                                    .resizable()
                                #endif
                            } else {
                                Color.clear
                            }
                        }
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        switch theme.bgOverlay {
                        case .dark:
                            Rectangle().fill(Color.black.opacity(0.45))
                        case .light:
                            Rectangle().fill(Color.white.opacity(0.55))
                        case .none:
                            Color.clear
                        }
                    }
                    .clipped()
                )
                .background(resolvedFill(theme: theme))
                .clipShape(RoundedRectangle(cornerRadius: cr))
                .overlay(
                    Group {
                        if theme.borderWidth > 0, let border = resolvedBorderColor(theme: theme) {
                            RoundedRectangle(cornerRadius: cr).stroke(border, lineWidth: theme.borderWidth)
                        }
                    }
                )
                .overlay(alignment: .top) { skeletonOverlay(isSkeleton: isSkeleton, cornerRadius: cr) }
                .shadow(
                    color: (theme.shadowRadius > 0 ? resolvedShadowColor(theme: theme) : nil) ?? .clear,
                    radius: theme.shadowRadius,
                    x: 0,
                    y: 2
                )
                .foregroundStyle(isDark ? .white : .primary)
                .markdownBleed(theme.bleed, edges: (style == .hero) ? [.horizontal, .top] : .horizontal)
                .task(id: imageURL) {
                    if let result = await ImageLuminanceAnalyzer.shared.loadImageAndLuminance(for: imageURL) {
                        loadedBackgroundImage = result.image
                        dynamicLuminance = result.luminance
                    }
                }
        } else {
            let decorated = padded
                .background(resolvedFill(theme: theme))
                .clipShape(RoundedRectangle(cornerRadius: cr))
                .overlay(
                    Group {
                        if theme.borderWidth > 0, let border = resolvedBorderColor(theme: theme) {
                            RoundedRectangle(cornerRadius: cr).stroke(border, lineWidth: theme.borderWidth)
                        }
                    }
                )
                .overlay(alignment: .top) { skeletonOverlay(isSkeleton: isSkeleton, cornerRadius: cr) }
                .shadow(
                    color: (theme.shadowRadius > 0 ? resolvedShadowColor(theme: theme) : nil) ?? .clear,
                    radius: theme.shadowRadius,
                    x: 0,
                    y: 2
                )
                .markdownBleed(theme.bleed, edges: (style == .hero) ? [.horizontal, .top] : .horizontal)

            if hasExplicitBackground {
                decorated.foregroundStyle(isDark ? .white : .primary)
            } else {
                decorated
            }
        }
    }

    @ViewBuilder
    private func skeletonOverlay(isSkeleton: Bool, cornerRadius: CGFloat) -> some View {
        if isSkeleton {
            MarkdownProcessingIndicator(cornerRadius: cornerRadius)
        }
    }

    private func computeIsDark(theme: MarkdownGroupThemeConfiguration, hasImage: Bool) -> Bool {
        if hasImage {
            if let dyn = dynamicLuminance {
                let effective = ImageLuminanceAnalyzer.shared.effectiveLuminance(imageLuminance: dyn, overlay: theme.bgOverlay)
                return ImageLuminanceAnalyzer.shared.isDark(effectiveLuminance: effective)
            }
            switch theme.bgOverlay {
            case .dark: return true
            case .light: return false
            case .none: return true
            }
        }
        if let bg = theme.backgroundColor {
            return ImageLuminanceAnalyzer.shared.isDark(color: bg, colorScheme: colorScheme)
        }
        if let token = theme.backgroundToken, token != .clear {
            return ImageLuminanceAnalyzer.shared.isDark(color: colorPalette.color(for: token), colorScheme: colorScheme)
        }
        return colorScheme == .dark
    }

    private func resolvedFill(theme: MarkdownGroupThemeConfiguration) -> AnyShapeStyle {
        if let bg = theme.backgroundColor {
            return AnyShapeStyle(bg)
        }
        if let token = theme.backgroundToken {
            if let bgDef = backgroundPalette.background(for: token.name) {
                return bgDef.resolvedShapeStyle()
            }
            return AnyShapeStyle(colorPalette.color(for: token))
        }
        return AnyShapeStyle(Color.clear)
    }

    private func resolvedBorderColor(theme: MarkdownGroupThemeConfiguration) -> Color? {
        if let bc = theme.borderColor {
            return bc
        }
        if let token = theme.borderToken {
            let c = colorPalette.color(for: token)
            return c == .clear ? nil : c
        }
        return nil
    }

    private func resolvedShadowColor(theme: MarkdownGroupThemeConfiguration) -> Color? {
        if let sc = theme.shadowColor {
            return sc
        }
        if let token = theme.shadowToken {
            let c = colorPalette.color(for: token)
            return c == .clear ? nil : c
        }
        return nil
    }

    private func resolvedAlignment(for theme: MarkdownGroupThemeConfiguration) -> Alignment {
        let h = theme.alignment.horizontalAlignment
        let v: VerticalAlignment = {
            if fillContainerHeight {
                switch theme.verticalAlignment {
                case .bottom: return .bottom
                default: return .top
                }
            }
            return theme.verticalAlignment
        }()
        return Alignment(horizontal: h, vertical: v)
    }
}

// MARK: - Conditional Dark Background Modifier

private struct ConditionalDarkBackgroundModifier: ViewModifier {
    let hasExplicitBackground: Bool
    let isDark: Bool
    let luminance: Double?

    func body(content: Content) -> some View {
        if hasExplicitBackground {
            content
                .environment(\.markdownIsDarkBackground, isDark)
                .environment(\.markdownBackgroundLuminance, luminance)
                .environment(\.colorScheme, isDark ? .dark : .light)
        } else {
            content
        }
    }
}

// MARK: - Markdown Processing Indicator

public struct MarkdownProcessingIndicator: View {
    public let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = 12) {
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let cycle: Double = 1.35
            let progress = CGFloat((time.truncatingRemainder(dividingBy: cycle)) / cycle)
            let barWidth: CGFloat = 0.45
            let startX = -barWidth + progress * (1.0 + barWidth * 2)
            let endX = startX + barWidth

            LinearGradient(
                stops: [
                    .init(color: Color.accentColor.opacity(0.0), location: 0.0),
                    .init(color: Color.accentColor.opacity(0.85), location: 0.5),
                    .init(color: Color.accentColor.opacity(0.0), location: 1.0)
                ],
                startPoint: UnitPoint(x: startX, y: 0.5),
                endPoint: UnitPoint(x: endX, y: 0.5)
            )
            .frame(height: 2.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Markdown Shimmer Modifier

public struct MarkdownShimmerModifier: ViewModifier {
    public init() {}

    public func body(content: Content) -> some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let cycle: Double = 1.35
            let progress = CGFloat((time.truncatingRemainder(dividingBy: cycle)) / cycle)
            let bandWidth: CGFloat = 0.55
            let startX = -bandWidth + progress * (1.0 + bandWidth * 2)
            let endX = startX + bandWidth
            let pulse = 0.82 + 0.18 * CGFloat(sin(Double(progress) * 2 * .pi))

            content
                .redacted(reason: .placeholder)
                .grayscale(1.0)
                .opacity(pulse)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.32), location: 0.0),
                            .init(color: .black.opacity(1.0), location: 0.5),
                            .init(color: .black.opacity(0.32), location: 1.0)
                        ],
                        startPoint: UnitPoint(x: startX, y: 0.15),
                        endPoint: UnitPoint(x: endX, y: 0.85)
                    )
                )
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading content")
    }
}

