//
//  MarkdownGroupThemeTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/8/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownGroup Semantic Styles & Theme Tests")
@MainActor
struct MarkdownGroupThemeTests {

    // MARK: - Semantic Style Mapping Tests

    @Test func testSemanticStyleMappings() {
        #expect(MarkdownGroup.Style.style(for: "card") == .card)
        #expect(MarkdownGroup.Style.style(for: "positiveCard") == .positiveCard)
        #expect(MarkdownGroup.Style.style(for: "negativeCard") == .negativeCard)
        #expect(MarkdownGroup.Style.style(for: "neutralCard") == .neutralCard)
        #expect(MarkdownGroup.Style.style(for: "hero") == .hero)
        #expect(MarkdownGroup.Style.style(for: "carousel") == .carousel)
        #expect(MarkdownGroup.Style.style(for: "grid") == .grid)
        #expect(MarkdownGroup.Style.style(for: "row") == .row)
        #expect(MarkdownGroup.Style.style(for: "column") == .column)
        #expect(MarkdownGroup.Style.style(for: "flow") == .flow)
        #expect(MarkdownGroup.Style.style(for: "plain") == .plain)
        #expect(MarkdownGroup.Style.style(for: "spacer") == .spacer)
        #expect(MarkdownGroup.Style.style(for: "promoCard") == .custom("promoCard"))
        #expect(MarkdownGroup.Style.style(for: nil) == .plain)
        #expect(MarkdownGroup.Style.style(for: "   ") == .plain)

        // Strict 1:1 naming — former aliases now treat as custom styles
        #expect(MarkdownGroup.Style.style(for: "horizontal") == .custom("horizontal"))
        #expect(MarkdownGroup.Style.style(for: "col") == .custom("col"))
        #expect(MarkdownGroup.Style.style(for: "vertical") == .custom("vertical"))
        #expect(MarkdownGroup.Style.style(for: "flex") == .custom("flex"))
        #expect(MarkdownGroup.Style.style(for: "tags") == .custom("tags"))

        // Layout parsing
        #expect(MarkdownGroup.Layout.layout(for: "row") == .row)
        #expect(MarkdownGroup.Layout.layout(for: "column") == .column)
        #expect(MarkdownGroup.Layout.layout(for: "flow") == .flow)
        #expect(MarkdownGroup.Layout.layout(for: "grid") == .grid)
        #expect(MarkdownGroup.Layout.layout(for: "carousel") == .carousel)
        #expect(MarkdownGroup.Layout.layout(for: nil) == .column)
        #expect(MarkdownGroup.Layout.layout(for: "horizontal") == .custom("horizontal"))
    }

    // MARK: - Custom Style Equality Tests

    @Test func testCustomStyleEqualityComparesAttributes() {
        let plain = MarkdownGroup.Style.custom("card")
        let danger = MarkdownGroup.Style.custom("card", attributes: ["variant": "danger"])
        let success = MarkdownGroup.Style.custom("card", attributes: ["variant": "success"])

        // Different attribute payloads under the same name must not be equal,
        // even when one side has no attributes at all.
        #expect(plain != danger)
        #expect(danger != success)
        #expect(plain != success)

        // Same name and same attributes are equal.
        #expect(danger == MarkdownGroup.Style.custom("card", attributes: ["variant": "danger"]))

        // Name comparison remains case-insensitive.
        #expect(MarkdownGroup.Style.custom("Card") == MarkdownGroup.Style.custom("card"))
    }

    // MARK: - Inherent Default Layout Tests

    @Test func testDefaultLayouts() {
        #expect(MarkdownGroup.Style.carousel.defaultLayout == .carousel)
        #expect(MarkdownGroup.Style.grid.defaultLayout == .grid)
        #expect(MarkdownGroup.Style.row.defaultLayout == .row)
        #expect(MarkdownGroup.Style.column.defaultLayout == .column)
        #expect(MarkdownGroup.Style.flow.defaultLayout == .flow)
        #expect(MarkdownGroup.Style.card.defaultLayout == .column)
        #expect(MarkdownGroup.Style.hero.defaultLayout == .column)
        #expect(MarkdownGroup.Style.neutralCard.defaultLayout == .column)
        #expect(MarkdownGroup.Style.positiveCard.defaultLayout == .column)
        #expect(MarkdownGroup.Style.negativeCard.defaultLayout == .column)
        #expect(MarkdownGroup.Style.plain.defaultLayout == .column)
        #expect(MarkdownGroup.Style.spacer.defaultLayout == .column)
        #expect(MarkdownGroup.Style.custom("customBox").defaultLayout == .column)
    }

    // MARK: - Default Theme Configurations

    @Test func testDefaultThemeConfigurations() {
        let heroTheme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .hero)
        #expect(heroTheme.alignment == .center)
        #expect(heroTheme.bleed == true)
        #expect(heroTheme.cornerRadius == 16)
        #expect(heroTheme.full == true)
        #expect(heroTheme.bgOverlay == .dark)

        let cardTheme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .card)
        #expect(cardTheme.alignment == .leading)
        #expect(cardTheme.cornerRadius == 12)
        #expect(cardTheme.borderWidth == 1)
        #expect(cardTheme.shadowRadius == 4)
        #expect(cardTheme.full == false)
        #expect(cardTheme.bgOverlay == .dark)

        let gridTheme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .grid)
        #expect(gridTheme.layout == .grid)
        #expect(gridTheme.full == true)
        #expect(gridTheme.bgOverlay == .none)

        let flowTheme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .flow)
        #expect(flowTheme.layout == .flow)
        #expect(flowTheme.spacing == 8)
        #expect(flowTheme.full == true)
        #expect(flowTheme.bgOverlay == .none)
    }

    // MARK: - SAX Parsing Tests for Pure Semantic Groups

    @Test func testParseSemanticGroupWithBgImage() {
        let md = """
        ::: heroBanner
        style: hero
        bg-image: https://example.com/banner.jpg
        ---
        # Title
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        if case .group(let group, let children) = blocks[0] {
            #expect(group.style == .hero)
            #expect(group.bgImage == "https://example.com/banner.jpg")
            #expect(children.count == 1)
        } else {
            Issue.record("Expected outer block to be a .group")
        }
    }

    // MARK: - Theme & Custom Style Modifiers Rendering

    @Test func testGroupThemeModifierCustomization() {
        let view = MarkdownView(markdown: "::: test \n style: card \n --- \n Hello \n :::")
            .markdownGroupTheme(.card) { theme in
                theme.spacing = 24
                theme.cornerRadius = 20
                theme.alignment = .center
                theme.bgOverlay = .light
            }
        _ = view
    }

    @Test func testGroupCustomStyleModifier() {
        let view = MarkdownView(markdown: "::: promo \n style: promoBox \n --- \n Special Offer \n :::")
            .markdownGroupTheme(.custom("promoBox")) { theme in
                theme.spacing = 20
                theme.layout = .flow
            }
            .markdownBlockStyle(.group, style: .custom("promoBox")) { config in
                config.content
                    .padding(20)
                    .background(Color.purple.opacity(0.1))
            }
        _ = view
    }

    @Test func testTargetedBlockStyleFiltering() {
        let customGroupConfig = MarkdownBlockConfiguration(
            content: AnyView(Text("Group Content")),
            type: .group(MarkdownGroup(style: .custom("promoBox")))
        )

        let otherGroupConfig = MarkdownBlockConfiguration(
            content: AnyView(Text("Other Group")),
            type: .group(MarkdownGroup(style: .card))
        )

        let customButtonConfig = MarkdownBlockConfiguration(
            content: AnyView(Text("Button Label")),
            type: .button(style: .custom("glow"), full: false)
        )

        // Verify style matching on .group with style name and style target
        #expect(customGroupConfig.type.kind == .group)
        #expect(customGroupConfig.type.styleName == "promoBox")
        #expect(customGroupConfig.type.styleTarget == .custom("promoBox"))
        #expect(otherGroupConfig.type.kind == .group)
        #expect(otherGroupConfig.type.styleName == "card")
        #expect(otherGroupConfig.type.styleTarget == .card)
        #expect(customButtonConfig.type.kind == .button)
        #expect(customButtonConfig.type.styleName == "glow")
        #expect(customButtonConfig.type.styleTarget == .custom("glow"))
    }

    @Test func testFlowLayoutCardChips() {
        let md = """
        ::: tagCard
        style: neutralCard
        ---
        ::: tagCloud
        style: flow
        ---
        ::: t1
        style: card
        ---
        SwiftUI
        :::
        ::: t2
        style: card
        ---
        MarkdownUI
        :::
        ::: t3
        style: card
        ---
        iOS 17+
        :::
        ::: t4
        style: card
        ---
        macOS Sonoma
        :::
        :::
        :::
        """
        let view = MarkdownView(markdown: md)
            .frame(width: 360)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testMarkdownFlowLayoutHuggingAndWrapping() {
        let layout = MarkdownFlowLayout(spacing: 8)
        let flowView = layout {
            Text("One").frame(width: 100, height: 30)
            Text("Two").frame(width: 100, height: 30)
            Text("Three").frame(width: 100, height: 30)
            Text("Four").frame(width: 100, height: 30)
        }
        .frame(width: 250)

        let renderer = ImageRenderer(content: flowView)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testGridWithInnerCardBgImage() {
        let md = """
        ::: albumList
        style: grid
        ---
        ::: album-0
        style: card
        bg-image: "https://example.com/album1.jpg"
        ---
        ### Abbey Road
        The Beatles
        :::
        :::
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        if case .group(let gridGroup, let children) = blocks[0] {
            #expect(gridGroup.style == .grid)
            #expect(children.count == 1)
            if case .group(let cardGroup, let cardChildren) = children[0] {
                #expect(cardGroup.style == .card)
                #expect(cardGroup.bgImage == "https://example.com/album1.jpg")
                #expect(cardChildren.count == 2)
            } else {
                Issue.record("Expected inner child to be a .group")
            }
        } else {
            Issue.record("Expected root block to be a .group")
        }

        // Test rendering
        let cardView = MarkdownGroupContentView(style: .card, bgImage: "https://example.com/test.jpg") {
            Text("Title")
            Text("Subtitle")
        }
        .environment(\.markdownFillContainerWidth, true)
        .environment(\.markdownFillContainerHeight, true)

        let renderer = ImageRenderer(content: cardView)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testComparingGridAndFlexWithInnerCardBgImage() {
        let gridMd = """
        ::: albumList
        style: grid
        ---
        ::: album-0
        style: card
        bg-image: https://example.com/album.jpg
        ---
        ### Abbey Road
        The Beatles
        :::
        :::
        """

        let flexMd = """
        ::: albumList
        style: flex
        ---
        ::: album-0
        style: card
        bg-image: https://example.com/album.jpg
        ---
        ### Abbey Road
        The Beatles
        :::
        :::
        """
        let gridView = MarkdownView(markdown: gridMd)
        let flexView = MarkdownView(markdown: flexMd)

        let gridRenderer = ImageRenderer(content: gridView)
        let flexRenderer = ImageRenderer(content: flexView)

        #if os(macOS)
        #expect(gridRenderer.nsImage != nil)
        #expect(flexRenderer.nsImage != nil)
        #else
        #expect(gridRenderer.uiImage != nil)
        #expect(flexRenderer.uiImage != nil)
        #endif
    }

    @Test func testGridPerRowEqualHeight() {
        let md = """
        ::: myGrid
        style: grid
        ---
        ::: card1
        style: card
        ---
        Short text
        :::
        ::: card2
        style: card
        ---
        Line 1
        Line 2
        Line 3
        Line 4
        :::
        :::
        """
        let view = MarkdownView(markdown: md)
            .frame(width: 600, height: 400)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testGridThemeSemanticProperties() {
        var theme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .grid)
        #expect(theme.layout == .grid)
        #expect(theme.spacing == 12)
        #expect(theme.full == true)
        #expect(theme.bgOverlay == .none)

        theme.spacing = 20
        #expect(theme.spacing == 20)
    }

    @Test func testGridAdaptiveMinCellWidthCalculation() {
        // Default minCellWidth is 140pt (guarantees 2 columns on all compact phones)
        let defaultLayout = MarkdownGridLayout(spacing: 12)
        #expect(defaultLayout.minCellWidth == 140)
        #expect(defaultLayout.effectiveColumns(in: 320) == 2)
        #expect(defaultLayout.effectiveColumns(in: 343) == 2)
        #expect(defaultLayout.effectiveColumns(in: 390) == 2)

        let layout = MarkdownGridLayout(spacing: 12, minCellWidth: 160)

        // iPhone Portrait ~390pt -> 2 columns
        #expect(layout.effectiveColumns(in: 390) == 2)

        // iPhone Landscape ~844pt -> 4 columns
        #expect(layout.effectiveColumns(in: 844) == 4)

        // iPad Landscape ~1024pt -> 6 columns
        #expect(layout.effectiveColumns(in: 1024) == 6)

        // Very small width ~300pt with 160 minCellWidth -> 1 column fallback
        #expect(layout.effectiveColumns(in: 300) == 1)

        // With explicit columns override, uses explicit columns
        let fixedLayout = MarkdownGridLayout(columns: 3, spacing: 12)
        #expect(fixedLayout.effectiveColumns(in: 1024) == 3)
        #expect(fixedLayout.effectiveColumns(in: 390) == 3)
    }

    @Test func testGridThemeCustomization() {
        let md = """
        ::: myGrid
        style: grid
        ---
        ::: c1
        style: card
        ---
        Card 1
        :::
        ::: c2
        style: card
        ---
        Card 2
        :::
        :::
        """
        let view = MarkdownView(markdown: md)
            .markdownGroupTheme(.grid) { t in
                t.spacing = 20
            }
            .frame(width: 600, height: 400)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - Hero Style Tests (Root Level & Inside Parent Container)

    @Test func testHeroStyleAtRootLevel() {
        let heroTheme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .hero)
        #expect(heroTheme.bleed == true)
        #expect(heroTheme.cornerRadius == 16)
        #expect(heroTheme.full == true)
        #expect(heroTheme.alignment == .center)
        #expect(heroTheme.bgOverlay == .dark)

        let md = """
        ::: heroBanner
        style: hero
        bg-image: https://images.unsplash.com/photo-1506744038136-46273834b3fb
        ---
        # Mountain Expedition
        Explore the highest peaks with expert guides.
        :::

        Standard body content following the root-level hero banner.
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 2)
        if case .group(let group, let children) = blocks[0] {
            #expect(group.style == .hero)
            #expect(group.bgImage == "https://images.unsplash.com/photo-1506744038136-46273834b3fb")
            #expect(!children.isEmpty)
        } else {
            Issue.record("Expected first block to be root-level .group with hero style")
        }

        // Wide display rendering (e.g. iPad 1024pt)
        let wideView = MarkdownView(markdown: md)
            .markdownMaxParagraphWidth(720)
            .markdownRootBorder(enabled: true)
            .frame(width: 1024)
        let wideRenderer = ImageRenderer(content: wideView)
        #if os(macOS)
        #expect(wideRenderer.nsImage != nil)
        #else
        #expect(wideRenderer.uiImage != nil)
        #endif

        // Compact display rendering (e.g. iPhone 390pt)
        let compactView = MarkdownView(markdown: md)
            .frame(width: 390)
        let compactRenderer = ImageRenderer(content: compactView)
        #if os(macOS)
        #expect(compactRenderer.nsImage != nil)
        #else
        #expect(compactRenderer.uiImage != nil)
        #endif
    }

    @Test func testHeroStyleInsideParentContainer() {
        let md = """
        ::: featuredSection
        style: card
        ---
        ::: innerHero
        style: hero
        bg-image: https://images.unsplash.com/photo-1507525428034-b723cf961d3e
        ---
        # Coastal Retreat
        Special weekend getaway package.
        :::

        Book before Friday to receive complimentary spa access.
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)

        // Verify parent container is .card
        guard case .group(let parentGroup, let parentChildren) = blocks[0] else {
            Issue.record("Expected outer block to be .group with card style")
            return
        }
        #expect(parentGroup.style == .card)
        #expect(parentChildren.count == 2)

        // Verify child is nested .hero group
        guard case .group(let innerGroup, let innerChildren) = parentChildren[0] else {
            Issue.record("Expected first child of parent card to be nested hero .group")
            return
        }
        #expect(innerGroup.style == .hero)
        #expect(innerGroup.bgImage == "https://images.unsplash.com/photo-1507525428034-b723cf961d3e")
        #expect(!innerChildren.isEmpty)

        // Verify second child is sibling body paragraph within parent card
        guard case .paragraph = parentChildren[1] else {
            Issue.record("Expected second child to be paragraph block")
            return
        }

        // Wide rendering inside parent card
        let wideView = MarkdownView(markdown: md)
            .markdownMaxParagraphWidth(720)
            .frame(width: 1024)
        let wideRenderer = ImageRenderer(content: wideView)
        #if os(macOS)
        #expect(wideRenderer.nsImage != nil)
        #else
        #expect(wideRenderer.uiImage != nil)
        #endif

        // Compact rendering inside parent card
        let compactView = MarkdownView(markdown: md)
            .frame(width: 390)
        let compactRenderer = ImageRenderer(content: compactView)
        #if os(macOS)
        #expect(compactRenderer.nsImage != nil)
        #else
        #expect(compactRenderer.uiImage != nil)
        #endif
    }

    @Test func testHeroStyleInsideParentContainerWithCustomTheme() {
        let md = """
        ::: outerContainer
        style: card
        ---
        ::: nestedHero
        style: hero
        bg-image: https://images.unsplash.com/photo-1464822759023-fed622ff2c3b
        ---
        # Summit Adventures
        High alpine expeditions.
        :::
        :::
        """

        let view = MarkdownView(markdown: md)
            .markdownGroupTheme(.card) { theme in
                theme.padding = EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24)
                theme.cornerRadius = 20
            }
            .markdownGroupTheme(.hero) { theme in
                theme.cornerRadius = 20
                theme.bgOverlay = .light
            }
            .frame(width: 768)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testDocumentWithBothRootAndNestedHeroStyles() {
        let md = """
        ::: rootHero
        style: hero
        bg-image: https://images.unsplash.com/photo-1506744038136-46273834b3fb
        ---
        # Global Overview
        Root-level header banner
        :::

        Introduction paragraph between hero blocks.

        ::: promotionCard
        style: card
        ---
        ::: cardHero
        style: hero
        bg-image: https://images.unsplash.com/photo-1507525428034-b723cf961d3e
        ---
        # Nested Offer
        Hero nested inside promotion card
        :::

        Additional terms and conditions apply.
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 3)

        // Block 0: Root hero
        guard case .group(let g0, _) = blocks[0] else {
            Issue.record("Expected block 0 to be root hero")
            return
        }
        #expect(g0.style == .hero)

        // Block 1: Paragraph
        guard case .paragraph = blocks[1] else {
            Issue.record("Expected block 1 to be paragraph")
            return
        }

        // Block 2: Outer card containing nested hero
        guard case .group(let g2, let children2) = blocks[2] else {
            Issue.record("Expected block 2 to be outer card")
            return
        }
        #expect(g2.style == .card)
        #expect(children2.count == 2)
        guard case .group(let nestedHero, _) = children2[0] else {
            Issue.record("Expected first child of card to be nested hero")
            return
        }
        #expect(nestedHero.style == .hero)

        let view = MarkdownView(markdown: md)
            .markdownRootBorder(enabled: true)
            .frame(width: 1024)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testSingleLineGroupWithPipeSeparatedElements() {
        let md = "::: neutralCard ### 42 | **Active Users**"
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected .group block")
            return
        }
        #expect(group.style == .neutralCard)
        #expect(children.count == 2)
        guard case .header(let level, let hText) = children[0] else {
            Issue.record("Expected first child to be header")
            return
        }
        #expect(level == 3)
        #expect(String(hText.characters).contains("42"))

        guard case .paragraph(let pText) = children[1] else {
            Issue.record("Expected second child to be paragraph")
            return
        }
        #expect(String(pText.characters).contains("Active Users"))

        let diagnostics = MarkdownSAXParser.lint(md)
        #expect(diagnostics.isEmpty, "Single-line group should produce 0 lint warnings: \(diagnostics)")
    }

    @Test func testSingleLineGroupInsideGrid() {
        let md = """
        ::: grid
        ::: neutralCard ### 3 | **Total Tasks**
        ::: neutralCard ### 1 | **Completed**
        ::: neutralCard ### 2 | **Pending**
        ::: neutralCard ### 33% | **Progress**
        :::
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .group(let gridGroup, let gridChildren) = blocks[0] else {
            Issue.record("Expected root to be grid group")
            return
        }
        #expect(gridGroup.style == .grid)
        #expect(gridChildren.count == 4)

        for child in gridChildren {
            guard case .group(let cardGroup, let cardChildren) = child else {
                Issue.record("Expected child of grid to be a card group")
                continue
            }
            #expect(cardGroup.style == .neutralCard)
            #expect(cardChildren.count == 2)
            guard case .header = cardChildren[0] else {
                Issue.record("Expected card child 0 to be header")
                continue
            }
            guard case .paragraph = cardChildren[1] else {
                Issue.record("Expected card child 1 to be paragraph")
                continue
            }
        }

        let diagnostics = MarkdownSAXParser.lint(md)
        #expect(diagnostics.isEmpty, "Single-line groups inside grid should produce 0 lint warnings: \(diagnostics)")
    }

    @Test func testSingleLineGroupWithThreeElements() {
        let md = "::: card ### Sprint 42 | **Active** | [Details](action:open)"
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected .group block")
            return
        }
        #expect(group.style == .card)
        #expect(children.count == 3)
        guard case .header = children[0] else { Issue.record("Expected header"); return }
        guard case .paragraph = children[1] else { Issue.record("Expected paragraph"); return }
        guard case .action = children[2] else { Issue.record("Expected action link"); return }
    }

    @Test func testSingleLineGroupWithConditional() {
        let md = "::: positiveCard if:\"isDone\" 🎉 All Done! | **100% Finished**"
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .conditional(let cond) = blocks[0] else {
            Issue.record("Expected conditional block")
            return
        }
        guard case .ifElse(let expr) = cond.kind else {
            Issue.record("Expected ifElse expression")
            return
        }
        #expect(expr.evaluate(state: ["isDone": .bool(true)]) == true)
        #expect(expr.evaluate(state: ["isDone": .bool(false)]) == false)
    }

    @Test func testCompoundArchetypeCardRow() {
        let md = """
        ::: card+row
        ??? newTaskTitle placeholder: Enter task title... required

        [Add Task](action:addTask){primary}
        :::
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected .group block")
            return
        }
        #expect(group.style == .card)
        #expect(group.attributes["layout"] == "row")
        #expect(children.count == 2)

        let diagnostics = MarkdownSAXParser.lint(md)
        #expect(diagnostics.isEmpty, "Compound group ::: card+row should produce 0 lint diagnostics: \(diagnostics)")
    }

    @Test func testCompoundArchetypeWithSpaces() {
        let md = """
        ::: card + row
        [Button 1](action:b1)
        [Button 2](action:b2)
        :::
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected .group block")
            return
        }
        #expect(group.style == .card)
        #expect(group.attributes["layout"] == "row")
        #expect(children.count == 2)
    }

    @Test func testCompoundArchetypeNeutralCardGrid() {
        let md = """
        ::: neutralCard+grid
        Item 1
        Item 2
        :::
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .group(let group, _) = blocks[0] else {
            Issue.record("Expected .group block")
            return
        }
        #expect(group.style == .neutralCard)
        #expect(group.attributes["layout"] == "grid")
    }

    @Test func testCompoundArchetypeSingleLine() {
        let md = "::: card+row ### Quick Task | [Run](action:run)"
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected .group block")
            return
        }
        #expect(group.style == .card)
        #expect(group.attributes["layout"] == "row")
        #expect(children.count == 2)
    }

    // MARK: - Dynamic Type Adaptive Layout

    @Test("row/grid/auto layouts render without crashing at large accessibility Dynamic Type sizes")
    func testAdaptiveLayoutsRenderAtAccessibility5() {
        let rowMd = """
        ::: row
        **Status Badge**
        [Run](action:run)
        :::
        """
        let gridMd = """
        ::: grid
        ::: card
        Item 1
        :::
        ::: card
        Item 2
        :::
        :::
        """
        let autoMd = """
        ::: auto
        ::: card
        A longer piece of label text that behaves very differently once scaled up.
        :::
        ::: card
        Short
        :::
        :::
        """

        for md in [rowMd, gridMd, autoMd] {
            let view = MarkdownView(markdown: md)
                .environment(\.dynamicTypeSize, .accessibility5)
                .frame(width: 360, height: 600)
            let renderer = ImageRenderer(content: view)
            #if os(macOS)
            #expect(renderer.nsImage != nil)
            #else
            #expect(renderer.uiImage != nil)
            #endif
        }
    }

    @Test("markdownAdaptiveDynamicTypeLayout(false) still renders without crashing at accessibility5")
    func testAdaptiveLayoutOptOutStillRenders() {
        let md = """
        ::: grid
        ::: card
        Item 1
        :::
        ::: card
        Item 2
        :::
        :::
        """
        let view = MarkdownView(markdown: md)
            .environment(\.dynamicTypeSize, .accessibility5)
            .markdownAdaptiveDynamicTypeLayout(false)
            .frame(width: 360, height: 600)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test("markdownAdaptiveDynamicTypeLayout defaults to true")
    func testAdaptiveLayoutDefaultsToEnabled() {
        let values = EnvironmentValues()
        #expect(values.markdownAdaptiveDynamicTypeLayout == true)
    }
}


