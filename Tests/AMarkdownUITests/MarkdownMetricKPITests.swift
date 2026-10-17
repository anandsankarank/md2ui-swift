//
//  MarkdownMetricKPITests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/16/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@MainActor
private func parseBlocks(_ text: String) -> [ParsedBlockType] {
    let parser = MarkdownSAXParser(markdown: text)
    let accumulator = MarkdownUIAccumulator()
    parser.delegate = accumulator
    parser.parse()
    return accumulator.UIBlocks
}

@Suite("Metric KPI Cards and Delta Indicators Tests")
struct MarkdownMetricKPITests {

    @Test("Positive percentage delta header parsing")
    @MainActor
    func testPositivePercentageDelta() {
        let md = "### $128,450 {+14.2%}"
        let blocks = parseBlocks(md)
        #expect(blocks.count == 1)

        guard case .metric(let level, let text, let delta) = blocks[0] else {
            Issue.record("Expected .metric block, got \(blocks[0])")
            return
        }

        #expect(level == 3)
        #expect(String(text.characters) == "$128,450")
        #expect(delta.rawText == "+14.2%")
        #expect(delta.displayText == "↑ +14.2%")
        #expect(delta.direction == .up)
        #expect(delta.sentiment == .positive)
    }

    @Test("Negative percentage delta header parsing")
    @MainActor
    func testNegativePercentageDelta() {
        let md = "### 3.2% {-1.4%}"
        let blocks = parseBlocks(md)
        #expect(blocks.count == 1)

        guard case .metric(let level, let text, let delta) = blocks[0] else {
            Issue.record("Expected .metric block")
            return
        }

        #expect(level == 3)
        #expect(String(text.characters) == "3.2%")
        #expect(delta.rawText == "-1.4%")
        #expect(delta.displayText == "↓ -1.4%")
        #expect(delta.direction == .down)
        #expect(delta.sentiment == .negative)
    }

    @Test("Inverted metric: lower is good (churn)")
    @MainActor
    func testInvertedMetricGood() {
        let md = "### 1.18% {-0.4% good}"
        let blocks = parseBlocks(md)
        #expect(blocks.count == 1)

        guard case .metric(let level, let text, let delta) = blocks[0] else {
            Issue.record("Expected .metric block")
            return
        }

        #expect(level == 3)
        #expect(String(text.characters) == "1.18%")
        #expect(delta.rawText == "-0.4%")
        #expect(delta.displayText == "↓ -0.4%")
        #expect(delta.direction == .down)
        #expect(delta.sentiment == .positive) // Inverted: downward trend is marked positive/green!
    }

    @Test("Inverted metric: higher is bad (error rate / latency)")
    @MainActor
    func testInvertedMetricBad() {
        let md = "### 4.8% {+1.2% bad}"
        let blocks = parseBlocks(md)
        #expect(blocks.count == 1)

        guard case .metric(let level, let text, let delta) = blocks[0] else {
            Issue.record("Expected .metric block")
            return
        }

        #expect(level == 3)
        #expect(String(text.characters) == "4.8%")
        #expect(delta.rawText == "+1.2%")
        #expect(delta.displayText == "↑ +1.2%")
        #expect(delta.direction == .up)
        #expect(delta.sentiment == .negative) // Inverted: upward trend is marked negative/red!
    }

    @Test("Neutral / flat metric delta")
    @MainActor
    func testNeutralDelta() {
        let md = "### 99.98% {neutral}"
        let blocks = parseBlocks(md)
        #expect(blocks.count == 1)

        guard case .metric(let level, let text, let delta) = blocks[0] else {
            Issue.record("Expected .metric block")
            return
        }

        #expect(level == 3)
        #expect(String(text.characters) == "99.98%")
        #expect(delta.displayText == "→ 0.0%")
        #expect(delta.direction == .neutral)
        #expect(delta.sentiment == .neutral)
    }

    @Test("Non-percentage unit deltas (counts and latency)")
    @MainActor
    func testNonPercentageDeltas() {
        let md1 = "### 8,420 {+1,240}"
        let blocks1 = parseBlocks(md1)
        guard case .metric(_, _, let delta1) = blocks1[0] else {
            Issue.record("Expected metric")
            return
        }
        #expect(delta1.rawText == "+1,240")
        #expect(delta1.displayText == "↑ +1,240")
        #expect(delta1.sentiment == .positive)

        let md2 = "### 42ms {-18ms good}"
        let blocks2 = parseBlocks(md2)
        guard case .metric(_, _, let delta2) = blocks2[0] else {
            Issue.record("Expected metric")
            return
        }
        #expect(delta2.rawText == "-18ms")
        #expect(delta2.displayText == "↓ -18ms")
        #expect(delta2.sentiment == .positive)
    }

    @Test("Period attribute parameter extraction")
    @MainActor
    func testPeriodParameter() {
        let md = "### $128k {+14.2% period:\"vs last month\"}"
        let blocks = parseBlocks(md)
        guard case .metric(_, let text, let delta) = blocks[0] else {
            Issue.record("Expected metric")
            return
        }
        #expect(String(text.characters) == "$128k")
        #expect(delta.period == "vs last month")
    }

    @Test("Size attribute parameter extraction")
    @MainActor
    func testSizeParameter() {
        let md = "### $128k {+14.2% size:large}"
        let blocks = parseBlocks(md)
        guard case .metric(_, _, let delta) = blocks[0] else {
            Issue.record("Expected metric")
            return
        }
        #expect(delta.size == "large")
    }

    @Test("Regular headings without delta remain standard .header")
    @MainActor
    func testStandardHeaderUntouched() {
        let md = "### Customer Overview"
        let blocks = parseBlocks(md)
        guard case .header(let level, let text) = blocks[0] else {
            Issue.record("Expected .header block")
            return
        }
        #expect(level == 3)
        #expect(String(text.characters) == "Customer Overview")
    }

    @Test("Headings with non-delta curly braces do not trigger metric parsing")
    @MainActor
    func testNonDeltaBracesUntouched() {
        let md = "### Section Title {anchor-name}"
        let blocks = parseBlocks(md)
        guard case .header(let level, let text) = blocks[0] else {
            Issue.record("Expected .header block")
            return
        }
        #expect(level == 3)
        #expect(String(text.characters).contains("Section Title"))
    }

    @Test("Full KPI Card inside ::: card container")
    @MainActor
    func testKPICardInContainer() {
        let md = """
        ::: card
        ### $128,450 {+14.2%}
        **Monthly Recurring Revenue**
        vs. previous month
        :::
        """
        let blocks = parseBlocks(md)
        #expect(blocks.count == 1)
        guard case .group(let group, let innerBlocks) = blocks[0] else {
            Issue.record("Expected group")
            return
        }
        #expect(group.style == .card)
        #expect(innerBlocks.count == 2)
        guard case .metric(let level, let valText, let delta) = innerBlocks[0] else {
            Issue.record("Expected metric as first block in card")
            return
        }
        #expect(level == 3)
        #expect(String(valText.characters) == "$128,450")
        #expect(delta.displayText == "↑ +14.2%")
    }

    @Test("Accessibility description generation")
    @MainActor
    func testAccessibilityDescription() {
        let d1 = MarkdownMetricDelta(rawText: "+14.2%", displayText: "↑ +14.2%", direction: .up, sentiment: .positive, period: "vs last month")
        #expect(d1.accessibilityDescription == "Increased by 14.2%, vs last month")

        let d2 = MarkdownMetricDelta(rawText: "-0.4%", displayText: "↓ -0.4%", direction: .down, sentiment: .positive)
        #expect(d2.accessibilityDescription == "Decreased by 0.4%, positive trend")

        let d3 = MarkdownMetricDelta(rawText: "+1.2%", displayText: "↑ +1.2%", direction: .up, sentiment: .negative)
        #expect(d3.accessibilityDescription == "Increased by 1.2%, negative trend")
    }

    @Test("Compact KPI card in narrow frame renders cleanly with ViewThatFits")
    @MainActor
    func testCompactKPICardRendersCleanly() {
        let md = """
        ::: card
        ### $148,290 {+14.2%}
        **Monthly Recurring Revenue**
        +$18.4k vs. previous 30 days
        :::
        """
        let view = MarkdownView(markdown: md)
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(x: 0, y: 0, width: 170, height: 200)
        hosting.layoutSubtreeIfNeeded()
        #expect(hosting.frame.width == 170)
        #else
        let hosting = UIHostingController(rootView: view)
        hosting.view.frame = CGRect(x: 0, y: 0, width: 170, height: 200)
        hosting.view.layoutIfNeeded()
        #expect(hosting.view.frame.width == 170)
        #endif
    }
}

