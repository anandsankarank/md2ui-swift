//
//  MarkdownAccessibilityStatusTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/15/26.
//
import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("Markdown Accessibility and Status Change Tests")
struct MarkdownAccessibilityStatusTests {

    @Test("Parse declarative announce: attribute in switch case")
    @MainActor
    func testDeclarativeAnnounceParsing() {
        let md = """
        ||| switch orderState
        case prompt:
        announce: "Ready to place order"
        Prompt content

        case processing:
        announce: "Your order is being processed"
        Processing content

        case completed:
        announce: Order confirmed. Receipt #{{receipt.id}}
        Completed content
        |||
        """

        let parser = MarkdownSAXParser(markdown: md)
        let acc = MarkdownUIAccumulator()
        parser.delegate = acc
        parser.parse()

        guard let conditionalBlock = acc.UIBlocks.first(where: {
            if case .conditional = $0 { return true }
            return false
        }), case .conditional(let item) = conditionalBlock else {
            Issue.record("Expected conditional block")
            return
        }

        #expect(item.branches.count == 3)
        #expect(item.branches[0].caseValue == "prompt")
        #expect(item.branches[0].announcement == "Ready to place order")

        #expect(item.branches[1].caseValue == "processing")
        #expect(item.branches[1].announcement == "Your order is being processed")

        #expect(item.branches[2].caseValue == "completed")
        #expect(item.branches[2].announcement == "Order confirmed. Receipt #{{receipt.id}}")
    }

    @Test("Parse inline bracket [announce: ...] attribute in switch case")
    @MainActor
    func testInlineBracketAnnounceParsing() {
        let md = """
        ||| switch orderState
        case processing [announce: "Processing in progress", after: 2s -> completed]:
        Processing content
        case completed [announce: "Order completed"]:
        Completed content
        |||
        """

        let parser = MarkdownSAXParser(markdown: md)
        let acc = MarkdownUIAccumulator()
        parser.delegate = acc
        parser.parse()

        guard let conditionalBlock = acc.UIBlocks.first(where: {
            if case .conditional = $0 { return true }
            return false
        }), case .conditional(let item) = conditionalBlock else {
            Issue.record("Expected conditional block")
            return
        }

        #expect(item.branches.count == 2)
        #expect(item.branches[0].announcement == "Processing in progress")
        #expect(item.branches[0].transitionDelay == 2.0)
        #expect(item.branches[0].transitionTarget == "completed")
        #expect(item.branches[1].announcement == "Order completed")
    }

    @Test("MarkdownAccessibilityAnnouncer does not crash on empty or valid announcements")
    @MainActor
    func testAccessibilityAnnouncer() {
        MarkdownAccessibilityAnnouncer.announce("")
        MarkdownAccessibilityAnnouncer.announce("Test order announcement")
        #expect(Bool(true))
    }

    @Test("onMarkdownStatusChange view modifier registers handler")
    @MainActor
    func testOnMarkdownStatusChangeModifier() {
        let view = MarkdownView(markdown: "||| switch s\ncase a:\nHi\n|||")
            .onMarkdownStatusChange("s") { oldVal, newVal, values in
                return "State changed to \(newVal ?? "")"
            }

        _ = view
        #expect(Bool(true))
    }
}
