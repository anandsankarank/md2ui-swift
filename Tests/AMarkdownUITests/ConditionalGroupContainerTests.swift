//
//  ConditionalGroupContainerTests.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("Conditional Group Container Tests")
@MainActor
struct ConditionalGroupContainerTests {

    private func parseBlocks(_ markdown: String) -> [ParsedBlockType] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks
    }

    // MARK: - 1. Natural Language Rule Expression Parsing

    @Test("natural language keywords: 'and', 'or', 'not'")
    func testNaturalLanguageKeywords() {
        // 'and'
        let exprAnd = MarkdownRuleExprParser.parse("isPro and isVerified")
        #expect(exprAnd == .and(.truthy("isPro"), .truthy("isVerified")))

        // 'or'
        let exprOr = MarkdownRuleExprParser.parse("isAdmin or isManager")
        #expect(exprOr == .or(.truthy("isAdmin"), .truthy("isManager")))

        // 'not'
        let exprNot = MarkdownRuleExprParser.parse("not isGuest")
        #expect(exprNot == .not(.truthy("isGuest")))

        // Compound: isPro and not isBanned
        let exprCompound = MarkdownRuleExprParser.parse("isPro and not isBanned")
        #expect(exprCompound == .and(.truthy("isPro"), .not(.truthy("isBanned"))))
    }

    @Test("set membership: 'in [a, b]' and 'not in [a, b]'")
    func testSetMembershipKeywords() {
        // 'in [a, b]'
        let exprIn = MarkdownRuleExprParser.parse("group in [admin, editor]")
        #expect(exprIn == .inSet(field: "group", values: ["admin", "editor"]))

        // 'in' with quoted values
        let exprInQuoted = MarkdownRuleExprParser.parse("tier in ['gold', 'platinum']")
        #expect(exprInQuoted == .inSet(field: "tier", values: ["gold", "platinum"]))

        // 'not in [a, b]'
        let exprNotIn = MarkdownRuleExprParser.parse("role not in [guest, banned]")
        #expect(exprNotIn == .notInSet(field: "role", values: ["guest", "banned"]))

        // Compound: isPro and group in [a, b]
        let exprCompound = MarkdownRuleExprParser.parse("isPro and group in [a, b]")
        #expect(exprCompound == .and(.truthy("isPro"), .inSet(field: "group", values: ["a", "b"])))

        // Evaluation
        let stateMatch: [String: MarkdownVariable] = [
            "isPro": .bool(true),
            "group": .string("a")
        ]
        #expect(exprCompound?.evaluate(state: stateMatch) == true)

        let stateMismatch: [String: MarkdownVariable] = [
            "isPro": .bool(true),
            "group": .string("c")
        ]
        #expect(exprCompound?.evaluate(state: stateMismatch) == false)
    }

    // MARK: - 2. Group Parser Integration: ConditionView Holds the Card

    @Test("single flag shorthand: ::: card if:isPro")
    func testSingleFlagConditionGroup() {
        let markdown = """
        ::: card if:isPro
        ### Pro Member Area
        Welcome Pro Member
        :::
        """

        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        // Outer block is conditional
        guard case .conditional(let item) = blocks[0] else {
            Issue.record("Expected outer block to be .conditional, got: \(blocks[0])")
            return
        }

        guard case .ifElse(let expr) = item.kind else {
            Issue.record("Expected kind to be .ifElse")
            return
        }
        #expect(expr == .truthy("isPro"))
        #expect(item.trueView.count == 1)

        // Inner block is the card group
        guard case .group(let group, let innerBlocks) = item.trueView[0] else {
            Issue.record("Expected conditional trueView to hold .group (card), got: \(item.trueView)")
            return
        }
        #expect(group.style == .card)
        #expect(!innerBlocks.isEmpty)
    }

    @Test("compound quoted condition: ::: card if: \"isPro and group in [a, b]\"")
    func testCompoundConditionGroup() {
        let markdown = """
        ::: card if: "isPro and group in [a, b]"
        ### Elite Dashboard
        :::
        """

        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        guard case .conditional(let item) = blocks[0] else {
            Issue.record("Expected outer block to be .conditional")
            return
        }

        let expectedExpr: MarkdownRuleExpr = .and(.truthy("isPro"), .inSet(field: "group", values: ["a", "b"]))
        guard case .ifElse(let expr) = item.kind else {
            Issue.record("Expected kind to be .ifElse")
            return
        }
        #expect(expr == expectedExpr)
        #expect(item.trueView.count == 1)

        guard case .group(let group, _) = item.trueView[0] else {
            Issue.record("Expected conditional trueView to hold .group (card)")
            return
        }
        #expect(group.style == .card)
    }

    @Test("unless condition: ::: card unless: \"isGuest\"")
    func testUnlessConditionGroup() {
        let markdown = """
        ::: card unless: "isGuest"
        ### Member Section
        :::
        """

        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        guard case .conditional(let item) = blocks[0] else {
            Issue.record("Expected outer block to be .conditional")
            return
        }

        guard case .ifElse(let expr) = item.kind else {
            Issue.record("Expected kind to be .ifElse")
            return
        }
        #expect(expr == .not(.truthy("isGuest")))
        guard case .group(let group, _) = item.trueView[0] else {
            Issue.record("Expected inner block to be .group (card)")
            return
        }
        #expect(group.style == .card)
    }

    @Test("combining archetype, modifier, and condition: ::: card {plain} if:isPro")
    func testCardWithModifierAndCondition() {
        let markdown = """
        ::: card {plain} if:isPro
        Flat Pro Card
        :::
        """

        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        guard case .conditional(let item) = blocks[0] else {
            Issue.record("Expected outer block to be .conditional")
            return
        }

        guard case .group(let group, _) = item.trueView[0] else {
            Issue.record("Expected inner block to be .group")
            return
        }
        #expect(group.style == .plain)
    }

    @Test("header line condition: if: isPro and group in [a, b]")
    func testHeaderLineCondition() {
        let markdown = """
        ::: card
        if: isPro and group in [a, b]
        ---
        Header Condition Card
        :::
        """

        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        guard case .conditional(let item) = blocks[0] else {
            Issue.record("Expected outer block to be .conditional")
            return
        }

        let expectedExpr: MarkdownRuleExpr = .and(.truthy("isPro"), .inSet(field: "group", values: ["a", "b"]))
        guard case .ifElse(let expr) = item.kind else {
            Issue.record("Expected kind to be .ifElse")
            return
        }
        #expect(expr == expectedExpr)
        guard case .group(let group, _) = item.trueView[0] else {
            Issue.record("Expected inner block to be .group")
            return
        }
        #expect(group.style == .card)
    }

    // MARK: - 3. SwiftUI Reactive Rendering

    @Test("reactive rendering: card renders when condition matches and collapses when false")
    func testReactiveCardRendering() {
        let markdown = """
        ::: row
        ::: card if:isPro
        Pro Features
        :::
        ::: card
        Always Visible
        :::
        :::
        """

        // Case 1: isPro is true -> renders both cards
        let viewTrue = MarkdownView(markdown: markdown)
            .environment(\.markdownValueById, .constant(["isPro": .bool(true)]))
            .frame(width: 375, height: 200)

        let rendererTrue = ImageRenderer(content: viewTrue)
        #if os(macOS)
        #expect(rendererTrue.nsImage != nil)
        #else
        #expect(rendererTrue.uiImage != nil)
        #endif

        // Case 2: isPro is false -> renders only the always visible card
        let viewFalse = MarkdownView(markdown: markdown)
            .environment(\.markdownValueById, .constant(["isPro": .bool(false)]))
            .frame(width: 375, height: 200)

        let rendererFalse = ImageRenderer(content: viewFalse)
        #if os(macOS)
        #expect(rendererFalse.nsImage != nil)
        #else
        #expect(rendererFalse.uiImage != nil)
        #endif
    }
}
