//
//  MarkdownChartStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import SwiftUI

/// Default styling modifier applied to chart containers in MarkdownUI.
///
/// Wraps the chart content (including any accompanying title/description blocks) in a styled card
/// with consistent padding, rounded corners, subtle border stroke, and shadow.
public struct MarkdownChartStyle: ViewModifier {
    @Environment(\.markdownColorPalette) private var colorPalette

    public let data: MarkdownChartData

    public init(data: MarkdownChartData) {
        self.data = data
    }

    public func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colorPalette.color(for: .cardBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(colorPalette.color(for: .border), lineWidth: 1)
            )
            .shadow(color: colorPalette.color(for: .shadow).opacity(0.08), radius: 4, x: 0, y: 2)
    }
}

extension View {
    /// Applies the default chart card container style to this view.
    public func markdownChart(data: MarkdownChartData) -> some View {
        self.modifier(MarkdownChartStyle(data: data))
    }
}

// MARK: - Progress Chart Configuration & Style View

/// Configuration model passed to progress chart style renderers.
public struct MarkdownProgressItemConfiguration: Sendable, Identifiable {
    public var id: String { point.id }
    public let point: MarkdownChartPoint
    public let index: Int
    public let total: Double
    public let fraction: Double
    public let percentInt: Int
    public let barColor: Color
    public let accessibilityValue: String
    public let isSelected: Bool
    public let isDimmed: Bool
    public let isInteractive: Bool
    public let onSelect: (@MainActor () -> Void)?

    public init(
        point: MarkdownChartPoint,
        index: Int,
        total: Double,
        fraction: Double,
        percentInt: Int,
        barColor: Color,
        accessibilityValue: String,
        isSelected: Bool = false,
        isDimmed: Bool = false,
        isInteractive: Bool = false,
        onSelect: (@MainActor () -> Void)? = nil
    ) {
        self.point = point
        self.index = index
        self.total = total
        self.fraction = fraction
        self.percentInt = percentInt
        self.barColor = barColor
        self.accessibilityValue = accessibilityValue
        self.isSelected = isSelected
        self.isDimmed = isDimmed
        self.isInteractive = isInteractive
        self.onSelect = onSelect
    }
}

/// Standard visual decoration view for an individual progress chart row.
///
/// Encapsulates the visual appearance and geometry of a progress item:
/// - Label and percentage header with typography and alignment
/// - 100% capacity background track capsule with subtle border
/// - Overlapping progress fill capsule from the leading edge
/// - Active selection highlights and unselected dimming
/// - First-class accessibility attributes, VoiceOver traits, actions, and hints
public struct MarkdownProgressItemStyleView: View {
    public let configuration: MarkdownProgressItemConfiguration
    public var barHeight: CGFloat

    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette

    public init(
        configuration: MarkdownProgressItemConfiguration,
        barHeight: CGFloat = 8
    ) {
        self.configuration = configuration
        self.barHeight = barHeight
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            headerView
            trackView
        }
        .padding(configuration.isInteractive ? 4 : 0)
        .background(
            configuration.isSelected
                ? RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(colorPalette.color(for: .accent).opacity(0.08))
                : nil
        )
        .overlay(
            configuration.isSelected
                ? RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(colorPalette.color(for: .accent).opacity(0.35), lineWidth: 1)
                : nil
        )
        .contentShape(Rectangle())
        .opacity(configuration.isDimmed ? 0.4 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: configuration.isSelected)
        .animation(.easeInOut(duration: 0.2), value: configuration.isDimmed)
        .onTapGesture {
            if configuration.isInteractive {
                configuration.onSelect?()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(configuration.point.x)
        .accessibilityValue(
            configuration.isSelected
                ? "\(configuration.accessibilityValue), selected"
                : configuration.accessibilityValue
        )
        .accessibilityAddTraits(
            configuration.isSelected
                ? [.isButton, .isSelected]
                : (configuration.isInteractive ? [.isButton] : [])
        )
        .accessibilityAction(named: "Select \(configuration.point.x)") {
            configuration.onSelect?()
        }
        .accessibilityAction(.default) {
            configuration.onSelect?()
        }
        .accessibilityHint(
            configuration.isInteractive
                ? (configuration.isSelected ? "Double tap to deselect" : "Double tap to select and reveal details")
                : ""
        )
    }

    @ViewBuilder
    private var headerView: some View {
        HStack {
            Text(configuration.point.x)
                .font((fontPalette.font(for: .body) ?? .body).weight(configuration.isSelected ? .semibold : .medium))
                .foregroundColor(configuration.isSelected ? colorPalette.color(for: .accent) : colorPalette.color(for: .defaultTextColor))
            Spacer()
            Text("\(configuration.percentInt)%")
                .font((fontPalette.font(for: .callout) ?? .callout).weight(configuration.isSelected ? .bold : .semibold))
                .monospacedDigit()
                .foregroundColor(configuration.isSelected ? colorPalette.color(for: .accent) : colorPalette.color(for: .defaultTextColor))
        }
    }

    @ViewBuilder
    private var trackView: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                // 100% full-width background bar indicating total capacity/goal
                Capsule()
                    .fill(colorPalette.color(for: .neutralBackground))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                configuration.isSelected
                                    ? colorPalette.color(for: .accent).opacity(0.5)
                                    : colorPalette.color(for: .border).opacity(0.25),
                                lineWidth: configuration.isSelected ? 1.0 : 0.5
                            )
                    )
                    .frame(width: proxy.size.width, height: barHeight)

                // Completed progress bar overlapping the background track from the leading edge
                Capsule()
                    .fill(configuration.barColor)
                    .frame(
                        width: max(0, min(proxy.size.width, proxy.size.width * CGFloat(configuration.fraction))),
                        height: barHeight
                    )
            }
        }
        .frame(height: barHeight)
        .accessibilityHidden(true)
    }
}

// MARK: - Chart Tooltip Placement

/// Where a chart's selection tooltip callout appears.
public enum MarkdownChartTooltipPlacement: Sendable, Equatable {
    /// Floats above the chart, centered.
    case top
    /// Floats over the chart's top-trailing corner.
    case topTrailing
    /// Floats centered over the chart — for a donut/pie chart this lands in the hole.
    case center
    /// Renders as a normal view beneath the chart, reserving its own layout space instead of
    /// floating over the marks.
    case bottom
    /// No built-in tooltip at all.
    case hidden
}

private struct MarkdownChartTooltipPlacementKey: EnvironmentKey {
    static let defaultValue: MarkdownChartTooltipPlacement? = nil
}

extension EnvironmentValues {
    /// `nil` means "no override" — `MarkdownChartView` falls back to its own per-chart-type
    /// default (see `.markdownChartTooltipPlacement(_:)`).
    public var markdownChartTooltipPlacement: MarkdownChartTooltipPlacement? {
        get { self[MarkdownChartTooltipPlacementKey.self] }
        set { self[MarkdownChartTooltipPlacementKey.self] = newValue }
    }
}

extension View {
    /// Overrides where `MarkdownChartView` places its built-in selection tooltip callout.
    ///
    /// When left unset (`nil`, the default), each chart uses a placement suited to its own
    /// shape: `.bottom` for bar charts, `.center` for pie/donut charts (inside the hole),
    /// `.top` for line/area charts, and `.topTrailing` for point charts. Pass an explicit
    /// placement to override that default for every bar/pie/line/area/point chart in scope
    /// (or scoped to a single chart by applying the modifier closer to it in the view tree).
    /// Pass `.hidden` to turn the built-in callout off entirely and build your own tooltip UI
    /// anywhere on screen, driven by the same state a chart already exposes: the
    /// `selection: @var` binding and the contextual variables populated on selection
    /// (`@selectedKey`, `@selectedValue`, `@selectedTotal`, `@selectedFraction`,
    /// `@selectedPercent`). A `::: card if: @var` block reacting to that binding is one way to
    /// do this declaratively; reading the same bound variable from your host SwiftUI code is
    /// another.
    ///
    /// Progress charts are the one exception: they always show attainment inline on each row
    /// and never render a floating callout, so this modifier — default or explicit override —
    /// has no visual effect on them.
    public func markdownChartTooltipPlacement(_ placement: MarkdownChartTooltipPlacement?) -> some View {
        environment(\.markdownChartTooltipPlacement, placement)
    }
}

// MARK: - Chart Mark Size Customization

/// Sizing knobs for the marks a chart draws — bar thickness, line stroke width, and point/symbol
/// size — so a consuming app can make bars thinner/thicker, lines heavier/lighter, etc. per its
/// own design system without needing anything beyond the public environment modifier below.
public struct MarkdownChartMarkStyle: Sendable, Equatable {
    /// Bar width as a fraction of the space available per category (0...1). Swift Charts' automatic
    /// sizing is used when `nil`.
    public var barWidthRatio: CGFloat?
    /// Stroke width for `LineMark`s (line and area charts).
    public var lineWidth: CGFloat
    /// Symbol size for `PointMark`s (point charts and the point markers on line charts).
    public var pointSize: CGFloat

    public init(barWidthRatio: CGFloat? = nil, lineWidth: CGFloat = 2, pointSize: CGFloat = 60) {
        self.barWidthRatio = barWidthRatio
        self.lineWidth = lineWidth
        self.pointSize = pointSize
    }

    public static let automatic = MarkdownChartMarkStyle()
}

private struct MarkdownChartMarkStyleKey: EnvironmentKey {
    static let defaultValue = MarkdownChartMarkStyle.automatic
}

extension EnvironmentValues {
    public var markdownChartMarkStyle: MarkdownChartMarkStyle {
        get { self[MarkdownChartMarkStyleKey.self] }
        set { self[MarkdownChartMarkStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the bar width, line thickness, and point size `MarkdownChartView` uses when drawing
    /// its marks. Defaults to Swift Charts' automatic sizing (`.automatic`).
    public func markdownChartMarkStyle(_ style: MarkdownChartMarkStyle) -> some View {
        environment(\.markdownChartMarkStyle, style)
    }
}

// MARK: - Per-Category Mark Coloring

private struct MarkdownChartColorsByCategoryKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// When `true`, a single-series bar, line, area, or point chart colors each mark by its own
    /// category (x value) instead of the whole series sharing one flat accent color — the same
    /// per-category treatment pie/donut charts already get via `MarkdownChartData.sliceColors`.
    /// Defaults to `false`, preserving the existing one-color-per-series look. Has no effect on
    /// multi-series charts (already differentiated by series color) or on pie/progress charts.
    public var markdownChartColorsByCategory: Bool {
        get { self[MarkdownChartColorsByCategoryKey.self] }
        set { self[MarkdownChartColorsByCategoryKey.self] = newValue }
    }
}

extension View {
    /// Colors each mark of a single-series bar/line/area/point chart by its own category instead
    /// of using one flat accent color for the whole series. Pass a `MarkdownColorPalette` with
    /// `"series1"`, `"series2"`, … keys (read the same way `sliceColors`/`seriesColors` already
    /// do) to control colors beyond the first category; without overrides, the same fixed
    /// fallback ramp pie/donut charts use applies.
    public func markdownChartColorsByCategory(_ enabled: Bool = true) -> some View {
        environment(\.markdownChartColorsByCategory, enabled)
    }
}

// MARK: - Interactive Tooltip Card View

/// Floating interactive callout badge displaying the active category, series, and measure.
public struct MarkdownChartTooltipView: View {
    /// A single series' value row shown within a multi-series tooltip.
    public struct Entry: Identifiable, Sendable {
        public var id: String { name }
        public let name: String
        public let value: String
        public let color: Color?

        public init(name: String, value: String, color: Color? = nil) {
            self.name = name
            self.value = value
            self.color = color
        }
    }

    public let title: String
    public let entries: [Entry]
    public let detail: String?
    /// Whether to draw the card chrome (background fill, border, and shadow) behind the tooltip's
    /// text. Callers that place this view inside an already-visually-distinct region — e.g. a
    /// donut chart's own center hole — can pass `false` so the tooltip reads as plain centered
    /// text instead of a card floating inside another shape.
    public let showsCard: Bool

    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette

    /// Single-value convenience initializer, preserved for callers with only one measure to display.
    public init(title: String, value: String, detail: String? = nil, showsCard: Bool = true) {
        self.title = title
        self.entries = [Entry(name: "", value: value)]
        self.detail = detail
        self.showsCard = showsCard
    }

    /// Multi-series initializer: renders one row per entry, e.g. one per series at the selected category.
    public init(title: String, entries: [Entry], detail: String? = nil, showsCard: Bool = true) {
        self.title = title
        self.entries = entries
        self.detail = detail
        self.showsCard = showsCard
    }

    public var body: some View {
        // Without the card, the tooltip is meant to read as a centered label (e.g. inside a
        // donut's hole) rather than a left-aligned callout, so its internal stack centers too.
        VStack(alignment: showsCard ? .leading : .center, spacing: entries.count > 1 ? 4 : 2) {
            Text(title)
                .font((fontPalette.font(for: .caption) ?? .caption).weight(.semibold))
                .foregroundColor(colorPalette.color(for: .defaultTextColor))

            if entries.count > 1 {
                ForEach(entries) { entry in
                    HStack(spacing: 6) {
                        if let color = entry.color {
                            Circle()
                                .fill(color)
                                .frame(width: 6, height: 6)
                        }
                        Text(entry.name)
                            .font(fontPalette.font(for: .caption) ?? .caption)
                            .foregroundColor(colorPalette.color(for: .defaultTextColor).opacity(0.75))
                        Spacer(minLength: 10)
                        Text(entry.value)
                            .font((fontPalette.font(for: .caption) ?? .caption).weight(.bold))
                            .foregroundColor(entry.color ?? colorPalette.color(for: .accent))
                    }
                }
                if let detail {
                    Text(detail)
                        .font((fontPalette.font(for: .caption) ?? .caption))
                        .foregroundColor(colorPalette.color(for: .defaultTextColor).opacity(0.7))
                }
            } else {
                HStack(spacing: 4) {
                    Text(entries.first?.value ?? "")
                        .font((fontPalette.font(for: .body) ?? .body).weight(.bold))
                        .foregroundColor(colorPalette.color(for: .accent))
                    if let detail {
                        Text("(\(detail))")
                            .font((fontPalette.font(for: .caption) ?? .caption))
                            .foregroundColor(colorPalette.color(for: .defaultTextColor).opacity(0.7))
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .modifier(MarkdownChartTooltipCardModifier(showsCard: showsCard, colorPalette: colorPalette))
    }
}

/// Applies the tooltip's card chrome (background, rounded clip, border, shadow) only when
/// `showsCard` is true; otherwise leaves the tooltip's text as-is with no surrounding shape.
private struct MarkdownChartTooltipCardModifier: ViewModifier {
    let showsCard: Bool
    let colorPalette: MarkdownColorPalette

    func body(content: Content) -> some View {
        if showsCard {
            content
                .background(colorPalette.color(for: .cardBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(colorPalette.color(for: .border), lineWidth: 1)
                )
                .shadow(color: colorPalette.color(for: .shadow).opacity(0.12), radius: 6, x: 0, y: 3)
        } else {
            content
        }
    }
}

