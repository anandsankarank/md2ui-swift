//
//  MarkdownChartView.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import SwiftUI
import Charts

/// A pure functional SwiftUI view that renders native Swift Charts from `MarkdownChartData`.
///
/// In accordance with the MarkdownUI architectural design, this view is strictly zero-decoration:
/// it contains no card background, no borders, no padding, and no title headers.
/// All visual card chrome is applied via `MarkdownChartStyle`.
public struct MarkdownChartView: View {
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownValueById) private var valuesById
    @Environment(\.markdownAction) private var markdownAction
    @Environment(\.markdownChartTooltipPlacement) private var tooltipPlacementOverride
    @Environment(\.markdownChartMarkStyle) private var markStyle
    @Environment(\.markdownChartColorsByCategory) private var colorsByCategory
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.markdownAdaptiveDynamicTypeLayout) private var adaptiveDynamicTypeLayout

    public let data: MarkdownChartData
    public let height: CGFloat

    @State private var selectedX: String? = nil

    public init(data: MarkdownChartData, height: CGFloat = 240) {
        self.data = data
        self.height = height
    }

    /// `height` plus room for the legend, axis labels, and tooltips to grow into as Dynamic
    /// Type increases — all native Swift Charts text (legend, axis) already scales with
    /// Dynamic Type on its own; without this, that growing text has to fit inside a height
    /// that never grows, which is what reads as labels overlapping/cramming at larger sizes.
    private var effectiveHeight: CGFloat {
        let typeSize = adaptiveDynamicTypeLayout ? dynamicTypeSize : .large
        return height * typeSize.markdownLayoutScaleFactor
    }

    private var activeSelectedX: String? {
        // When bound, the external variable is always authoritative — including when it's empty,
        // which means "deselected" — so we never fall back to a possibly-stale local selection.
        if let varName = data.selectionVariable?.trimmingCharacters(in: CharacterSet(charactersIn: "@")) {
            let bound = valuesById.wrappedValue[varName]?.stringValue ?? ""
            return bound.isEmpty ? nil : bound
        }
        return selectedX
    }

    /// Whether `standardChart`'s marks should be colored per-category (via `sliceColors`)
    /// rather than per-series (via `seriesColors`). Only meaningful for a single series — a
    /// multi-series chart is already differentiated by series color, so the toggle is ignored
    /// there rather than producing a color scheme with no way to tell which series is which.
    private var usesCategoryColoring: Bool {
        colorsByCategory && data.series.count == 1
    }

    /// The `PlottableValue` each mark uses for `.foregroundStyle(by:)`, switching between
    /// per-series and per-category grouping depending on `usesCategoryColoring`.
    private func colorGroupKey(point: MarkdownChartPoint, series: MarkdownChartSeries) -> PlottableValue<String> {
        usesCategoryColoring ? .value(data.xLabel, point.x) : .value("Series", series.name)
    }

    /// Toggles selection for a tapped point: selecting it (and firing triggers) if it wasn't
    /// already selected, or clearing the selection if it was. Selection is tap-only — there is
    /// no drag-to-scrub — so this single discrete action is the entire interaction model; a
    /// `DragGesture` was tried first but any gesture that tracks movement, even one that tries
    /// to release non-matching directions, still costs a run-loop tick to arbitrate against an
    /// ancestor `ScrollView`'s own pan gesture and made scrolling past a chart feel uneven.
    /// `SpatialTapGesture` doesn't have this problem: it only recognizes once a touch ends
    /// without moving past the platform's tap tolerance, so a real scroll swipe simply never
    /// triggers it and the enclosing `ScrollView` claims the touch with no special-casing needed.
    private func handleSelection(for point: MarkdownChartPoint) {
        if activeSelectedX == point.x {
            clearSelection()
        } else {
            applySelection(point)
            dispatchTriggers(for: point)
        }
    }

    private func applySelection(_ point: MarkdownChartPoint) {
        guard data.isInteractive else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            selectedX = point.x

            if let varName = data.selectionVariable?.trimmingCharacters(in: CharacterSet(charactersIn: "@")) {
                valuesById.wrappedValue[varName] = .string(point.x)
            }
            valuesById.wrappedValue["selectedKey"] = .string(point.x)
            valuesById.wrappedValue["selectedItem"] = .string(point.x)
            valuesById.wrappedValue["selectedValue"] = .number(point.y)
            valuesById.wrappedValue["selectedTotal"] = .number(point.total)
            let fraction = point.total > 0 ? max(0.0, min(1.0, point.y / point.total)) : 0.0
            valuesById.wrappedValue["selectedFraction"] = .number(fraction)
            valuesById.wrappedValue["selectedPercent"] = .number(Double(Int((fraction * 100).rounded())))
        }
    }

    private func clearSelection() {
        guard data.isInteractive else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            selectedX = nil
            // Removed, not set to "": interpolation falls back to showing a variable's own key
            // name only when it's entirely undeclared, so an empty-string value would otherwise
            // still render as the literal "selectedX" placeholder text inside any `if:`-guarded
            // card that hasn't yet collapsed for this frame. activeSelectedX already treats
            // "absent" and "" identically, so removal doesn't change selection-read behavior.
            if let varName = data.selectionVariable?.trimmingCharacters(in: CharacterSet(charactersIn: "@")) {
                valuesById.wrappedValue.removeValue(forKey: varName)
            }
            valuesById.wrappedValue.removeValue(forKey: "selectedKey")
            valuesById.wrappedValue.removeValue(forKey: "selectedItem")
            valuesById.wrappedValue.removeValue(forKey: "selectedValue")
            valuesById.wrappedValue.removeValue(forKey: "selectedTotal")
            valuesById.wrappedValue.removeValue(forKey: "selectedFraction")
            valuesById.wrappedValue.removeValue(forKey: "selectedPercent")
        }
    }

    private func dispatchTriggers(for point: MarkdownChartPoint) {
        guard !data.triggers.isEmpty else { return }
        for triggerStr in data.triggers {
            let parsedTriggers = ActionHandler.parseTriggers(triggerStr)
            for trigger in parsedTriggers {
                Task { @MainActor in
                    _ = await markdownAction?(trigger)
                }
            }
        }
    }

    /// The tooltip placement in effect for this chart: the host's override if one is set,
    /// otherwise a default suited to this chart's own shape.
    private var effectiveTooltipPlacement: MarkdownChartTooltipPlacement {
        if let override = tooltipPlacementOverride { return override }
        switch data.type {
        case .bar, .horizontalBar: return .bottom
        case .pie: return .center
        case .line, .area: return .top
        case .point: return .topTrailing
        case .progress: return .hidden
        }
    }

    private var tooltipUsesOverlay: Bool {
        switch effectiveTooltipPlacement {
        case .top, .topTrailing, .center: return true
        case .bottom, .hidden: return false
        }
    }

    private var tooltipOverlayAlignment: Alignment {
        switch effectiveTooltipPlacement {
        case .top: return .top
        case .topTrailing: return .topTrailing
        case .center: return .center
        case .bottom, .hidden: return .topTrailing // unused: overlay content is empty in these cases
        }
    }

    public var body: some View {
        Group {
            if data.type == .pie {
                VStack(alignment: .leading, spacing: 8) {
                    pieChart
                        .frame(height: effectiveHeight)
                    if effectiveTooltipPlacement == .bottom {
                        pieBelowTooltip
                    }
                }
            } else if data.type == .progress {
                progressChart
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    standardChart
                        .frame(height: effectiveHeight)
                    if effectiveTooltipPlacement == .bottom {
                        standardBelowTooltip
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Standard Multi-Series Charts

    @ViewBuilder
    private var standardChart: some View {
        let firstSeriesPoints = data.series.first?.points ?? []
        let resolvedBarWidth: MarkDimension = markStyle.barWidthRatio.map { .ratio($0) } ?? .automatic
        Chart {
            ForEach(data.series) { series in
                ForEach(series.points) { point in
                    let isSelected = (activeSelectedX == point.x)
                    let isDimmed = (activeSelectedX != nil && !isSelected)
                    let markOpacity = isDimmed ? 0.35 : 1.0

                    switch data.type {
                    case .bar:
                        barContent(point: point, series: series, isHorizontal: false, opacity: markOpacity, width: resolvedBarWidth)
                    case .horizontalBar:
                        barContent(point: point, series: series, isHorizontal: true, opacity: markOpacity, width: resolvedBarWidth)
                    case .line:
                        lineContent(point: point, series: series, opacity: markOpacity)
                    case .area:
                        areaContent(point: point, series: series, opacity: markOpacity)
                    case .point:
                        pointContent(point: point, series: series, opacity: markOpacity)
                    case .pie, .progress:
                        // Handled separately in pieChart / progressChart
                        RectangleMark()
                    }
                }
            }
        }
        .chartLegend(data.series.count > 1 || usesCategoryColoring ? .visible : .hidden)
        .chartForegroundStyleScale(
            domain: usesCategoryColoring ? firstSeriesPoints.map { $0.x } : data.series.map { $0.name },
            range: usesCategoryColoring ? data.sliceColors(palette: colorPalette) : data.seriesColors(palette: colorPalette)
        )
        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: activeSelectedX)
        // Categorical axis labels wrap onto two centered lines instead of the platform default
        // (truncate/overlap) whenever a category is more than one word — e.g. "Paid Social" —
        // so hosts never need to reach for their own `.chartXAxis`/`.chartYAxis` override just to
        // keep multi-word categories legible. Single-word categories render exactly as before.
        // `horizontalBar` swaps axes, so its categories live on the y-axis instead of the x-axis.
        .modifier(CategoricalAxisWrapModifier(isHorizontal: data.type == .horizontalBar))
        // Positioned via `.chartOverlay` (not the plain `.overlay(alignment:)`) so the tooltip
        // aligns to the chart's true plot-area rect (`proxy.plotAreaFrame`) rather than to the
        // full chart view's bounds — which also include any `.chartLegend` reserved below the
        // plot, and would otherwise pull `.center`/`.top` placements off the plot's real center.
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if tooltipUsesOverlay,
                   data.isInteractive,
                   let selected = activeSelectedX,
                   !standardTooltipEntries(for: selected).isEmpty {
                    let seriesCount = data.series.count
                    let firstMatched = firstSeriesPoints.first(where: { $0.x == selected })
                    let plotFrame = geometry[proxy.plotAreaFrame]
                    MarkdownChartTooltipView(
                        title: selected,
                        entries: standardTooltipEntries(for: selected),
                        detail: (seriesCount == 1 && (firstMatched?.total ?? 100.0) != 100.0 && (firstMatched?.total ?? 0) > 0)
                            ? "of \(Int(firstMatched!.total))"
                            : nil
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    .padding(6)
                    .allowsHitTesting(false)
                    .frame(width: plotFrame.width, height: plotFrame.height, alignment: tooltipOverlayAlignment)
                    .position(x: plotFrame.midX, y: plotFrame.midY)
                }
            }
        }
        .chartOverlay { proxy in
            if data.isInteractive {
                GeometryReader { geometry in
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            SpatialTapGesture()
                                .onEnded { value in
                                    handleStandardChartTap(at: value.location, in: geometry, proxy: proxy)
                                }
                        )
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityValue(activeSelectedX != nil ? "Selected: \(activeSelectedX!)" : "")
        .modifier(
            MarkdownChartAccessibilityActionsModifier(
                points: data.series.first?.points ?? [],
                isInteractive: data.isInteractive,
                onSelect: { pt in
                    handleSelection(for: pt)
                }
            )
        )
    }

    // Each `standardChart` mark type is extracted into its own small @ChartContentBuilder
    // function. Inlining all of these directly in the switch inside the double ForEach used to
    // type-check as one giant expression; once per-branch modifiers (.width/.lineStyle/
    // .symbolSize driven by `markStyle`) were added, the combined expression became too complex
    // for the compiler to type-check in reasonable time. Isolating each branch keeps every
    // individual expression small regardless of how many mark-styling knobs it grows.
    @ChartContentBuilder
    private func barContent(
        point: MarkdownChartPoint,
        series: MarkdownChartSeries,
        isHorizontal: Bool,
        opacity: Double,
        width: MarkDimension
    ) -> some ChartContent {
        if isHorizontal {
            // Axes are swapped for a horizontal bar chart (x = value, y = category), so the
            // "thickness" dimension users configure via `width` maps to the mark's `height`.
            if data.series.count > 1 {
                BarMark(
                    x: .value("Value", point.y),
                    y: .value(data.xLabel, point.x),
                    height: width
                )
                .position(by: .value("Series", series.name))
                .foregroundStyle(by: colorGroupKey(point: point, series: series))
                .opacity(opacity)
            } else if usesCategoryColoring {
                BarMark(
                    x: .value("Value", point.y),
                    y: .value(data.xLabel, point.x),
                    height: width
                )
                .foregroundStyle(by: colorGroupKey(point: point, series: series))
                .opacity(opacity)
            } else {
                BarMark(
                    x: .value("Value", point.y),
                    y: .value(data.xLabel, point.x),
                    height: width
                )
                .foregroundStyle(colorPalette.color(for: .accent))
                .opacity(opacity)
            }
        } else {
            if data.series.count > 1 {
                BarMark(
                    x: .value(data.xLabel, point.x),
                    y: .value("Value", point.y),
                    width: width
                )
                .position(by: .value("Series", series.name))
                .foregroundStyle(by: colorGroupKey(point: point, series: series))
                .opacity(opacity)
            } else if usesCategoryColoring {
                BarMark(
                    x: .value(data.xLabel, point.x),
                    y: .value("Value", point.y),
                    width: width
                )
                .foregroundStyle(by: colorGroupKey(point: point, series: series))
                .opacity(opacity)
            } else {
                BarMark(
                    x: .value(data.xLabel, point.x),
                    y: .value("Value", point.y),
                    width: width
                )
                .foregroundStyle(colorPalette.color(for: .accent))
                .opacity(opacity)
            }
        }
    }

    @ChartContentBuilder
    private func lineContent(point: MarkdownChartPoint, series: MarkdownChartSeries, opacity: Double) -> some ChartContent {
        LineMark(
            x: .value(data.xLabel, point.x),
            y: .value("Value", point.y)
        )
        .lineStyle(StrokeStyle(lineWidth: markStyle.lineWidth))
        .foregroundStyle(by: colorGroupKey(point: point, series: series))
        .interpolationMethod(.monotone)
        .opacity(opacity)

        PointMark(
            x: .value(data.xLabel, point.x),
            y: .value("Value", point.y)
        )
        .symbolSize(markStyle.pointSize)
        .foregroundStyle(by: colorGroupKey(point: point, series: series))
        .opacity(opacity)
    }

    @ChartContentBuilder
    private func areaContent(point: MarkdownChartPoint, series: MarkdownChartSeries, opacity: Double) -> some ChartContent {
        AreaMark(
            x: .value(data.xLabel, point.x),
            y: .value("Value", point.y)
        )
        .foregroundStyle(by: colorGroupKey(point: point, series: series))
        .opacity((data.series.count > 1 ? 0.6 : 0.4) * opacity)

        LineMark(
            x: .value(data.xLabel, point.x),
            y: .value("Value", point.y)
        )
        .lineStyle(StrokeStyle(lineWidth: markStyle.lineWidth))
        .foregroundStyle(by: colorGroupKey(point: point, series: series))
        .opacity(opacity)
    }

    @ChartContentBuilder
    private func pointContent(point: MarkdownChartPoint, series: MarkdownChartSeries, opacity: Double) -> some ChartContent {
        PointMark(
            x: .value(data.xLabel, point.x),
            y: .value("Value", point.y)
        )
        .symbolSize(markStyle.pointSize)
        .foregroundStyle(by: colorGroupKey(point: point, series: series))
        .opacity(opacity)
    }

    /// The `.bottom`-placement counterpart to the standard chart's overlay tooltip: same content,
    /// rendered as a normal view beneath the chart instead of floating over the plot area.
    @ViewBuilder
    private var standardBelowTooltip: some View {
        let firstSeriesPoints = data.series.first?.points ?? []
        if data.isInteractive,
           let selected = activeSelectedX,
           !standardTooltipEntries(for: selected).isEmpty {
            let seriesCount = data.series.count
            let firstMatched = firstSeriesPoints.first(where: { $0.x == selected })
            MarkdownChartTooltipView(
                title: selected,
                entries: standardTooltipEntries(for: selected),
                detail: (seriesCount == 1 && (firstMatched?.total ?? 100.0) != 100.0 && (firstMatched?.total ?? 0) > 0)
                    ? "of \(Int(firstMatched!.total))"
                    : nil
            )
            .transition(.opacity.combined(with: .move(edge: .top)))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Builds one tooltip entry per series that has a point at the selected category,
    /// so multi-series charts surface every series' value instead of only the first series'.
    private func standardTooltipEntries(for selectedX: String) -> [MarkdownChartTooltipView.Entry] {
        let colors = data.seriesColors(palette: colorPalette)
        let showColorDots = data.series.count > 1
        return data.series.enumerated().compactMap { idx, series -> MarkdownChartTooltipView.Entry? in
            guard let point = series.points.first(where: { $0.x == selectedX }) else { return nil }
            let valueStr = point.y.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(point.y))" : String(format: "%.1f", point.y)
            let color = colors.indices.contains(idx) ? colors[idx] : nil
            return MarkdownChartTooltipView.Entry(
                name: series.name,
                value: valueStr,
                color: showColorDots ? color : nil
            )
        }
    }

    private func handleStandardChartTap(at location: CGPoint, in geometry: GeometryProxy, proxy: ChartProxy) {
        let plotOrigin = geometry[proxy.plotAreaFrame].origin
        let plotLocation = CGPoint(x: location.x - plotOrigin.x, y: location.y - plotOrigin.y)
        let resolvedPoint: MarkdownChartPoint?
        if data.type == .horizontalBar {
            if let yVal: String = proxy.value(atY: plotLocation.y) {
                resolvedPoint = data.series.flatMap({ $0.points }).first(where: { $0.x == yVal })
            } else {
                resolvedPoint = nil
            }
        } else {
            if let xVal: String = proxy.value(atX: plotLocation.x) {
                resolvedPoint = data.series.flatMap({ $0.points }).first(where: { $0.x == xVal })
            } else {
                resolvedPoint = nil
            }
        }
        guard let pt = resolvedPoint else { return }
        handleSelection(for: pt)
    }

    // MARK: - Pie / Donut Chart with iOS 16 Fallback

    @ViewBuilder
    private var pieChart: some View {
        let points = data.series.first?.points ?? []
        Group {
            if #available(iOS 17.0, macOS 14.0, *) {
                let totalValue = points.reduce(0.0) { $0 + $1.y }
                // A slice's rendered arc length is proportional to its share of `totalValue`;
                // below about 3° the wedge is sub-pixel at any donut radius and simply doesn't
                // draw, regardless of inset/corner radius. Boost the *rendered* angle for such
                // slices to a minimum visible width (the real `point.y` still drives tooltips,
                // legend values, and accessibility) so categories like a 0.02% "Other" don't
                // silently disappear from the chart.
                let minVisibleDegrees = 3.0
                let minVisibleValue = totalValue * (minVisibleDegrees / 360.0)
                Chart {
                    ForEach(points) { point in
                        let isSelected = (activeSelectedX == point.x)
                        let isDimmed = (activeSelectedX != nil && !isSelected)
                        let displayValue = point.y > 0 ? max(point.y, minVisibleValue) : point.y
                        let isBoosted = displayValue != point.y
                        SectorMark(
                            angle: .value("Value", displayValue),
                            innerRadius: .ratio(isSelected ? 0.50 : 0.55),
                            outerRadius: .ratio(isSelected ? 1.05 : 1.0),
                            angularInset: isBoosted ? 0 : (isSelected ? 2.5 : 1.5)
                        )
                        .cornerRadius(isBoosted ? 0 : (isSelected ? 6 : 4))
                        .foregroundStyle(by: .value(data.xLabel, point.x))
                        .opacity(isDimmed ? 0.35 : 1.0)
                    }
                }
                .chartLegend(.visible)
                .chartForegroundStyleScale(
                    domain: points.map { $0.x },
                    range: data.sliceColors(palette: colorPalette)
                )
                .animation(.spring(response: 0.28, dampingFraction: 0.8), value: activeSelectedX)
                // See the identical note in `standardChart`: `.chartOverlay` + `proxy.plotAreaFrame`
                // is used instead of a plain `.overlay(alignment:)` so `.center` lands on the true
                // center of the donut's plot area, not the full chart view (which also reserves
                // space below the donut for `.chartLegend(.visible)` and would otherwise pull the
                // "centered" tooltip down toward the legend).
                .chartOverlay { proxy in
                    GeometryReader { geometry in
                        if tooltipUsesOverlay,
                           data.isInteractive,
                           let selected = activeSelectedX,
                           let matchedPoint = points.first(where: { $0.x == selected }) {
                            let plotFrame = geometry[proxy.plotAreaFrame]
                            // No card chrome when centered in the donut hole: a bordered/shadowed
                            // box crammed into that small blank circle reads as clutter, whereas
                            // plain text centered in the hole reads the way native ring/donut
                            // labels (e.g. Health, Fitness) do. Other placements (a host override
                            // to `.top`/`.topTrailing`) still float over the colored slices, where
                            // the card's contrast is worth keeping.
                            MarkdownChartTooltipView(
                                title: matchedPoint.x,
                                value: matchedPoint.y.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(matchedPoint.y))" : String(format: "%.1f", matchedPoint.y),
                                detail: matchedPoint.total != 100.0 && matchedPoint.total > 0 ? "of \(Int(matchedPoint.total))" : nil,
                                showsCard: effectiveTooltipPlacement != .center
                            )
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            .padding(6)
                            .allowsHitTesting(false)
                            .frame(width: plotFrame.width, height: plotFrame.height, alignment: tooltipOverlayAlignment)
                            .position(x: plotFrame.midX, y: plotFrame.midY)
                        }
                    }
                }
                .chartOverlay { proxy in
                    if data.isInteractive {
                        GeometryReader { geometry in
                            Rectangle()
                                .fill(Color.clear)
                                .contentShape(Rectangle())
                                .gesture(
                                    SpatialTapGesture()
                                        .onEnded { value in
                                            handlePieTap(at: value.location, in: geometry, proxy: proxy, points: points)
                                        }
                                )
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityValue(activeSelectedX != nil ? "Selected: \(activeSelectedX!)" : "")
                .modifier(
                    MarkdownChartAccessibilityActionsModifier(
                        points: points,
                        isInteractive: data.isInteractive,
                        onSelect: { pt in
                            handleSelection(for: pt)
                        }
                    )
                )
            } else {
                Chart {
                    ForEach(points) { point in
                        let isDimmed = (activeSelectedX != nil && activeSelectedX != point.x)
                        BarMark(
                            x: .value("Share", point.y),
                            stacking: .normalized
                        )
                        .foregroundStyle(by: .value(data.xLabel, point.x))
                        .opacity(isDimmed ? 0.35 : 1.0)
                    }
                }
                .chartLegend(.visible)
                .chartForegroundStyleScale(
                    domain: points.map { $0.x },
                    range: data.sliceColors(palette: colorPalette)
                )
                .animation(.spring(response: 0.28, dampingFraction: 0.8), value: activeSelectedX)
                .chartOverlay { proxy in
                    if data.isInteractive {
                        GeometryReader { geometry in
                            Rectangle()
                                .fill(Color.clear)
                                .contentShape(Rectangle())
                                .gesture(
                                    SpatialTapGesture()
                                        .onEnded { value in
                                            let plotOrigin = geometry[proxy.plotAreaFrame].origin
                                            let plotX = value.location.x - plotOrigin.x
                                            if let xVal: String = proxy.value(atX: plotX),
                                               let pt = points.first(where: { $0.x == xVal }) {
                                                handleSelection(for: pt)
                                            }
                                        }
                                )
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityValue(activeSelectedX != nil ? "Selected: \(activeSelectedX!)" : "")
                .modifier(
                    MarkdownChartAccessibilityActionsModifier(
                        points: points,
                        isInteractive: data.isInteractive,
                        onSelect: { pt in
                            handleSelection(for: pt)
                        }
                    )
                )
            }
        }
    }

    /// The `.bottom`-placement counterpart to the pie chart's overlay tooltip (iOS 17+ sector path only).
    @ViewBuilder
    private var pieBelowTooltip: some View {
        let points = data.series.first?.points ?? []
        if data.isInteractive,
           let selected = activeSelectedX,
           let matchedPoint = points.first(where: { $0.x == selected }) {
            MarkdownChartTooltipView(
                title: matchedPoint.x,
                value: matchedPoint.y.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(matchedPoint.y))" : String(format: "%.1f", matchedPoint.y),
                detail: matchedPoint.total != 100.0 && matchedPoint.total > 0 ? "of \(Int(matchedPoint.total))" : nil
            )
            .transition(.opacity.combined(with: .move(edge: .top)))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func handlePieTap(
        at location: CGPoint,
        in geometry: GeometryProxy,
        proxy: ChartProxy,
        points: [MarkdownChartPoint]
    ) {
        guard !points.isEmpty else { return }
        let plotRect: CGRect
        if #available(iOS 17.0, macOS 14.0, *), let plotFrame = proxy.plotFrame {
            plotRect = geometry[plotFrame]
        } else {
            plotRect = geometry.frame(in: .local)
        }
        let center = CGPoint(x: plotRect.midX, y: plotRect.midY)
        let dx = location.x - center.x
        let dy = location.y - center.y
        let dist = hypot(dx, dy)
        let maxRadius = min(plotRect.width, plotRect.height) / 2
        // Allow touch slightly outside the bounds for ease of interaction
        guard dist <= maxRadius * 1.35 else { return }

        // In Swift Charts SectorMark, 0 angle starts at 12 o'clock (-pi/2) and sweeps clockwise
        var angle = atan2(dy, dx) + .pi / 2
        if angle < 0 {
            angle += 2 * .pi
        }
        let fraction = angle / (2 * .pi)
        let total = points.reduce(0.0) { $0 + $1.y }
        guard total > 0 else { return }
        let target = fraction * total

        var targetPoint: MarkdownChartPoint? = nil
        var accumulated = 0.0
        for pt in points {
            accumulated += pt.y
            if target <= accumulated {
                targetPoint = pt
                break
            }
        }
        let pt = targetPoint ?? points.last!
        handleSelection(for: pt)
    }

    // MARK: - Progress Bar Chart with Overlapping 100% Background Track

    @ViewBuilder
    private var progressChart: some View {
        let points = data.series.first?.points ?? []
        let colors = data.sliceColors(palette: colorPalette)
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(points.enumerated()), id: \.element.id) { index, point in
                let total = point.total > 0 ? point.total : 100.0
                let fraction = max(0.0, min(1.0, point.y / total))
                let percentInt = Int((fraction * 100).rounded())
                let barColor = colors.indices.contains(index) ? colors[index] : colorPalette.color(for: .accent)
                let accessibilityValue = point.total != 100.0 && point.total > 0
                    ? "\(Int(point.y)) of \(Int(point.total)), \(percentInt) percent"
                    : "\(percentInt) percent"

                let isSelected = (activeSelectedX == point.x)
                let isDimmed = (activeSelectedX != nil && !isSelected)

                let configuration = MarkdownProgressItemConfiguration(
                    point: point,
                    index: index,
                    total: total,
                    fraction: fraction,
                    percentInt: percentInt,
                    barColor: barColor,
                    accessibilityValue: accessibilityValue,
                    isSelected: isSelected,
                    isDimmed: isDimmed,
                    isInteractive: data.isInteractive,
                    onSelect: { [point] in
                        handleSelection(for: point)
                    }
                )

                MarkdownProgressItemStyleView(configuration: configuration)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Accessibility Helper Modifier

private struct MarkdownChartAccessibilityActionsModifier: ViewModifier {
    let points: [MarkdownChartPoint]
    let isInteractive: Bool
    let onSelect: @MainActor (MarkdownChartPoint) -> Void

    func body(content: Content) -> some View {
        if isInteractive && !points.isEmpty {
            points.reduce(AnyView(content)) { currentView, pt in
                AnyView(
                    currentView.accessibilityAction(named: "Select \(pt.x)") {
                        onSelect(pt)
                    }
                )
            }
        } else {
            content
        }
    }
}

// MARK: - Categorical Axis Label Wrapping

/// Applies `.chartXAxis` (or `.chartYAxis`, for `horizontalBar`'s swapped axes) with a custom
/// `AxisValueLabel` that wraps multi-word String categories onto two centered lines.
private struct CategoricalAxisWrapModifier: ViewModifier {
    let isHorizontal: Bool

    func body(content: Content) -> some View {
        if isHorizontal {
            content.chartYAxis { categoryAxisMarks }
        } else {
            content.chartXAxis { categoryAxisMarks }
        }
    }

    private var categoryAxisMarks: some AxisContent {
        AxisMarks { value in
            AxisGridLine()
            AxisTick()
            if let category = value.as(String.self) {
                AxisValueLabel {
                    MarkdownChartAxisLabel(text: category)
                }
            }
        }
    }
}

/// Renders a categorical axis label, splitting it onto two centered lines at its midpoint word
/// boundary when it has more than one word (e.g. "Paid Social" → "Paid" / "Social"). Single-word
/// categories render exactly as the platform default would.
private struct MarkdownChartAxisLabel: View {
    let text: String

    var body: some View {
        let words = text.split(separator: " ")
        if words.count > 1 {
            let mid = (words.count + 1) / 2
            VStack(spacing: 0) {
                Text(words[..<mid].joined(separator: " "))
                Text(words[mid...].joined(separator: " "))
            }
            .multilineTextAlignment(.center)
        } else {
            Text(text)
        }
    }
}
