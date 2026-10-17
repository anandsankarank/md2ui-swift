//
//  MarkdownGridLayoutTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/15/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownGrid Layout & Parser Integration Tests")
@MainActor
struct MarkdownGridLayoutTests {

    // MARK: - 1. Theme Configuration & Semantic Tokens

    @Test func testGridDefaultConfigurationAndSemanticProperties() {
        let theme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .grid)
        #expect(theme.layout == .grid)
        #expect(theme.spacing == 12)
        #expect(theme.full == true)
        #expect(theme.bgOverlay == .none)
        #expect(theme.borderWidth == 0)
        #expect(theme.cornerRadius == 0)
        #expect(MarkdownGroup.Layout.layout(for: "grid") == .grid)
    }

    // MARK: - 2. Column Allocation (minCellWidth = 140pt)

    @Test func testAdaptiveColumnsAcrossDeviceScreenSizes() {
        let layout = MarkdownGridLayout(spacing: 12) // Default minCellWidth: 140

        // Compact Phone - iPhone SE 1st gen / 5s: 320pt usable width -> 2 columns
        // (320 + 12) / (140 + 12) = 332 / 152 = 2.18 -> 2
        #expect(layout.effectiveColumns(in: 320) == 2)

        // Compact Phone - iPhone 13 mini / SE 3rd gen with 16pt margins (375 - 32 = 343pt) -> 2 columns
        // (343 + 12) / 152 = 355 / 152 = 2.33 -> 2
        #expect(layout.effectiveColumns(in: 343) == 2)

        // Standard Phone - iPhone 15 / 16 (393 - 32 = 361pt) -> 2 columns
        // (361 + 12) / 152 = 373 / 152 = 2.45 -> 2
        #expect(layout.effectiveColumns(in: 361) == 2)

        // Large Phone - iPhone 15 Pro Max / 16 Plus (430 - 32 = 398pt) -> 2 columns
        // (398 + 12) / 152 = 410 / 152 = 2.69 -> 2
        #expect(layout.effectiveColumns(in: 398) == 2)

        // Foldable / iPad Split Screen - 600pt -> 4 columns
        // (600 + 12) / 152 = 612 / 152 = 4.02 -> 4
        #expect(layout.effectiveColumns(in: 600) == 4)

        // iPad Portrait - 768pt -> 5 columns
        // (768 + 12) / 152 = 780 / 152 = 5.13 -> 5
        #expect(layout.effectiveColumns(in: 768) == 5)

        // iPad / Mac Landscape - 1024pt -> 6 columns
        // (1024 + 12) / 152 = 1036 / 152 = 6.81 -> 6
        #expect(layout.effectiveColumns(in: 1024) == 6)

        // Desktop Monitor - 1440pt -> 9 columns
        // (1440 + 12) / 152 = 1452 / 152 = 9.55 -> 9
        #expect(layout.effectiveColumns(in: 1440) == 9)

        // Zero or Negative container width returns fallback of 2
        #expect(layout.effectiveColumns(in: 0) == 2)
        #expect(layout.effectiveColumns(in: -100) == 2)
    }

    @Test func testExplicitColumnsOverride() {
        let singleCol = MarkdownGridLayout(columns: 1, spacing: 12)
        #expect(singleCol.effectiveColumns(in: 1024) == 1)
        #expect(singleCol.effectiveColumns(in: 320) == 1)

        let tripleCol = MarkdownGridLayout(columns: 3, spacing: 12)
        #expect(tripleCol.effectiveColumns(in: 320) == 3)
        #expect(tripleCol.effectiveColumns(in: 1440) == 3)

        let quadCol = MarkdownGridLayout(columns: 4, spacing: 16)
        #expect(quadCol.effectiveColumns(in: 800) == 4)
    }

    // MARK: - 3. Parser & AST Containment (Direct Archetype Syntax)

    @Test func testDirectArchetypeGridParsesAndContainsCards() {
        let md = """
        ::: grid
        ::: card
        ### Card 1
        First item description.
        :::
        ::: card
        ### Card 2
        Second item description.
        :::
        ::: card
        ### Card 3
        Third item description.
        :::
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1, "Direct archetype grid must produce exactly 1 root block")

        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Root block must be a group")
            return
        }

        #expect(group.style == .grid)
        #expect(children.count == 3, "Grid must contain all 3 child cards directly")

        for (i, child) in children.enumerated() {
            guard case .group(let cardGroup, let cardChildren) = child else {
                Issue.record("Child \(i) must be a card group")
                continue
            }
            #expect(cardGroup.style == .card)
            #expect(!cardChildren.isEmpty, "Card \(i) must contain heading and text")
        }
    }

    @Test func testGridEnclosesLoopExpandedItemsInsideGrid() {
        let md = """
        @items([
          {"name": "Item 1", "desc": "Desc 1"},
          {"name": "Item 2", "desc": "Desc 2"},
          {"name": "Item 3", "desc": "Desc 3"},
          {"name": "Item 4", "desc": "Desc 4"}
        ])

        ::: grid
        ~~~ items as item
        ::: card
        ### {{item.name}}
        {{item.desc}}
        :::
        ~~~
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1, "Loop inside grid must NOT leak blocks to root level")

        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Root block must be a group")
            return
        }

        #expect(group.style == .grid)
        #expect(children.count == 4, "Grid must contain all 4 expanded loop cards")

        for (i, child) in children.enumerated() {
            guard case .group(let cardGroup, _) = child else {
                Issue.record("Child \(i) must be a card group")
                continue
            }
            #expect(cardGroup.style == .card)
        }
    }

    @Test func testGridEnclosesConditionalsInsideLoop() {
        let md = """
        @albums([
          {"title": "Abbey Road", "lovedBy": ["john", "jane"], "cover": "1"},
          {"title": "Dark Side", "lovedBy": ["alex"], "cover": "2"}
        ])

        ||| activeFilter
        ::: grid
        ~~~ albums as album
        ||| activeFilter={{album.lovedBy}}
        ::: card
        bg-image: https://picsum.photos/seed/{{album.cover}}/400/400
        ### {{album.title}}
        :::
        |||
        ~~~
        :::
        |||
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1, "Outer conditional must enclose the entire grid")

        guard case .conditional(let outerCond) = blocks[0] else {
            Issue.record("Root block must be conditional")
            return
        }

        #expect(!outerCond.trueView.isEmpty)
        guard case .group(let gridGroup, let gridChildren) = outerCond.trueView[0] else {
            Issue.record("Content must be a grid group")
            return
        }

        #expect(gridGroup.style == .grid)
        #expect(gridChildren.count == 2, "Grid must contain 2 conditional branch children from loop expansion")

        for child in gridChildren {
            guard case .conditional(let cardCond) = child else {
                Issue.record("Child of grid must be conditional")
                continue
            }
            guard case .group(let card, _) = cardCond.trueView[0] else {
                Issue.record("Branch block must be card")
                continue
            }
            #expect(card.style == .card)
            #expect(card.bgImage?.contains("picsum") == true, "Album card bg-image must be expanded with record values")
        }
    }

    // MARK: - 4. Nested Direct Archetypes (No Phantom Cards)

    @Test func testNestedDirectCardAndFlowProducesNoPhantomCard() {
        let md = """
        ::: card
        ::: flow
        [Filter A](action:fa)
        [Filter B](action:fb)
        :::
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1, "Must produce exactly 1 root block")

        guard case .group(let cardGroup, let cardChildren) = blocks[0] else {
            Issue.record("Root block must be card")
            return
        }

        #expect(cardGroup.style == .card)
        #expect(cardChildren.count == 1, "Card must enclose exactly 1 child (.flow)")

        guard case .group(let flowGroup, let flowChildren) = cardChildren[0] else {
            Issue.record("Card child must be flow group")
            return
        }

        #expect(flowGroup.style == .flow)
        #expect(!flowChildren.isEmpty, "Flow group must contain the action buttons")
    }

    @Test func testGridWithCardAttributesAndImplicitHeaderEnd() {
        let md = """
        ::: grid
        ::: card
        bg-image: https://example.com/banner.png
        ### Hero Item
        Highlighted feature item.
        :::
        ::: card
        ### Standard Item
        Secondary item without background.
        :::
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)

        guard case .group(let grid, let items) = blocks[0] else {
            Issue.record("Root block must be grid")
            return
        }

        #expect(grid.style == .grid)
        #expect(items.count == 2)

        if case .group(let card1, _) = items[0] {
            #expect(card1.style == .card)
            #expect(card1.bgImage == "https://example.com/banner.png")
        }
        if case .group(let card2, _) = items[1] {
            #expect(card2.style == .card)
            #expect(card2.bgImage == nil)
        }
    }

    @Test func testAnonymousContainerWrappingGrid() {
        let md = """
        :::
        ::: grid
        ::: card
        Content 1
        :::
        ::: card
        Content 2
        :::
        :::
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)

        guard case .group(let plain, let plainChildren) = blocks[0] else {
            Issue.record("Root must be plain group")
            return
        }
        #expect(plain.style == .plain)
        #expect(plainChildren.count == 1)

        guard case .group(let grid, let gridChildren) = plainChildren[0] else {
            Issue.record("Inner must be grid")
            return
        }
        #expect(grid.style == .grid)
        #expect(gridChildren.count == 2)
    }

    // MARK: - 5. End-to-End View Rendering

    @Test func testGridEndToEndRendering() {
        let md = """
        @photos([
          {"id": 1, "title": "Lake"},
          {"id": 2, "title": "Mountain"},
          {"id": 3, "title": "Forest"},
          {"id": 4, "title": "Desert"}
        ])

        # Gallery
        ::: grid
        ~~~ photos as p
        ::: card
        ### {{p.title}}
        :::
        ~~~
        :::
        """

        let view = MarkdownView(markdown: md)
            .frame(width: 390, height: 600)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testTodoEmptyTasksGridLayout() {
        let md = """
        @tasks([])
        @newTaskTitle("")
        @totalTasks(tasks.count)
        @completedTasks(tasks.completedCount)
        @pendingTasks(tasks.pendingCount)
        @completionPercent(totalTasks > 0 ? (completedTasks / totalTasks) * 100 : 0)

        # ✅ Sprint Task Tracker

        ::: neutralCard
        ### 📊 Task Summary

        ::: grid
        ::: neutralCard
        ### {{ totalTasks }}
        **Total Tasks**
        :::
        ::: neutralCard
        ### {{ completedTasks }}
        **Completed**
        :::
        ::: neutralCard
        ### {{ pendingTasks }}
        **Pending**
        :::
        ::: neutralCard
        ### {{ completionPercent | number }}%
        **Progress**
        :::
        :::

        ***

        ### {{ completedTasks }} / {{ totalTasks }} Tasks Done
        :::

        ## Tasks

        ~~~ tasks as task
        ::: card
        {{task.title}}
        :::
        ~~~

        [+ Add Task](<action:none>){primary}
        [Reset Tasks](<action:none>){outline}

        ### Task Description
        ??? newTaskTitle
        type: text
        placeholder: Enter task title...
        ???
        """

        let view = MarkdownView(markdown: md)
            .frame(width: 393, height: 852)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // Per the "no manual layout knobs" architecture, markdown authors cannot override a
    // grid's column count — grids always auto-compute columns from container width. These
    // cases confirm `columns:`/`cols:`/`{columns:}`/a bare leading integer are no longer
    // recognized as a special grid attribute (none of them populate attributes["columns"]).
    @Test func testGridColumnsAttributeNoLongerRecognized() {
        func parseBlocks(_ md: String) -> [ParsedBlockType] {
            let parser = MarkdownSAXParser(markdown: md)
            let acc = MarkdownUIAccumulator()
            parser.delegate = acc
            parser.parse()
            return acc.UIBlocks
        }

        let md2 = """
        ::: grid cols: 3
        ::: card
        Item 1
        :::
        :::
        """
        let blocks2 = parseBlocks(md2)
        guard let first2 = blocks2.first, case .group(let g2, _) = first2 else {
            Issue.record("Expected group block")
            return
        }
        #expect(g2.style == .grid)
        #expect(g2.attributes["columns"] == nil)

        let md3 = """
        ::: grid 4
        ::: card
        Item 1
        :::
        :::
        """
        let blocks3 = parseBlocks(md3)
        guard let first3 = blocks3.first, case .group(let g3, _) = first3 else {
            Issue.record("Expected group block")
            return
        }
        #expect(g3.style == .grid)
        #expect(g3.attributes["columns"] == nil)
    }

    @Test func testGridExplicitColumnsThemeOverride() {
        var theme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .grid)
        #expect(theme.columns == nil)
        theme.columns = 2
        #expect(theme.columns == 2)
        theme.minCellWidth = 120
        #expect(theme.minCellWidth == 120)
    }

    // MARK: - Dynamic Type Column Adaptation

    @Test("At .large, effectiveColumns is unchanged from pre-Dynamic-Type behavior")
    func testGridColumnsInertAtLarge() {
        let layout = MarkdownGridLayout(spacing: 16, minCellWidth: 140, dynamicTypeSize: .large)
        // (860 + 16) / (140 + 16) = 5.6 -> 5
        #expect(layout.effectiveColumns(in: 860) == 5)
    }

    @Test("Above .large, effectiveColumns shrinks as the scaled minCellWidth grows")
    func testGridColumnsShrinkAboveLarge() {
        let large = MarkdownGridLayout(spacing: 16, minCellWidth: 140, dynamicTypeSize: .large)
        let xxxLarge = MarkdownGridLayout(spacing: 16, minCellWidth: 140, dynamicTypeSize: .xxxLarge)
        let accessibility2 = MarkdownGridLayout(spacing: 16, minCellWidth: 140, dynamicTypeSize: .accessibility2)

        let colsLarge = large.effectiveColumns(in: 860)
        let colsXXXLarge = xxxLarge.effectiveColumns(in: 860)
        let colsAX2 = accessibility2.effectiveColumns(in: 860)

        #expect(colsXXXLarge <= colsLarge)
        #expect(colsAX2 <= colsXXXLarge)
    }

    @Test("At .accessibility3 and above, the grid collapses to a single column regardless of explicit override")
    func testGridCollapsesToOneColumnAtLargeAccessibilitySizes() {
        let withExplicitOverride = MarkdownGridLayout(columns: 4, spacing: 16, minCellWidth: 140, dynamicTypeSize: .accessibility3)
        #expect(withExplicitOverride.effectiveColumns(in: 1200) == 1)

        let auto = MarkdownGridLayout(spacing: 16, minCellWidth: 140, dynamicTypeSize: .accessibility5)
        #expect(auto.effectiveColumns(in: 1200) == 1)
    }

    @Test("Below .accessibility3, an explicit column override is still honored")
    func testGridExplicitOverrideHonoredBelowCollapseThreshold() {
        let layout = MarkdownGridLayout(columns: 4, spacing: 16, minCellWidth: 140, dynamicTypeSize: .accessibility2)
        #expect(layout.effectiveColumns(in: 1200) == 4)
    }
}
