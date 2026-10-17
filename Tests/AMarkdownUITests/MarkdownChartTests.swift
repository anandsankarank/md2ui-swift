//
//  MarkdownChartTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/20/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownChart Tests")
@MainActor
struct MarkdownChartTests {

    // MARK: - Clean Number Extraction Tests

    @Test func testCleanNumberParser() {
        // Plain numbers
        #expect(MarkdownChartParser.cleanNumber("42") == 42.0)
        #expect(MarkdownChartParser.cleanNumber("3.1415") == 3.1415)
        #expect(MarkdownChartParser.cleanNumber("  100  ") == 100.0)

        // Currency symbols
        #expect(MarkdownChartParser.cleanNumber("$45,000") == 45000.0)
        #expect(MarkdownChartParser.cleanNumber("€120.50") == 120.50)
        #expect(MarkdownChartParser.cleanNumber("£99") == 99.0)
        #expect(MarkdownChartParser.cleanNumber("¥1,500,000") == 1500000.0)

        // Percentages
        #expect(MarkdownChartParser.cleanNumber("45%") == 45.0)
        #expect(MarkdownChartParser.cleanNumber("12.5%") == 12.5)

        // Multipliers (k, M, B)
        #expect(MarkdownChartParser.cleanNumber("1.2k") == 1200.0)
        #expect(MarkdownChartParser.cleanNumber("3.5M") == 3500000.0)
        #expect(MarkdownChartParser.cleanNumber("2B") == 2000000000.0)

        // Negative values
        #expect(MarkdownChartParser.cleanNumber("-18.4") == -18.4)
        #expect(MarkdownChartParser.cleanNumber("(50)") == -50.0)
        #expect(MarkdownChartParser.cleanNumber("-$1.5k") == -1500.0)

        // Non-numeric strings
        #expect(MarkdownChartParser.cleanNumber("N/A") == nil)
        #expect(MarkdownChartParser.cleanNumber("") == nil)
        #expect(MarkdownChartParser.cleanNumber("---") == nil)
    }

    // MARK: - Table to Chart Data Builder Tests

    @Test func testBuildChartDataSingleSeries() {
        let headers = [AttributedString("Month"), AttributedString("Revenue")]
        let rows = [
            [AttributedString("Jan"), AttributedString("$10,000")],
            [AttributedString("Feb"), AttributedString("$15,000")],
            [AttributedString("Mar"), AttributedString("$20,000")]
        ]
        let alignments: [TextAlignment] = [.leading, .trailing]

        let data = MarkdownChartParser.buildChartData(
            type: .bar,
            headers: headers,
            rows: rows,
            alignments: alignments
        )

        #expect(data != nil)
        guard let data else { return }
        #expect(data.type == .bar)
        #expect(data.xLabel == "Month")
        #expect(data.series.count == 1)
        #expect(data.series[0].name == "Revenue")
        #expect(data.series[0].points.count == 3)
        #expect(data.series[0].points[0].x == "Jan")
        #expect(data.series[0].points[0].y == 10000.0)
        #expect(data.series[0].points[1].x == "Feb")
        #expect(data.series[0].points[1].y == 15000.0)
        #expect(data.series[0].points[2].x == "Mar")
        #expect(data.series[0].points[2].y == 20000.0)
    }

    @Test func testBuildChartDataMultiSeries() {
        let headers = [
            AttributedString("Quarter"),
            AttributedString("2025"),
            AttributedString("2026")
        ]
        let rows = [
            [AttributedString("Q1"), AttributedString("1.2k"), AttributedString("1.8k")],
            [AttributedString("Q2"), AttributedString("2.4k"), AttributedString("3.1k")]
        ]
        let alignments: [TextAlignment] = [.leading, .trailing, .trailing]

        let data = MarkdownChartParser.buildChartData(
            type: .line,
            headers: headers,
            rows: rows,
            alignments: alignments
        )

        #expect(data != nil)
        guard let data else { return }
        #expect(data.type == .line)
        #expect(data.series.count == 2)
        #expect(data.series[0].name == "2025")
        #expect(data.series[0].points[0].y == 1200.0)
        #expect(data.series[0].points[1].y == 2400.0)
        #expect(data.series[1].name == "2026")
        #expect(data.series[1].points[0].y == 1800.0)
        #expect(data.series[1].points[1].y == 3100.0)
    }

    @Test func testBuildChartDataEmptyReturnsNil() {
        let emptyHeaders: [AttributedString] = []
        let emptyRows: [[AttributedString]] = []
        #expect(MarkdownChartParser.buildChartData(type: .bar, headers: emptyHeaders, rows: emptyRows, alignments: []) == nil)

        // Non-numeric table returns nil
        let headers = [AttributedString("Name"), AttributedString("Role")]
        let rows = [[AttributedString("Alice"), AttributedString("Engineer")]]
        #expect(MarkdownChartParser.buildChartData(type: .bar, headers: headers, rows: rows, alignments: [.leading, .leading]) == nil)
    }

    // MARK: - Style Archetypes and Metadata Tests

    @Test func testChartArchetypeStyles() {
        #expect(MarkdownGroup.Style.style(for: "chart") == .chart)
        #expect(MarkdownGroup.Style.style(for: "barChart") == .barChart)
        #expect(MarkdownGroup.Style.style(for: "horizontalBarChart") == .horizontalBarChart)
        #expect(MarkdownGroup.Style.style(for: "lineChart") == .lineChart)
        #expect(MarkdownGroup.Style.style(for: "areaChart") == .areaChart)
        #expect(MarkdownGroup.Style.style(for: "pointChart") == .pointChart)
        #expect(MarkdownGroup.Style.style(for: "scatterChart") == .pointChart)
        #expect(MarkdownGroup.Style.style(for: "pieChart") == .pieChart)
        #expect(MarkdownGroup.Style.style(for: "donutChart") == .pieChart)

        #expect(MarkdownGroup.Style.chart.isChart)
        #expect(MarkdownGroup.Style.barChart.isChart)
        #expect(MarkdownGroup.Style.horizontalBarChart.isChart)
        #expect(MarkdownGroup.Style.lineChart.isChart)
        #expect(MarkdownGroup.Style.areaChart.isChart)
        #expect(MarkdownGroup.Style.pointChart.isChart)
        #expect(MarkdownGroup.Style.pieChart.isChart)
        #expect(!MarkdownGroup.Style.card.isChart)

        #expect(MarkdownGroup.Style.chart.chartType == .bar)
        #expect(MarkdownGroup.Style.barChart.chartType == .bar)
        #expect(MarkdownGroup.Style.horizontalBarChart.chartType == .horizontalBar)
        #expect(MarkdownGroup.Style.lineChart.chartType == .line)
        #expect(MarkdownGroup.Style.areaChart.chartType == .area)
        #expect(MarkdownGroup.Style.pointChart.chartType == .point)
        #expect(MarkdownGroup.Style.pieChart.chartType == .pie)
    }

    @Test func testMarkdownBlockTypeChartMappings() {
        let chartData = MarkdownChartData(type: .bar)
        let blockType = MarkdownBlockType.chart(chartData)
        #expect(blockType.kind == .chart)
        #expect(blockType.styleName == "bar")
        #expect(blockType.styleTarget == .barChart)

        let lineData = MarkdownChartData(type: .line)
        #expect(MarkdownBlockType.chart(lineData).styleTarget == .lineChart)

        let pieData = MarkdownChartData(type: .pie)
        #expect(MarkdownBlockType.chart(pieData).styleTarget == .pieChart)

        let areaData = MarkdownChartData(type: .area)
        #expect(MarkdownBlockType.chart(areaData).styleTarget == .areaChart)

        let hBarData = MarkdownChartData(type: .horizontalBar)
        #expect(MarkdownBlockType.chart(hBarData).styleTarget == .horizontalBarChart)

        let pointData = MarkdownChartData(type: .point)
        #expect(MarkdownBlockType.chart(pointData).styleTarget == .pointChart)
    }

    // MARK: - End-to-End Parsing and Rendering Tests

    @Test func testParseAndRenderBarChart() {
        let markdown = """
        ::: barChart
        ### Revenue Overview
        Quarterly figures for 2026.

        | Quarter | Revenue |
        | :--- | ---: |
        | Q1 | $120,000 |
        | Q2 | $150,000 |
        | Q3 | $180,000 |
        | Q4 | $210,000 |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 400)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        let image = renderer.nsImage
        #else
        let image = renderer.uiImage
        #endif
        #expect(image != nil)
    }

    @Test func testParseAndRenderLineChart() {
        let markdown = """
        ::: lineChart
        ### Monthly Temperature
        | Month | 2025 | 2026 |
        | :--- | ---: | ---: |
        | Jan | 32 | 35 |
        | Feb | 36 | 40 |
        | Mar | 48 | 52 |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 400)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        let image = renderer.nsImage
        #else
        let image = renderer.uiImage
        #endif
        #expect(image != nil)
    }

    @Test func testParseAndRenderPieChart() {
        let markdown = """
        ::: pieChart
        ### Market Share
        | Category | Share |
        | :--- | ---: |
        | Mobile | 55% |
        | Desktop | 35% |
        | Tablet | 10% |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 400)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        let image = renderer.nsImage
        #else
        let image = renderer.uiImage
        #endif
        #expect(image != nil)
    }

    @Test func testCustomBlockStyleOverride() {
        var customBlockEvaluated = false

        let markdown = """
        ::: chart
        | X | Y |
        | A | 10 |
        | B | 20 |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .markdownBlockStyle(.chart) { config in
                customBlockEvaluated = true
                return AnyView(config.content)
            }
            .frame(width: 400, height: 400)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif

        #expect(customBlockEvaluated)
    }

    @Test func testBarChartBetween2025And2026SameColor() {
        let headers = [AttributedString("Quarter"), AttributedString("2025"), AttributedString("2026")]
        let rows = [
            [AttributedString("Q1"), AttributedString("120k"), AttributedString("165k")],
            [AttributedString("Q2"), AttributedString("145k"), AttributedString("190k")]
        ]
        let data = MarkdownChartParser.buildChartData(
            type: .bar,
            colorMode: .sameColor,
            headers: headers,
            rows: rows,
            alignments: [.leading, .trailing, .trailing]
        )

        #expect(data != nil)
        guard let data else { return }
        #expect(data.colorMode == .sameColor)
        #expect(data.series.count == 2)
        #expect(data.series[0].name == "2025")
        #expect(data.series[1].name == "2026")

        let palette = MarkdownColorPalette()
        let colors = data.seriesColors(palette: palette)
        #expect(colors.count == 2)
        // Both 2025 and 2026 series share the exact same accent color
        #expect(colors[0] == palette.color(for: .accent))
        #expect(colors[1] == palette.color(for: .accent))

        let markdown = """
        ::: barChart {same-color}
        ### Revenue Comparison (2025 vs 2026)
        | Quarter | 2025 | 2026 |
        | :--- | ---: | ---: |
        | Q1 | $120k | $165k |
        | Q2 | $145k | $190k |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 400)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testBarChartBetween2025And2026Monochrome() {
        let headers = [AttributedString("Quarter"), AttributedString("2025"), AttributedString("2026")]
        let rows = [
            [AttributedString("Q1"), AttributedString("120k"), AttributedString("165k")],
            [AttributedString("Q2"), AttributedString("145k"), AttributedString("190k")]
        ]
        let data = MarkdownChartParser.buildChartData(
            type: .bar,
            colorMode: .monochrome,
            headers: headers,
            rows: rows,
            alignments: [.leading, .trailing, .trailing]
        )

        #expect(data != nil)
        guard let data else { return }
        #expect(data.colorMode == .monochrome)

        let palette = MarkdownColorPalette()
        let colors = data.seriesColors(palette: palette)
        #expect(colors.count == 2)
        // Monochromatic tints of the same accent color
        #expect(colors[0] == palette.color(for: .accent).opacity(0.4))
        #expect(colors[1] == palette.color(for: .accent).opacity(1.0))

        let markdown = """
        ::: barChart {monochrome}
        ### Revenue Comparison (2025 vs 2026)
        | Quarter | 2025 | 2026 |
        | :--- | ---: | ---: |
        | Q1 | $120k | $165k |
        | Q2 | $145k | $190k |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 400)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - Progress Chart Tests

    @Test func testProgressChartDataTwoColumnPercentage() {
        let headers = [AttributedString("Task"), AttributedString("Progress")]
        let rows = [
            [AttributedString("Frontend"), AttributedString("85%")],
            [AttributedString("Backend"), AttributedString("0.90")],
            [AttributedString("Testing"), AttributedString("75")]
        ]
        let data = MarkdownChartParser.buildChartData(
            type: .progress,
            headers: headers,
            rows: rows,
            alignments: [.leading, .trailing]
        )

        #expect(data != nil)
        guard let data else { return }
        #expect(data.type == .progress)
        #expect(data.series.count == 1)
        #expect(data.series[0].points.count == 3)

        let p1 = data.series[0].points[0]
        #expect(p1.x == "Frontend")
        #expect(p1.y == 85.0)
        #expect(p1.total == 100.0)

        let p2 = data.series[0].points[1]
        #expect(p2.x == "Backend")
        #expect(p2.y == 90.0)
        #expect(p2.total == 100.0)

        let p3 = data.series[0].points[2]
        #expect(p3.x == "Testing")
        #expect(p3.y == 75.0)
        #expect(p3.total == 100.0)
    }

    @Test func testProgressChartDataThreeColumnTotal() {
        let headers = [AttributedString("Resource"), AttributedString("Used"), AttributedString("Capacity")]
        let rows = [
            [AttributedString("Storage"), AttributedString("75"), AttributedString("100")],
            [AttributedString("Memory"), AttributedString("1.5"), AttributedString("2.0")]
        ]
        let data = MarkdownChartParser.buildChartData(
            type: .progress,
            headers: headers,
            rows: rows,
            alignments: [.leading, .trailing, .trailing]
        )

        #expect(data != nil)
        guard let data else { return }
        #expect(data.type == .progress)
        #expect(data.series.count == 1)
        #expect(data.series[0].points.count == 2)

        let p1 = data.series[0].points[0]
        #expect(p1.x == "Storage")
        #expect(p1.y == 75.0)
        #expect(p1.total == 100.0)

        let p2 = data.series[0].points[1]
        #expect(p2.x == "Memory")
        #expect(p2.y == 1.5)
        #expect(p2.total == 2.0)
    }

    @Test func testProgressChartRendering() {
        let markdown = """
        ::: progressChart
        ### Sprint 42 Velocity
        | Milestone | Progress |
        | :--- | ---: |
        | Design Architecture | 100% |
        | Core Engine | 85% |
        | Integration Tests | 60% |
        | User Documentation | 30% |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 400)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testProgressChartSameColor() {
        let markdown = """
        ::: progress {same-color}
        ### Sprint Status
        | Milestone | Progress |
        | :--- | ---: |
        | Alpha | 100% |
        | Beta | 50% |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 400)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - Architectural Integrity & Diagnostic Tests

    @Test func testArchetypeKeywordsSingleSourceOfTruth() {
        let expectedArchetypes = [
            "card", "positivecard", "negativecard", "neutralcard",
            "hero", "carousel", "grid", "row", "column", "flow", "auto",
            "livecontent", "spacer", "plain", "tableview",
            "chart", "barchart", "horizontalbarchart", "linechart",
            "areachart", "pointchart", "piechart", "progresschart"
        ]

        for keyword in expectedArchetypes {
            #expect(
                MarkdownGroup.Style.isKnownArchetype(keyword),
                "Expected '\(keyword)' to be recognized in MarkdownGroup.Style.archetypeKeywordMap"
            )
            #expect(
                MarkdownGroup.Style.knownArchetypes.contains(keyword),
                "Expected '\(keyword)' to be in MarkdownGroup.Style.knownArchetypes"
            )
            let resolved = MarkdownGroup.Style.style(for: keyword)
            if case .custom = resolved {
                Issue.record("Expected '\(keyword)' to resolve to a built-in archetype, but resolved to .custom")
            }
        }
    }

    @Test func testChartWithoutTableEmitsDiagnostic() {
        let markdown = """
        ::: barChart
        ### Chart Without Data
        This chart group contains descriptive text but no table.
        :::
        """

        let diagnostics = MarkdownSAXParser.lint(markdown)
        let chartWarning = diagnostics.first { $0.message.contains("contains no markdown table") }
        #expect(chartWarning != nil)
        #expect(chartWarning?.severity == .warning)
        #expect(chartWarning?.line == 1)
    }

    @Test func testProgressItemConfigurationAndStyleDelegation() {
        let point = MarkdownChartPoint(x: "Task Alpha", y: 75.0, total: 100.0)
        let config = MarkdownProgressItemConfiguration(
            point: point,
            index: 0,
            total: 100.0,
            fraction: 0.75,
            percentInt: 75,
            barColor: .blue,
            accessibilityValue: "75 percent"
        )

        #expect(config.id == point.id)
        #expect(config.point.x == "Task Alpha")
        #expect(config.fraction == 0.75)
        #expect(config.percentInt == 75)
        #expect(config.barColor == .blue)
        #expect(config.accessibilityValue == "75 percent")

        let styleView = MarkdownProgressItemStyleView(configuration: config, barHeight: 10)
        #expect(styleView.barHeight == 10)
    }

    @Test func testInteractiveChartAttributeParsing() {
        let markdown = """
        ::: barChart selection: @selectedQuarter onSelect: open-panel:detailSheet trigger: event:chartTapped interactive
        ### Quarterly Sales
        | Quarter | Sales |
        | :--- | :--- |
        | Q1 | 45000 |
        | Q2 | 52000 |
        :::
        """

        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        let blocks = accumulator.UIBlocks
        guard let groupBlock = blocks.first(where: {
            if case .group(let grp, _) = $0 { return grp.style.isChart }
            return false
        }), case .group(let grp, _) = groupBlock else {
            Issue.record("Expected chart group to be parsed")
            return
        }

        #expect(grp.attributes["selection"] == "@selectedQuarter")
        #expect(grp.attributes["onSelect"] == "open-panel:detailSheet")
        #expect(grp.attributes["trigger"] == "event:chartTapped")
        #expect(grp.attributes["interactive"] == "true")
    }

    @Test func testChartDataInteractivityFlag() {
        let dataNonInteractive = MarkdownChartData(type: .bar)
        #expect(!dataNonInteractive.isInteractive)

        let dataWithSelection = MarkdownChartData(type: .bar, selectionVariable: "@activeQuarter")
        #expect(dataWithSelection.isInteractive)

        let dataWithTriggers = MarkdownChartData(type: .progress, triggers: ["open-panel:detail"])
        #expect(dataWithTriggers.isInteractive)

        let dataExplicitInteractive = MarkdownChartData(type: .line, isInteractive: true)
        #expect(dataExplicitInteractive.isInteractive)
    }

    @Test func testProgressItemInteractiveAccessibilityAndSelection() {
        let point = MarkdownChartPoint(x: "Performance Pass", y: 30.0, total: 100.0)
        var selectCalled = false
        let config = MarkdownProgressItemConfiguration(
            point: point,
            index: 2,
            total: 100.0,
            fraction: 0.30,
            percentInt: 30,
            barColor: .green,
            accessibilityValue: "30 percent",
            isSelected: true,
            isDimmed: false,
            isInteractive: true,
            onSelect: {
                selectCalled = true
            }
        )

        #expect(config.isSelected)
        #expect(!config.isDimmed)
        #expect(config.isInteractive)

        config.onSelect?()
        #expect(selectCalled)

        let styleView = MarkdownProgressItemStyleView(configuration: config, barHeight: 8)
        #expect(styleView.barHeight == 8)
    }

    @Test func testInteractivePieChartParsingAndRendering() {
        let markdown = """
        ::: pieChart selection: @selectedPlatform interactive
        ### Platform Share
        | Platform | Share |
        | :--- | ---: |
        | iOS | 54% |
        | macOS | 28% |
        | Web | 14% |
        | Other | 4% |
        :::

        ::: card if: @selectedPlatform
        Platform: {{@selectedPlatform}}
        :::
        """

        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        let blocks = accumulator.UIBlocks

        guard let groupBlock = blocks.first(where: {
            if case .group(let grp, _) = $0 { return grp.style.isChart }
            return false
        }), case .group(let grp, _) = groupBlock else {
            Issue.record("Expected pie chart group to be parsed")
            return
        }

        #expect(grp.attributes["selection"] == "@selectedPlatform")
        #expect(grp.attributes["interactive"] == "true")

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 400)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
    }

    // MARK: - Categorical Axis Label Wrapping (Smoke Tests)

    @Test func testBarChartWithMultiWordCategoriesRendersWithoutCrashing() {
        let markdown = """
        ::: barChart
        | Channel | Sessions |
        | :--- | ---: |
        | Organic Search | 42500 |
        | Paid Social | 18200 |
        | Direct | 26800 |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 300)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testHorizontalBarChartWithMultiWordCategoriesRendersWithoutCrashing() {
        let markdown = """
        ::: horizontalBarChart
        | Region | Latency |
        | :--- | ---: |
        | US East Coast | 24ms |
        | EU Central Zone | 28ms |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 400, height: 300)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - Per-Category Mark Coloring

    @Test func testColorsByCategoryDefaultsToFalse() {
        let environment = EnvironmentValues()
        #expect(environment.markdownChartColorsByCategory == false)
    }

    @Test func testSingleSeriesBarChartWithCategoryColoringRendersWithoutCrashing() {
        let markdown = """
        ::: barChart
        | Channel | Sessions |
        | :--- | ---: |
        | Organic Search | 42500 |
        | Paid Social | 18200 |
        | Direct | 26800 |
        :::
        """

        let view = MarkdownView(markdown: markdown)
            .markdownChartColorsByCategory()
            .frame(width: 400, height: 300)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testMultiSeriesBarChartIgnoresCategoryColoringToggle() {
        // Two series ("2025"/"2026") — per-category coloring only applies to single-series
        // charts, so this should still render the normal per-series scheme without crashing
        // even with the toggle enabled.
        let headers = [AttributedString("Quarter"), AttributedString("2025"), AttributedString("2026")]
        let rows = [
            [AttributedString("Q1"), AttributedString("120k"), AttributedString("165k")]
        ]
        let data = MarkdownChartParser.buildChartData(
            type: .bar,
            colorMode: .standard,
            headers: headers,
            rows: rows,
            alignments: [.leading, .trailing, .trailing]
        )

        #expect(data != nil)
        guard let data else { return }

        let view = MarkdownChartView(data: data)
            .markdownChartColorsByCategory()
            .frame(width: 400, height: 300)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - Series/Slice Palette Override Tests

    @Test func testSeriesColorsFallsBackToRampWithoutOverride() {
        let headers = [AttributedString("Quarter"), AttributedString("A"), AttributedString("B"), AttributedString("C")]
        let rows = [
            [AttributedString("Q1"), AttributedString("10"), AttributedString("20"), AttributedString("30")]
        ]
        let data = MarkdownChartParser.buildChartData(
            type: .bar,
            colorMode: .standard,
            headers: headers,
            rows: rows,
            alignments: [.leading, .trailing, .trailing, .trailing]
        )

        #expect(data != nil)
        guard let data else { return }

        let palette = MarkdownColorPalette()
        let colors = data.seriesColors(palette: palette)
        #expect(colors.count == 3)
        #expect(colors[0] == palette.color(for: .accent))
        #expect(colors[1] == Color.purple)
        #expect(colors[2] == Color.teal)
    }

    @Test func testSeriesColorsHonorsPaletteOverrides() {
        let headers = [AttributedString("Quarter"), AttributedString("A"), AttributedString("B"), AttributedString("C")]
        let rows = [
            [AttributedString("Q1"), AttributedString("10"), AttributedString("20"), AttributedString("30")]
        ]
        let data = MarkdownChartParser.buildChartData(
            type: .bar,
            colorMode: .standard,
            headers: headers,
            rows: rows,
            alignments: [.leading, .trailing, .trailing, .trailing]
        )

        #expect(data != nil)
        guard let data else { return }

        let palette = MarkdownColorPalette(["series1": Color.red, "series2": Color.yellow])
        let colors = data.seriesColors(palette: palette)
        #expect(colors.count == 3)
        // Slot 0 is always accent, regardless of any "series0" key
        #expect(colors[0] == palette.color(for: .accent))
        #expect(colors[1] == Color.red)
        #expect(colors[2] == Color.yellow)
    }

    @Test func testSliceColorsHonorsPaletteOverrides() {
        let headers = [AttributedString("Plan"), AttributedString("Share")]
        let rows = [
            [AttributedString("Enterprise"), AttributedString("38%")],
            [AttributedString("Growth"), AttributedString("34%")],
            [AttributedString("Starter"), AttributedString("28%")]
        ]
        let data = MarkdownChartParser.buildChartData(
            type: .pie,
            colorMode: .standard,
            headers: headers,
            rows: rows,
            alignments: [.leading, .trailing]
        )

        #expect(data != nil)
        guard let data else { return }

        let palette = MarkdownColorPalette(["series1": Color.orange])
        let colors = data.sliceColors(palette: palette)
        #expect(colors.count == 3)
        #expect(colors[0] == palette.color(for: .accent))
        #expect(colors[1] == Color.orange)
        #expect(colors[2] == Color.teal)
    }

    // MARK: - MarkdownChartMarkStyle Tests

    @Test func testMarkdownChartMarkStyleAutomaticDefaults() {
        let style = MarkdownChartMarkStyle.automatic
        #expect(style.barWidthRatio == nil)
        #expect(style.lineWidth == 2)
        #expect(style.pointSize == 60)
    }

    @Test func testMarkdownChartMarkStyleCustomInit() {
        let style = MarkdownChartMarkStyle(barWidthRatio: 0.35, lineWidth: 4, pointSize: 90)
        #expect(style.barWidthRatio == 0.35)
        #expect(style.lineWidth == 4)
        #expect(style.pointSize == 90)
        #expect(style != .automatic)
    }

    // MARK: - Tooltip Placement Environment Default Tests

    @Test func testTooltipPlacementDefaultsToNilOverride() {
        let environment = EnvironmentValues()
        #expect(environment.markdownChartTooltipPlacement == nil)
    }
}


