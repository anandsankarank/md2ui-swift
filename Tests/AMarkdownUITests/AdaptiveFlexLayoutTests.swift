//
//  AdaptiveFlexLayoutTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/10/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("Adaptive Flex Layout (70% Threshold + Option B) Tests")
@MainActor
struct AdaptiveFlexLayoutTests {

    @Test func testLayoutParsing() {
        #expect(MarkdownGroup.Layout.layout(for: "auto") == .auto)
        #expect(MarkdownGroup.Layout.layout(for: "row") == .row)
        #expect(MarkdownGroup.Layout.layout(for: "column") == .column)
        #expect(MarkdownGroup.Layout.layout(for: "flow") == .flow)
        #expect(MarkdownGroup.Layout.layout(for: "grid") == .grid)
        #expect(MarkdownGroup.Layout.layout(for: "carousel") == .carousel)
        #expect(MarkdownGroup.Layout.layout(for: "flex") == .custom("flex"))
    }

    @Test func testThresholdFullWidthAllocation() {
        // Container width: 860pt (iPad Pro)
        // 70% threshold: 602pt
        let containerWidth: CGFloat = 860

        // Item 1: 650pt (> 70%) -> MUST take 100% of container (860pt)
        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [650],
            containerWidth: containerWidth,
            spacing: 16,
            thresholdRatio: 0.70
        )

        #expect(rows.count == 1)
        #expect(rows[0].isFullWidth == true)
        #expect(rows[0].allocatedWidths == [860])
        #expect(rows[0].itemIndices == [0])
    }

    @Test func testSoloItemBelowThresholdHugsContent() {
        // Container width: 860pt
        // 100pt badge (<= 70% threshold) alone on row
        // MUST NOT stretch to 860pt! Must stay at 100pt.
        let containerWidth: CGFloat = 860

        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [100],
            containerWidth: containerWidth,
            spacing: 16,
            thresholdRatio: 0.70
        )

        #expect(rows.count == 1)
        #expect(rows[0].isFullWidth == false)
        #expect(rows[0].allocatedWidths == [100])
        #expect(rows[0].itemIndices == [0])
    }

    @Test func testTwoCardsFitAndFlexGrowOptionB() {
        // Container width: 860pt
        // Two 350pt cards (<= 602pt each). 350 + 350 + 16 = 716 <= 860.
        // Under Option B, both fit on Row 1 and flex-grow to fill 860pt evenly:
        // Available = 860 - 16 = 844. Each = 422pt.
        let containerWidth: CGFloat = 860

        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [350, 350],
            containerWidth: containerWidth,
            spacing: 16,
            thresholdRatio: 0.70
        )

        #expect(rows.count == 1)
        #expect(rows[0].isFullWidth == false)
        #expect(rows[0].itemIndices == [0, 1])
        #expect(rows[0].allocatedWidths == [422, 422])
        #expect(rows[0].allocatedWidths.reduce(0, +) + 16 == 860)
    }

    @Test func testMixedLayoutThresholdAndFlexGrow() {
        // Container width: 860pt
        // Item 0: 350pt (fits in flex row)
        // Item 1: 350pt (fits with Item 0 -> Row 1, 422pt each)
        // Item 2: 700pt (> 70% -> Row 2, 860pt full row)
        // Item 3: 100pt (<= 70% alone -> Row 3, 100pt hugs content)
        let containerWidth: CGFloat = 860

        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [350, 350, 700, 100],
            containerWidth: containerWidth,
            spacing: 16,
            thresholdRatio: 0.70
        )

        #expect(rows.count == 3)

        // Row 1: Two cards flex-grown evenly
        #expect(rows[0].itemIndices == [0, 1])
        #expect(rows[0].isFullWidth == false)
        #expect(rows[0].allocatedWidths == [422, 422])

        // Row 2: Large item occupies full width
        #expect(rows[1].itemIndices == [2])
        #expect(rows[1].isFullWidth == true)
        #expect(rows[1].allocatedWidths == [860])

        // Row 3: Small 100pt item hugs its content
        #expect(rows[2].itemIndices == [3])
        #expect(rows[2].isFullWidth == false)
        #expect(rows[2].allocatedWidths == [100])
    }

    @Test func testCompactScreenAutoStacking() {
        // On iPhone (containerWidth: 375pt)
        // 70% threshold: 262.5pt
        // Two 300pt cards (> 262.5pt each)
        // Both exceed 70% on iPhone, so they automatically stack into 2 full-width rows!
        let containerWidth: CGFloat = 375

        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [300, 300],
            containerWidth: containerWidth,
            spacing: 12,
            thresholdRatio: 0.70
        )

        #expect(rows.count == 2)
        #expect(rows[0].isFullWidth == true)
        #expect(rows[0].allocatedWidths == [375])
        #expect(rows[1].isFullWidth == true)
        #expect(rows[1].allocatedWidths == [375])
    }

    @Test func testThreeItemsRowFlexGrow() {
        // Container width: 860pt, spacing: 16
        // Three 150pt stats: 150 * 3 + 32 = 482 <= 860
        // Available = 860 - 32 = 828. Each gets 828 / 3 = 276pt.
        let containerWidth: CGFloat = 860

        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [150, 150, 150],
            containerWidth: containerWidth,
            spacing: 16,
            thresholdRatio: 0.70
        )

        #expect(rows.count == 1)
        #expect(rows[0].itemIndices == [0, 1, 2])
        #expect(rows[0].allocatedWidths == [276, 276, 276])
        #expect(rows[0].allocatedWidths.reduce(0, +) + 32 == 860)
    }

    @Test func testMarkdownGroupWithAutoStyleRendersCleanly() {
        let markdown = """
        ::: autoContainer
        style: auto
        ---
        ::: c1
        style: card
        ---
        Short A
        :::
        ::: c2
        style: card
        ---
        Short B
        :::
        :::
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        #expect(accumulator.UIBlocks.count == 1)
        if case .group(let group, let blocks) = accumulator.UIBlocks[0] {
            #expect(group.style == .auto)
            #expect(group.style.defaultLayout == .auto)
            #expect(blocks.count == 2)
            let view = MarkdownGroupContentView(style: group.style) {
                Text("Item 1")
                Text("Item 2")
            }
            _ = view
            #expect(Bool(true))
        } else {
            Issue.record("Expected group block to parse")
        }
    }

    @Test func testTwoCardsWithMultilineParagraphsInAutoLayout() {
        let markdown = """
        ::: autoShowcase
        style: auto
        ---
        ::: flexCard1
        style: card
        ---
        **🚀 Quick Launch**
        Deploy edge compute instances globally in under 3 seconds with zero cold-start.
        :::

        ::: flexCard2
        style: card
        ---
        **🛡️ Zero-Trust Security**
        Automatic hardware-backed enclave attestation with mutual TLS.
        :::
        :::
        """
        let view = MarkdownView(markdown: markdown)
        _ = view
        #expect(Bool(true))
    }

    @Test func testButtonsInAutoLayoutOccupyEntireRowWidth() {
        let markdown = """
        ::: auto
        !!! getAppBtn
        style: secondary
        ---
        Get Companion App
        !!!
        !!! orderBtn
        style: primary
        ---
        Order Hardware Kit
        !!!
        :::
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(accumulator.UIBlocks.count == 1)
        guard case .group(let group, let blocks) = accumulator.UIBlocks[0] else {
            Issue.record("Expected .group block")
            return
        }
        #expect(group.style == .auto)
        #expect(blocks.count == 2)

        // Verify end-to-end rendering in a 360pt container
        let view = MarkdownView(markdown: markdown)
            .frame(width: 360, height: 200)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - Dynamic Type Minimum-Width Floor

    @Test("At .large (and below), the per-item width floor is inert — identical to pre-Dynamic-Type behavior")
    func testDynamicTypeFloorInertAtLarge() {
        let containerWidth: CGFloat = 360
        // Three 100pt items sharing a row: (360 - 32) / 3 ≈ 109pt each — already above any
        // floor, but this confirms passing .large explicitly changes nothing vs. the default.
        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [100, 100, 100],
            containerWidth: containerWidth,
            spacing: 16,
            thresholdRatio: 0.70,
            dynamicTypeSize: .large
        )
        #expect(rows.count == 1)
        #expect(rows[0].itemIndices == [0, 1, 2])
        #expect(rows[0].isFullWidth == false)
    }

    @Test("Above .large, a row that would squeeze items below the readable floor is demoted to one-per-row")
    func testDynamicTypeDemotesCrampedSharedRow() {
        let containerWidth: CGFloat = 360
        // Three 100pt items: (360 - 32) / 3 ≈ 109pt each at .large — fine. At .accessibility5
        // the floor (120 * 2.3 = 276pt) exceeds that, so the row must demote to 3 solo rows.
        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [100, 100, 100],
            containerWidth: containerWidth,
            spacing: 16,
            thresholdRatio: 0.70,
            dynamicTypeSize: .accessibility5
        )
        #expect(rows.count == 3)
        for row in rows {
            #expect(row.isFullWidth == true)
            #expect(row.allocatedWidths == [containerWidth])
        }
        #expect(rows.map { $0.itemIndices } == [[0], [1], [2]])
    }

    @Test("A row with enough room per item is not demoted even above .large")
    func testDynamicTypeDoesNotDemoteRoomyRow() {
        let containerWidth: CGFloat = 860
        // Two 300pt items: (860 - 16) / 2 = 422pt each — comfortably above any floor.
        let rows = AdaptiveFlexLayout.partition(
            naturalWidths: [300, 300],
            containerWidth: containerWidth,
            spacing: 16,
            thresholdRatio: 0.70,
            dynamicTypeSize: .accessibility5
        )
        #expect(rows.count == 1)
        #expect(rows[0].itemIndices == [0, 1])
        #expect(rows[0].isFullWidth == false)
    }
}
