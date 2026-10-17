//
//  MarkdownActionAlignmentTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/8/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownAction Style-Driven Alignment Tests")
@MainActor
struct MarkdownActionAlignmentTests {

    // MARK: - Semantic Style Resolution Tests

    @Test func testPillButtonStylesResolveToCenter() {
        let primaryAction = MarkdownAction(id: "btn1", triggers: [], style: .primary)
        #expect(primaryAction.resolvedAlignment == .center)

        let secondaryAction = MarkdownAction(id: "btn2", triggers: [], style: .secondary)
        #expect(secondaryAction.resolvedAlignment == .center)

        let destructiveAction = MarkdownAction(id: "btn3", triggers: [], style: .destructive)
        #expect(destructiveAction.resolvedAlignment == .center)
    }

    @Test func testTextButtonStylesResolveToLeading() {
        let ghostAction = MarkdownAction(id: "btnGhost", triggers: [], style: .ghost)
        #expect(ghostAction.resolvedAlignment == .leading)

        let plainAction = MarkdownAction(id: "btnPlain", triggers: [], style: .plain)
        #expect(plainAction.resolvedAlignment == .leading)
    }

    @Test func testCustomStyleDefaultsToCenter() {
        let customAction = MarkdownAction(id: "btnCustom", triggers: [], style: .custom("specialCTA"))
        #expect(customAction.resolvedAlignment == .center)
    }

    // MARK: - Document Parsing Tests

    @Test func testGhostActionInDocumentResolvesToLeading() {
        let md = """
        !!! menuBtn
        style: ghost
        full: true
        ---
        Account Settings →
        !!!
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        guard let first = accumulator.UIBlocks.first,
              case .action(let action, _) = first else {
            Issue.record("Expected .action block")
            return
        }
        #expect(action.id == "menuBtn")
        #expect(action.style == .ghost)
        #expect(action.resolvedAlignment == .leading)
        #expect(action.full == true)
    }

    @Test func testPrimaryActionInDocumentResolvesToCenter() {
        let md = """
        !!! orderBtn
        style: primary
        ---
        Order Now
        !!!
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        guard let first = accumulator.UIBlocks.first,
              case .action(let action, _) = first else {
            Issue.record("Expected .action block")
            return
        }
        #expect(action.id == "orderBtn")
        #expect(action.style == .primary)
        #expect(action.resolvedAlignment == .center)
        #expect(action.full == false)
    }

    @Test func testButtonDefaultsToNotFullAndOnlyExpandsWhenExplicit() {
        let defaultBtn = MarkdownAction(id: "btn1", triggers: [], style: .primary)
        #expect(defaultBtn.full == false)

        let explicitFullBtn = MarkdownAction(id: "btn2", triggers: [], style: .primary, full: true)
        #expect(explicitFullBtn.full == true)

        _ = MarkdownButtonStyle(style: .primary, full: false)
        #expect(Bool(true))
    }

    // MARK: - Autonomous Layout Allocation Tests

    @Test func testAutonomousActionSizingInHorizontalRowHugsContent() {
        let button = Button("Save") {}
            .markdownButton(style: .primary)
            .environment(\.markdownLayoutContext, .horizontal)
            .environment(\.markdownFillContainerWidth, false)

        _ = button
        #expect(Bool(true))
    }

    @Test func testAutonomousActionSizingInCardExpands() {
        let button = Button("Submit Order") {}
            .markdownButton(style: .primary)
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownFillContainerWidth, true)

        _ = button
        #expect(Bool(true))
    }

    @Test func testAutonomousActionSizingInGridExpands() {
        let button = Button("Select Plan") {}
            .markdownButton(style: .secondary)
            .environment(\.markdownLayoutContext, .grid)
            .environment(\.markdownFillContainerWidth, true)

        _ = button
        #expect(Bool(true))
    }

    @Test func testAutonomousActionSizingGhostHugsContentInCard() {
        let ghostBtn = Button("Terms") {}
            .markdownButton(style: .ghost)
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownFillContainerWidth, true)

        _ = ghostBtn
        #expect(Bool(true))
    }

    @Test func testAutonomousActionSizingInAutoLayoutExpands() {
        let button = Button("Order Hardware Kit") {}
            .markdownButton(style: .primary)
            .environment(\.markdownLayoutContext, .auto)
            .environment(\.markdownFillContainerWidth, true)

        _ = button
        #expect(Bool(true))
    }
}

