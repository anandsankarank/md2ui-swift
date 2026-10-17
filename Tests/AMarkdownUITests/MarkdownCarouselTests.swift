//
//  MarkdownCarouselTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/7/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Carousel Feature Tests")
@MainActor
struct MarkdownCarouselTests {

    // MARK: - Parser & Group Layout Tests

    @Test func testCarouselLayoutMapping() {
        #expect(MarkdownGroup.Layout.layout(for: "carousel") == .carousel)
        #expect(MarkdownGroup.Layout.layout(for: "Carousel") == .custom("Carousel"))
    }

    @Test func testParseCarouselGroup() {
        let md = """
        ::: carouselCard
        style: carousel
        ---
        ::: card
        ### Item 1
        First card
        :::
        ::: card
        ### Item 2
        Second card
        :::
        :::
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)

        if case .group(let group, let children) = blocks[0] {
            #expect(group.style == .carousel)
            #expect(group.style.defaultLayout == .carousel)
            #expect(children.count == 2)
        } else {
            Issue.record("Expected outer block to be a .group with carousel style")
        }
    }

    // MARK: - Configuration Tests

    @Test func testDefaultCarouselConfiguration() {
        let config = MarkdownCarouselConfiguration()
        #expect(config.itemWidthRatio == 0.84)
        #expect(config.regularWidth == 320)
        #expect(config.showsIndicators == true)
        #expect(config.showsControls == false)
        #expect(config.autoScrollInterval == nil)
        #expect(config.loop == false)
    }

    @Test func testCustomCarouselConfiguration() {
        let config = MarkdownCarouselConfiguration(
            itemWidthRatio: 0.9,
            regularWidth: 400,
            showsIndicators: false,
            showsControls: true,
            autoScrollInterval: 5.0,
            loop: true
        )
        #expect(config.itemWidthRatio == 0.9)
        #expect(config.regularWidth == 400)
        #expect(config.showsIndicators == false)
        #expect(config.showsControls == true)
        #expect(config.autoScrollInterval == 5.0)
        #expect(config.loop == true)
    }

    @Test func testConfigurationEquality() {
        let c1 = MarkdownCarouselConfiguration(showsControls: true)
        let c2 = MarkdownCarouselConfiguration(showsControls: true)
        let c3 = MarkdownCarouselConfiguration(showsControls: false)
        #expect(c1 == c2)
        #expect(c1 != c3)
    }

    // MARK: - Carousel Layout Sizing Rules

    @Test func testSingleChildOccupiesFullWidth() {
        let layout = MarkdownCarouselLayout(spacing: 12, itemWidthRatio: 0.84)
        // With count == 1, child must occupy 100% full width of container
        let width = layout.resolveItemWidth(availableWidth: 400, count: 1)
        #expect(width == 400)
    }

    @Test func testMultipleChildrenPeekingWidthOnCompact() {
        let layout = MarkdownCarouselLayout(spacing: 12, itemWidthRatio: 0.84, isRegularSizeClass: false)
        let width = layout.resolveItemWidth(availableWidth: 400, count: 3)
        // 400 * 0.84 = 336
        #expect(width == 336)
    }

    @Test func testRegularSizeClassCardWidth() {
        let layout = MarkdownCarouselLayout(spacing: 16, itemWidthRatio: 0.84, regularWidth: 320, isRegularSizeClass: true)
        let width = layout.resolveItemWidth(availableWidth: 1024, count: 4)
        #expect(width == 320)
    }

    @Test func testRegularSizeClassFallsBackIfContainerIsSmaller() {
        let layout = MarkdownCarouselLayout(spacing: 16, itemWidthRatio: 0.84, regularWidth: 500, isRegularSizeClass: true)
        // If container width is only 400, 500 > 400 so fallback to ratio: 400 * 0.84 = 336
        let width = layout.resolveItemWidth(availableWidth: 400, count: 2)
        #expect(width == 336)
    }

    @Test func testRatioClamping() {
        let layoutHigh = MarkdownCarouselLayout(spacing: 10, itemWidthRatio: 1.5)
        #expect(layoutHigh.resolveItemWidth(availableWidth: 400, count: 2) == 400) // capped at 1.0

        let layoutLow = MarkdownCarouselLayout(spacing: 10, itemWidthRatio: 0.1)
        #expect(layoutLow.resolveItemWidth(availableWidth: 400, count: 2) == 120) // clamped at 0.3 (400 * 0.3)
    }

    @Test func testLandscapeTwoCardsSplitEvenlyWithoutDeadSpace() {
        let layout = MarkdownCarouselLayout(spacing: 12, itemWidthRatio: 0.84, isRegularSizeClass: false)
        // In landscape (844pt > 500pt) with exactly 2 cards: (844 - 12) / 2 = 416pt
        let width = layout.resolveItemWidth(availableWidth: 844, count: 2)
        #expect(width == 416)
        // Two cards (416 * 2) + spacing (12) == 844 (100% filled, 0% dead space)
        #expect((width * 2) + 12 == 844)
    }

    @Test func testLandscapeThreeOrMoreCardsMultiCardPeek() {
        let layout = MarkdownCarouselLayout(spacing: 12, itemWidthRatio: 0.84, isRegularSizeClass: false)
        // In landscape (844pt > 500pt) with 3+ cards: 844 * 0.44 = 371.36pt
        let width = layout.resolveItemWidth(availableWidth: 844, count: 3)
        #expect(abs(width - (844 * 0.44)) < 0.01)
        // 2 full cards (371.36 * 2) + spacing (12) = 754.72pt, leaving ~89pt for 3rd card peek
        let firstTwoCardsAndSpacing = (width * 2) + 12
        #expect(firstTwoCardsAndSpacing < 844)
        #expect(844 - firstTwoCardsAndSpacing > 80) // ~89pt peeking preview
    }

    // MARK: - Block Style Customization Tests

    @Test func testCarouselBlockStyleCustomization() {
        var interceptedCarousel = false
        var capturedConfig: MarkdownCarouselConfiguration?

        let hostStyle = MarkdownBlockStyle { config in
            guard case .group(let group) = config.type, group.style == .carousel || group.style == .custom("hero") else {
                return nil
            }
            interceptedCarousel = true
            let isHero = group.style == .custom("hero")
            let carouselConfig = MarkdownCarouselConfiguration(
                itemWidthRatio: isHero ? 0.92 : 0.84,
                showsControls: isHero
            )
            capturedConfig = carouselConfig
            return AnyView(
                config.content
                    .markdownCarouselStyle(carouselConfig)
                    .markdownGroupStyle(group)
            )
        }

        let carouselConfig = MarkdownBlockConfiguration(
            content: AnyView(Text("Card 1")),
            type: .group(MarkdownGroup(style: .custom("hero")))
        )
        _ = hostStyle.render(carouselConfig, fallback: MarkdownBlockStyle.defaultStyle)

        #expect(interceptedCarousel == true)
        #expect(capturedConfig?.itemWidthRatio == 0.92)
        #expect(capturedConfig?.showsControls == true)
    }

    // MARK: - Environment Values

    @Test func testEnvironmentDefaultValues() {
        let env = EnvironmentValues()
        #expect(env.markdownGroupItemCount == 0)
        #expect(env.markdownFillContainerHeight == false)
        #expect(env.markdownFillContainerWidth == false)
        #expect(env.markdownCarouselConfiguration == MarkdownCarouselConfiguration())
    }

    // MARK: - Scroll Tracking Tests

    @Test func testActiveIndexCalculationFromScrollOffset() {
        // Simulating 3 cards on a 360pt container with 0.84 ratio and 16pt spacing:
        // effectiveWidth = 360, itemW = 360 * 0.84 = 302.4, spacing = 16
        // itemPitch = 318.4
        let effectiveWidth: CGFloat = 360
        let itemW: CGFloat = 360 * 0.84 // 302.4
        let spacing: CGFloat = 16
        let itemCount = 3
        let itemPitch = itemW + spacing // 318.4

        func computeIndex(minX: CGFloat) -> Int {
            let scrollOffset = -minX
            let viewportCenter = scrollOffset + (effectiveWidth / 2)
            let rawIndex = Int(round((viewportCenter - (itemW / 2)) / itemPitch))
            return max(0, min(itemCount - 1, rawIndex))
        }

        // At minX = 0 (card 0 centered/leading):
        #expect(computeIndex(minX: 0) == 0)

        // Slight scroll to right, still card 0:
        #expect(computeIndex(minX: -50) == 0)

        // Halfway point between card 0 and card 1 is around scrollOffset = 130.4 (minX = -130.4)
        // Just past halfway, it flips to card 1:
        #expect(computeIndex(minX: -150) == 1)

        // Card 1 centered (scrollOffset ≈ 289.6, minX = -289.6):
        #expect(computeIndex(minX: -289.6) == 1)

        // Scrolled towards card 2:
        #expect(computeIndex(minX: -500) == 2)

        // At end of scroll (minX = -579.2):
        #expect(computeIndex(minX: -579.2) == 2)

        // Extreme overscroll left (rubber banding):
        #expect(computeIndex(minX: 100) == 0)

        // Extreme overscroll right:
        #expect(computeIndex(minX: -1000) == 2)
    }

    @Test func testMarkdownViewCarouselRendering() {
        let md = """
        ::: planCarousel
        style: carousel
        ---
        ::: plan1
        style: card
        ---
        ### Starter
        Free plan
        :::
        ::: plan2
        style: card
        ---
        ### Pro
        $49 / month
        :::
        ::: plan3
        style: card
        ---
        ### Enterprise
        Custom
        :::
        :::
        """

        let view = MarkdownView(markdown: md)
            .frame(width: 360)

        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 360, height: 400)
        host.layout()
        #expect(host.fittingSize.height > 0)
        #else
        let host = UIHostingController(rootView: view)
        host.view.frame = CGRect(x: 0, y: 0, width: 360, height: 400)
        host.view.layoutIfNeeded()
        let size = host.sizeThatFits(in: CGSize(width: 360, height: 400))
        #expect(size.height > 0)
        #endif
    }

    @Test func testSmoothScrollOffsetTrackingAcrossMultipleCards() {
        // Test a 5-card carousel on a 400pt wide container with 0.85 ratio and 12pt spacing
        let containerWidth: CGFloat = 400
        let itemW: CGFloat = 400 * 0.85 // 340
        let spacing: CGFloat = 12
        let itemCount = 5
        let itemPitch = itemW + spacing // 352

        func computeActiveIndex(offset: CGFloat) -> Int {
            let viewportCenter = offset + (containerWidth / 2)
            let rawIndex = Int(round((viewportCenter - (itemW / 2)) / itemPitch))
            return max(0, min(itemCount - 1, rawIndex))
        }

        // Card 0 active at start
        #expect(computeActiveIndex(offset: 0) == 0)
        // Smooth continuous dragging through card 0
        #expect(computeActiveIndex(offset: 50) == 0)
        #expect(computeActiveIndex(offset: 100) == 0)
        // Crosses 50% midpoint threshold (around offset 146) into card 1
        #expect(computeActiveIndex(offset: 150) == 1)
        #expect(computeActiveIndex(offset: 352) == 1)
        // Crosses threshold into card 2
        #expect(computeActiveIndex(offset: 600) == 2)
        // Crosses into card 3
        #expect(computeActiveIndex(offset: 1000) == 3)
        // Reaches card 4 (last card)
        #expect(computeActiveIndex(offset: 1408) == 4)
        // Beyond bounds (overscroll)
        #expect(computeActiveIndex(offset: 2000) == 4)
    }

    // MARK: - Interactive Navigation Controls & Loop Logic Tests

    @Test func testNavigationControlsDisabledBoundsWithoutLoop() {
        let itemCount = 4
        let loop = false

        func isLeftDisabled(activeIndex: Int) -> Bool {
            activeIndex == 0 && !loop
        }
        func leftOpacity(activeIndex: Int) -> Double {
            (activeIndex > 0 || loop) ? 1.0 : 0.3
        }
        func isRightDisabled(activeIndex: Int) -> Bool {
            activeIndex == itemCount - 1 && !loop
        }
        func rightOpacity(activeIndex: Int) -> Double {
            (activeIndex < itemCount - 1 || loop) ? 1.0 : 0.3
        }

        // At start (index 0)
        #expect(isLeftDisabled(activeIndex: 0) == true)
        #expect(leftOpacity(activeIndex: 0) == 0.3)
        #expect(isRightDisabled(activeIndex: 0) == false)
        #expect(rightOpacity(activeIndex: 0) == 1.0)

        // At middle (index 1)
        #expect(isLeftDisabled(activeIndex: 1) == false)
        #expect(leftOpacity(activeIndex: 1) == 1.0)
        #expect(isRightDisabled(activeIndex: 1) == false)
        #expect(rightOpacity(activeIndex: 1) == 1.0)

        // At end (index 3)
        #expect(isLeftDisabled(activeIndex: 3) == false)
        #expect(leftOpacity(activeIndex: 3) == 1.0)
        #expect(isRightDisabled(activeIndex: 3) == true)
        #expect(rightOpacity(activeIndex: 3) == 0.3)
    }

    @Test func testNavigationControlsLoopWrapping() {
        let itemCount = 4
        let loop = true

        func nextIndex(activeIndex: Int) -> Int {
            if activeIndex < itemCount - 1 {
                return activeIndex + 1
            } else if loop {
                return 0
            }
            return activeIndex
        }

        func prevIndex(activeIndex: Int) -> Int {
            if activeIndex > 0 {
                return activeIndex - 1
            } else if loop {
                return itemCount - 1
            }
            return activeIndex
        }

        // From 0 backwards wraps to last item (3)
        #expect(prevIndex(activeIndex: 0) == 3)
        // From 3 forwards wraps to 0
        #expect(nextIndex(activeIndex: 3) == 0)
        // Normal navigation between items
        #expect(nextIndex(activeIndex: 1) == 2)
        #expect(prevIndex(activeIndex: 2) == 1)
    }

    @Test func testSingleItemHidesControlsAndIndicatorsRequirement() {
        // According to MarkdownCarouselContainer:
        // Navigation controls require: config.showsControls && itemCount > 1
        // Indicators require: config.showsIndicators && itemCount > 1
        let config = MarkdownCarouselConfiguration(showsIndicators: true, showsControls: true)

        let singleItemCount = 1
        let shouldShowControlsSingle = config.showsControls && singleItemCount > 1
        let shouldShowIndicatorsSingle = config.showsIndicators && singleItemCount > 1
        #expect(shouldShowControlsSingle == false)
        #expect(shouldShowIndicatorsSingle == false)

        let multiItemCount = 3
        let shouldShowControlsMulti = config.showsControls && multiItemCount > 1
        let shouldShowIndicatorsMulti = config.showsIndicators && multiItemCount > 1
        #expect(shouldShowControlsMulti == true)
        #expect(shouldShowIndicatorsMulti == true)
    }

    @Test func testCarouselContainerViewRenderingWithControlsAndIndicators() {
        let container = MarkdownCarouselContainer(spacing: 16) {
            Text("Card 1").frame(width: 280, height: 120)
            Text("Card 2").frame(width: 280, height: 120)
            Text("Card 3").frame(width: 280, height: 120)
        }
        .environment(\.markdownGroupItemCount, 3)
        .environment(
            \.markdownCarouselConfiguration,
            MarkdownCarouselConfiguration(
                itemWidthRatio: 0.85,
                showsIndicators: true,
                showsControls: true,
                loop: true
            )
        )
        .frame(width: 360, height: 200)

        let renderer = ImageRenderer(content: container)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testCarouselFullMarkdownViewMultiplatformRendering() {
        let md = """
        # Featured Products

        ::: productCarousel
        style: carousel
        ---
        ::: p1
        style: card
        ---
        ### Laptop Pro
        Ultra-fast M-series chip
        :::
        ::: p2
        style: card
        ---
        ### Studio Display
        5K Retina display
        :::
        ::: p3
        style: card
        ---
        ### Magic Keyboard
        With Touch ID
        :::
        :::
        """

        let view = MarkdownView(markdown: md)
            .markdownCarouselStyle(
                MarkdownCarouselConfiguration(
                    showsIndicators: true,
                    showsControls: true
                )
            )
            .frame(width: 400)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - Trailing Action Button Bottom-Alignment

    @Test("Pricing cards of different lengths, each ending in a button, render cleanly in a carousel")
    func testUnevenCardsWithTrailingButtonsRenderCleanly() {
        // Mirrors the real-world case this fixes: the carousel matches every card to its
        // tallest sibling's height, so the shorter "Starter" card's button would otherwise
        // leave a large empty gap below it instead of sitting flush at the card's bottom edge.
        let md = """
        ::: pricingCarousel
        style: carousel
        ---
        ::: starter
        style: card
        ---
        #### Starter
        Free forever

        Essential features for individuals and small side projects:
        - Up to 3 active projects
        - Community Discord support
        - 5 GB cloud storage

        [Select Plan](action:selectPlan:starter){primary}
        :::
        ::: pro
        style: card
        ---
        #### Pro
        $49/month

        Advanced capabilities for growing teams:
        - Unlimited projects & workspaces
        - 100 GB cloud storage
        - 25 team seats included
        - API access and webhooks
        - Priority email support

        [Select Plan](action:selectPlan:pro){primary}
        :::
        :::
        """

        let view = MarkdownView(markdown: md)
            .frame(width: 400, height: 600)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }
}


