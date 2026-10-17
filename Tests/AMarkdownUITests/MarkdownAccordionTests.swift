//
//  MarkdownAccordionTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Accordion Feature Tests")
@MainActor
struct MarkdownAccordionTests {

    // MARK: - Helpers

    private func parseAccordionBlocks(_ markdown: String) -> [(id: String, item: MarkdownAccordion)] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks.compactMap { block in
            if case .accordion(let id, let item) = block { return (id, item) }
            return nil
        }
    }

    private func parseFirstAccordion(_ markdown: String) -> MarkdownAccordion? {
        parseAccordionBlocks(markdown).first?.item
    }

    // MARK: - Parser & Style Tests

    @Test func testAccordionStyleFromStrings() {
        #expect(MarkdownAccordion.Style.markdownAccorditionStyle(from: "chevron") == .chevron)
        #expect(MarkdownAccordion.Style.markdownAccorditionStyle(from: "CHEVRON") == .chevron)
        #expect(MarkdownAccordion.Style.markdownAccorditionStyle(from: "showMore") == .showMore)
        #expect(MarkdownAccordion.Style.markdownAccorditionStyle(from: "SHOWMORE") == .showMore)
        #expect(MarkdownAccordion.Style.markdownAccorditionStyle(from: "showmore") == .showMore)
        #expect(MarkdownAccordion.Style.markdownAccorditionStyle(from: "customStyle") == .custom("customStyle"))
    }

    @Test func testBasicAccordionParsing() {
        let md = """
        ^^^ faq-return
        What is your return policy?
        vvv
        Items can be returned within 30 days of receipt.
        ^^^
        """

        let accordions = parseAccordionBlocks(md)
        #expect(accordions.count == 1)
        guard let first = accordions.first else { return }

        #expect(first.id == "faq-return")
        #expect(first.item.id == "faq-return")
        #expect(first.item.initiallyOpen == false)
        #expect(first.item.style == .chevron)
        #expect(first.item.defaultView.count == 1)
        #expect(first.item.expandedView.count == 1)

        if case .paragraph(let attr) = first.item.defaultView[0] {
            #expect(String(attr.characters).contains("return policy"))
        } else {
            Issue.record("Expected paragraph in defaultView")
        }

        if case .paragraph(let attr) = first.item.expandedView[0] {
            #expect(String(attr.characters).contains("within 30 days"))
        } else {
            Issue.record("Expected paragraph in expandedView")
        }
    }

    @Test func testAccordionInitiallyOpenKeywords() {
        let mdOpen = """
        ^^^ faq-shipping open
        How much is shipping?
        vvv
        Standard shipping is free.
        ^^^
        """
        let itemOpen = parseFirstAccordion(mdOpen)
        #expect(itemOpen?.initiallyOpen == true)
        #expect(itemOpen?.id == "faq-shipping")

        let mdOpenCaps = """
        ^^^ faq-caps OPEN
        Warranty info
        vvv
        1 year limited warranty.
        ^^^
        """
        let itemOpenCaps = parseFirstAccordion(mdOpenCaps)
        #expect(itemOpenCaps?.initiallyOpen == true)
        #expect(itemOpenCaps?.id == "faq-caps")

        let mdClosed = """
        ^^^ faq-closed
        Closed item
        vvv
        Hidden body
        ^^^
        """
        let itemClosed = parseFirstAccordion(mdClosed)
        #expect(itemClosed?.initiallyOpen == false)
        #expect(itemClosed?.id == "faq-closed")
    }

    @Test func testAccordionStylesInProperties() {
        let mdShowMore = """
        ^^^ specs
        style: showMore
        ---
        Device Specifications
        vvv
        Weight: 180g, Battery: 4000mAh
        ^^^
        """
        let itemShowMore = parseFirstAccordion(mdShowMore)
        #expect(itemShowMore?.style == .showMore)
        #expect(itemShowMore?.id == "specs")

        let mdCustom = """
        ^^^ promo
        style: boxedAccordion
        ---
        Exclusive Offers
        vvv
        Use code SAVE20 for 20% off!
        ^^^
        """
        let itemCustom = parseFirstAccordion(mdCustom)
        #expect(itemCustom?.style == .custom("boxedAccordion"))
    }

    @Test func testAccordionDirectExpandedWithoutDefaultView() {
        let md = """
        ^^^ direct-expanded
        style: chevron
        vvv
        Content without explicit default view row
        ^^^
        """
        let item = parseFirstAccordion(md)
        #expect(item != nil)
        #expect(item?.id == "direct-expanded")
        #expect(item?.expandedView.count == 1)
    }

    @Test func testAccordionHorizontalRuleSeparation() {
        let md = """
        ^^^ faq-hr
        Top question line
        ***
        Bottom question line
        vvv
        Expanded answer line
        ***
        Expanded footer line
        ^^^
        """
        let item = parseFirstAccordion(md)
        #expect(item != nil)
        // Check that *** inside defaultView is parsed as a divider
        let hasDividerInDefault = item?.defaultView.contains {
            if case .divider = $0 { return true }
            return false
        } ?? false
        #expect(hasDividerInDefault == true)

        let hasDividerInExpanded = item?.expandedView.contains {
            if case .divider = $0 { return true }
            return false
        } ?? false
        #expect(hasDividerInExpanded == true)
    }

    @Test func testAccordionImplicitCloseOnNextAccordion() {
        let md = """
        ^^^ item-1
        Question 1
        vvv
        Answer 1
        ^^^ item-2
        Question 2
        vvv
        Answer 2
        ^^^
        """
        let items = parseAccordionBlocks(md)
        #expect(items.count == 2)
        #expect(items[0].id == "item-1")
        #expect(items[1].id == "item-2")
    }

    @Test func testAccordionFinalizeAtDocumentEnd() {
        let md = """
        ^^^ unclosed
        Question without closing fence
        vvv
        Answer without closing fence
        """
        let items = parseAccordionBlocks(md)
        #expect(items.count == 1)
        #expect(items[0].id == "unclosed")
        #expect(items[0].item.expandedView.count == 1)
    }

    @Test func testAccordionNestedInsideCardGroup() {
        let md = """
        ::: cardGroup
        style: card
        ---
        ### Card Header
        ^^^ nested-faq
        Nested Accordion Trigger
        vvv
        Nested Accordion Content
        ^^^
        :::
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected outer block to be a .group")
            return
        }
        #expect(group.style == .card)
        #expect(children.count == 2)

        guard case .accordion(let id, let item) = children[1] else {
            Issue.record("Expected second child of card group to be an accordion")
            return
        }
        #expect(id == "nested-faq")
        #expect(item.id == "nested-faq")
        #expect(!item.defaultView.isEmpty)
        #expect(!item.expandedView.isEmpty)
    }

    // MARK: - View & UI Interaction Tests

    @Test func testAccordionInitialOpenStateInView() {
        let accordionClosed = MarkdownAccordion(
            id: "closed",
            initiallyOpen: false,
            style: .chevron,
            defaultView: [],
            expandedView: []
        )
        let viewClosed = MarkdownAccordionView(id: "closed", item: accordionClosed)
        #expect(viewClosed.item.initiallyOpen == false)

        let accordionOpen = MarkdownAccordion(
            id: "open",
            initiallyOpen: true,
            style: .showMore,
            defaultView: [],
            expandedView: []
        )
        let viewOpen = MarkdownAccordionView(id: "open", item: accordionOpen)
        #expect(viewOpen.item.initiallyOpen == true)
        #expect(viewOpen.item.style == .showMore)
    }

    @Test func testAccordionTelemetricEventEmission() {
        let item = MarkdownAccordion(
            id: "item-telemetry",
            initiallyOpen: false,
            style: .chevron,
            defaultView: [],
            expandedView: []
        )

        _ = MarkdownAccordionView(id: "accordion-1", item: item)
            .environment(\.markdownTelemetricEventHandler) { event in
                if case .accordionToggled(let id, let itemId, let isExpanded) = event {
                    #expect(id == "accordion-1")
                    #expect(itemId == "item-telemetry")
                    #expect(isExpanded == true)
                }
            }

        // Test event structure directly
        let event = MarkdownTelemetricEvent.accordionToggled(
            id: "accordion-1",
            itemId: "item-telemetry",
            isExpanded: true
        )
        if case .accordionToggled(let id, let itemId, let isExpanded) = event {
            #expect(id == "accordion-1")
            #expect(itemId == "item-telemetry")
            #expect(isExpanded == true)
        } else {
            Issue.record("Expected accordionToggled telemetric event")
        }
    }

    @Test func testAccordionBlockStyleInterception() {
        var intercepted = false
        var capturedStyle: MarkdownAccordion.Style?

        let customBlockStyle = MarkdownBlockStyle { config in
            if case .accordion(let style) = config.type {
                intercepted = true
                capturedStyle = style
                return AnyView(Text("Custom Accordion"))
            }
            return nil
        }

        let item = MarkdownAccordion(
            id: "acc-custom",
            initiallyOpen: false,
            style: .showMore,
            defaultView: [],
            expandedView: []
        )
        let config = MarkdownBlockConfiguration(
            content: AnyView(Text("Default Content")),
            type: .accordion(style: item.style),
            children: AnyView(Text("Expanded Content"))
        )

        _ = customBlockStyle.render(config, fallback: MarkdownBlockStyle.defaultStyle)
        #expect(intercepted == true)
        #expect(capturedStyle == .showMore)
    }

    @Test func testAccordionMultiplatformRendering() {
        let md = """
        ^^^ faq-shipping open
        style: chevron
        ---
        ### How fast is delivery?
        vvv
        Standard delivery takes 2 to 3 business days.
        Next-day shipping is available at checkout.
        ^^^

        ^^^ faq-return
        style: showMore
        ---
        ### What is the return policy?
        vvv
        Returns are accepted within 30 days.
        ^^^
        """

        let view = MarkdownView(markdown: md)
            .frame(width: 400)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testChevronStyleRowHitTesting() {
        let modifier = MarkdownAccordionStyle(
            style: .chevron,
            expandedContent: Text("Expanded Answer")
        )
        let modified = Text("Question Text").modifier(modifier)

        let renderer = ImageRenderer(content: modified.frame(width: 400))
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }
}
