//
//  MarkdownConditionalViewTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI ConditionalView Feature Tests")
@MainActor
struct MarkdownConditionalViewTests {

    // MARK: - Helpers

    private func parseConditionalBlocks(_ markdown: String) -> [MarkdownConditional] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks.compactMap { block in
            if case .conditional(let item) = block { return item }
            return nil
        }
    }

    private func parseFirstConditional(_ markdown: String) -> MarkdownConditional? {
        parseConditionalBlocks(markdown).first
    }

    // MARK: - Parser & Accumulator Tests

    @Test func testSingleBranchConditionalParsing() {
        let md = """
        ||| isVip
        ### VIP Lounge
        Welcome to the premium member lounge!
        |||
        """

        let item = parseFirstConditional(md)
        #expect(item != nil)
        #expect(item?.trueView.count == 2)
        #expect(item?.falseView.isEmpty == true)
        #expect(item?.expr == .truthy("isVip"))
    }

    @Test func testTwoBranchWithElseParsing() {
        let md = """
        ||| status=active
        Account is active and verified.
        else:
        Account suspended or pending.
        |||
        """

        let item = parseFirstConditional(md)
        #expect(item != nil)
        #expect(item?.trueView.count == 1)
        #expect(item?.falseView.count == 1)
        #expect(item?.expr == .equals(field: "status", value: "active"))

        if case .paragraph(let attr) = item?.trueView[0] {
            #expect(String(attr.characters).contains("active and verified"))
        } else {
            Issue.record("Expected paragraph in trueView")
        }

        if case .paragraph(let attr) = item?.falseView[0] {
            #expect(String(attr.characters).contains("suspended or pending"))
        } else {
            Issue.record("Expected paragraph in falseView")
        }
    }

    @Test func testNestedConditionalsParsing() {
        let md = """
        ||| tier=gold
        Gold Tier Reward
        else:
        ||| tier=silver
        Silver Tier Reward
        else:
        Bronze Tier Reward
        |||
        |||
        """

        let conditionals = parseConditionalBlocks(md)
        #expect(conditionals.count == 1)
        guard let outer = conditionals.first else { return }

        #expect(outer.expr == .equals(field: "tier", value: "gold"))
        #expect(outer.trueView.count == 1)
        #expect(outer.falseView.count == 1)

        guard case .conditional(let inner) = outer.falseView[0] else {
            Issue.record("Expected inner block of falseView to be a nested conditional")
            return
        }
        #expect(inner.expr == .equals(field: "tier", value: "silver"))
        #expect(inner.trueView.count == 1)
        #expect(inner.falseView.count == 1)
    }

    // MARK: - Rule Expression Evaluation Tests

    @Test func testRuleExprTruthyEvaluation() {
        let expr = MarkdownRuleExpr.truthy("flag")

        #expect(expr.evaluate(state: ["flag": .bool(true)]) == true)
        #expect(expr.evaluate(state: ["flag": .bool(false)]) == false)
        #expect(expr.evaluate(state: [:]) == false)
        #expect(expr.evaluate(state: ["flag": .string("hello")]) == true)
        #expect(expr.evaluate(state: ["flag": .string("")]) == false)
        #expect(expr.evaluate(state: ["flag": .array(["item1"])]) == true)
        #expect(expr.evaluate(state: ["flag": .array([])]) == false)
    }

    @Test func testRuleExprEqualityAndInequality() {
        let eq = MarkdownRuleExpr.equals(field: "role", value: "admin")
        #expect(eq.evaluate(state: ["role": .string("admin")]) == true)
        #expect(eq.evaluate(state: ["role": .string("guest")]) == false)
        #expect(eq.evaluate(state: [:]) == false)

        let neq = MarkdownRuleExpr.notEquals(field: "role", value: "admin")
        #expect(neq.evaluate(state: ["role": .string("guest")]) == true)
        #expect(neq.evaluate(state: ["role": .string("admin")]) == false)
        #expect(neq.evaluate(state: [:]) == true)
    }

    @Test func testRuleExprNumericComparisons() {
        let gt = MarkdownRuleExpr.numericGT(field: "score", rhs: "50")
        #expect(gt.evaluate(state: ["score": .number(75)]) == true)
        #expect(gt.evaluate(state: ["score": .number(50)]) == false)
        #expect(gt.evaluate(state: ["score": .number(25)]) == false)

        let lte = MarkdownRuleExpr.numericLTE(field: "score", rhs: "50")
        #expect(lte.evaluate(state: ["score": .number(50)]) == true)
        #expect(lte.evaluate(state: ["score": .number(25)]) == true)
        #expect(lte.evaluate(state: ["score": .number(75)]) == false)
    }

    @Test func testRuleExprInSetMembership() {
        let inSet = MarkdownRuleExpr.inSet(field: "plan", values: ["monthly", "annual"])
        #expect(inSet.evaluate(state: ["plan": .string("monthly")]) == true)
        #expect(inSet.evaluate(state: ["plan": .string("annual")]) == true)
        #expect(inSet.evaluate(state: ["plan": .string("lifetime")]) == false)
        #expect(inSet.evaluate(state: [:]) == false)
    }

    @Test func testRuleExprCompoundLogicalOperators() {
        let andExpr = MarkdownRuleExpr.and(
            .truthy("isSubscribed"),
            .equals(field: "tier", value: "pro")
        )
        #expect(andExpr.evaluate(state: ["isSubscribed": .bool(true), "tier": .string("pro")]) == true)
        #expect(andExpr.evaluate(state: ["isSubscribed": .bool(false), "tier": .string("pro")]) == false)
        #expect(andExpr.evaluate(state: ["isSubscribed": .bool(true), "tier": .string("basic")]) == false)

        let orExpr = MarkdownRuleExpr.or(
            .truthy("hasCoupon"),
            .truthy("isFreeTrial")
        )
        #expect(orExpr.evaluate(state: ["hasCoupon": .bool(true)]) == true)
        #expect(orExpr.evaluate(state: ["isFreeTrial": .bool(true)]) == true)
        #expect(orExpr.evaluate(state: [:]) == false)

        let notExpr = MarkdownRuleExpr.not(.truthy("isBanned"))
        #expect(notExpr.evaluate(state: [:]) == true)
        #expect(notExpr.evaluate(state: ["isBanned": .bool(false)]) == true)
        #expect(notExpr.evaluate(state: ["isBanned": .bool(true)]) == false)
    }

    // MARK: - View & Reactivity Tests

    @Test func testConditionalViewRendersTrueAndFalseBranches() {
        let item = MarkdownConditional(
            id: "testCond",
            expr: .equals(field: "theme", value: "dark"),
            trueView: [.header(level: 2, text: AttributedString("Dark Mode Enabled"))],
            falseView: [.header(level: 2, text: AttributedString("Light Mode Enabled"))]
        )

        let darkState: [String: MarkdownVariable] = ["theme": .string("dark")]
        let lightState: [String: MarkdownVariable] = ["theme": .string("light")]

        #expect(item.expr.evaluate(state: darkState) == true)
        #expect(item.expr.evaluate(state: lightState) == false)
    }

    @Test func testConditionalViewEmptyWhenConditionFailsWithoutElse() {
        let item = MarkdownConditional(
            id: "singleCond",
            expr: .truthy("showNotification"),
            trueView: [.paragraph(text: AttributedString("You have a message!"))],
            falseView: []
        )

        let inactiveState: [String: MarkdownVariable] = ["showNotification": .bool(false)]
        #expect(item.expr.evaluate(state: inactiveState) == false)
        #expect(item.falseView.isEmpty == true)
    }

    @Test func testConditionalInteractiveStateToggle() async {
        let md = """
        ||| isVisible
        ### Secret Content
        This content is conditionally unlocked.
        else:
        ### Locked Content
        Click unlock to view.
        |||
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        guard let conditional = accumulator.UIBlocks.compactMap({ block -> MarkdownConditional? in
            if case .conditional(let item) = block { return item }
            return nil
        }).first else {
            Issue.record("Expected conditional block")
            return
        }

        var values: [String: MarkdownVariable] = [:]

        // Initially false (missing key) -> renders falseView
        #expect(conditional.expr.evaluate(state: values) == false)

        // Simulate action: toggleState("isVisible")
        values["isVisible"] = .bool(true)
        #expect(conditional.expr.evaluate(state: values) == true)

        // Simulate action: toggleState("isVisible") back
        values["isVisible"] = .bool(false)
        #expect(conditional.expr.evaluate(state: values) == false)
    }

    @Test func testConditionalMultiplatformRendering() {
        let md = """
        # Account Dashboard

        ||| isGoldMember
        ::: card
        ### Welcome, Gold Member!
        Enjoy your 20% discount on all store items.
        :::
        else:
        ::: card
        ### Standard Membership
        Upgrade to Gold today for exclusive benefits.
        :::
        |||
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
}
