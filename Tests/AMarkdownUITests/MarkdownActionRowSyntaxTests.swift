//
//  MarkdownActionRowSyntaxTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/15/26.
//

import Testing
import Foundation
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

@Suite("Single-Line Multi-Action Row & Golden Rules Tests")
struct MarkdownActionRowSyntaxTests {

    // MARK: - 1. Split / Space-Between Rows ([Cancel]{ghost} ... [Confirm]{primary})

    @Test("Split row generates .row with leading action, spacer, and trailing action")
    @MainActor
    func testSplitActionRow() {
        let markdown = "[Cancel](action:cancel){ghost} ... [Confirm](action:confirm){primary}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected top-level group block")
            return
        }

        #expect(group.style == .row)
        #expect(children.count == 3)

        // First button: Cancel (ghost)
        guard case .action(let cancelAction, _) = children[0] else {
            Issue.record("Expected first child to be action")
            return
        }
        #expect(cancelAction.rawBody == "Cancel")
        #expect(cancelAction.style == .ghost)

        // Middle spacer: Spacer(minLength: 0)
        guard case .group(let spacerGroup, let spacerChildren) = children[1] else {
            Issue.record("Expected middle child to be spacer group")
            return
        }
        #expect(spacerGroup.style == .spacer)
        #expect(spacerChildren.isEmpty)

        // Third button: Confirm (primary)
        guard case .action(let confirmAction, _) = children[2] else {
            Issue.record("Expected third child to be action")
            return
        }
        #expect(confirmAction.rawBody == "Confirm")
        #expect(confirmAction.style == .primary)
    }

    // MARK: - 2. Centered Action Rows (... [Yes] [No] ...)

    @Test("Centered row with dots on both ends creates leading and trailing spacers")
    @MainActor
    func testCenteredActionRow() {
        let markdown = "... [Yes] [No] ..."
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected top-level group block")
            return
        }

        #expect(group.style == .row)
        #expect(children.count == 4)

        // Child 0: Leading spacer
        if case .group(let g, _) = children[0] {
            #expect(g.style == .spacer)
        } else {
            Issue.record("Expected leading spacer")
        }

        // Child 1: Yes button
        if case .action(let a, _) = children[1] {
            #expect(a.rawBody == "Yes")
        } else {
            Issue.record("Expected Yes action")
        }

        // Child 2: No button
        if case .action(let a, _) = children[2] {
            #expect(a.rawBody == "No")
        } else {
            Issue.record("Expected No action")
        }

        // Child 3: Trailing spacer
        if case .group(let g, _) = children[3] {
            #expect(g.style == .spacer)
        } else {
            Issue.record("Expected trailing spacer")
        }
    }

    @Test("Centered row with equal operator (... [Yes] = [No] ...) centers buttons")
    @MainActor
    func testCenteredActionRowWithEqual() {
        let markdown = "... [Yes] = [No] ..."
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected top-level group block")
            return
        }

        #expect(group.style == .row)
        #expect(children.count == 4)

        if case .group(let g, _) = children[0] { #expect(g.style == .spacer) }
        if case .action(let a, _) = children[1] { #expect(a.rawBody == "Yes") }
        if case .action(let a, _) = children[2] { #expect(a.rawBody == "No") }
        if case .group(let g, _) = children[3] { #expect(g.style == .spacer) }
    }

    // MARK: - 3. Trailing Alignment (... [Submit]{primary})

    @Test("Trailing button with leading dots creates leading spacer and button")
    @MainActor
    func testTrailingAction() {
        let markdown = "... [Submit Application](action:submit){primary}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected top-level group block")
            return
        }

        #expect(group.style == .row)
        #expect(children.count == 2)

        if case .group(let g, _) = children[0] {
            #expect(g.style == .spacer)
        } else {
            Issue.record("Expected leading spacer")
        }

        if case .action(let a, _) = children[1] {
            #expect(a.rawBody == "Submit Application")
            #expect(a.style == .primary)
        } else {
            Issue.record("Expected submit action")
        }
    }

    // MARK: - 4. Leading Cluster ([Save]{secondary} [Publish]{primary})

    @Test("Multiple adjacent buttons create a leading .row group")
    @MainActor
    func testLeadingActionCluster() {
        let markdown = "[Save Draft](action:draft){secondary} [Publish Now](action:publish){primary}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected top-level group block")
            return
        }

        #expect(group.style == .row)
        #expect(children.count == 2)

        if case .action(let a, _) = children[0] {
            #expect(a.rawBody == "Save Draft")
            #expect(a.style == .secondary)
        }
        if case .action(let a, _) = children[1] {
            #expect(a.rawBody == "Publish Now")
            #expect(a.style == .primary)
        }
    }

    // MARK: - 5. Equal Flex-Grow ([Decline] = [Accept])

    @Test("Equal operator between buttons creates .auto group for 50/50 flex-grow")
    @MainActor
    func testEqualFlexGrowRow() {
        let markdown = "[Decline] = [Accept]{primary}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected top-level group block")
            return
        }

        #expect(group.style == .auto)
        #expect(children.count == 2)

        if case .action(let a, _) = children[0] {
            #expect(a.rawBody == "Decline")
        }
        if case .action(let a, _) = children[1] {
            #expect(a.rawBody == "Accept")
            #expect(a.style == .primary)
        }
    }

    // MARK: - 6. Attribute Shorthands and Modifiers

    @Test("Attributes support shorthand style and confirmation modifier")
    @MainActor
    func testActionShorthandAndModifiers() {
        let markdown = "[Delete Account]{destructive confirm:\"Are you sure?\"} ... [Cancel]{ghost}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected top-level group block")
            return
        }

        #expect(group.style == .row)
        #expect(children.count == 3)

        if case .action(let a, _) = children[0] {
            #expect(a.style == .destructive)
            #expect(a.attributes["confirm"] == "Are you sure?")
        }
        if case .group(let g, _) = children[1] {
            #expect(g.style == .spacer)
        }
        if case .action(let a, _) = children[2] {
            #expect(a.style == .ghost)
        }
    }

    // MARK: - 7. Rule 1: Isolation from Standard Prose

    @Test("Prose paragraph with ellipsis and links is NOT treated as an action row")
    @MainActor
    func testParagraphProseNotHijacked() {
        let markdown = "Please wait ... [Click here](https://example.com) to continue reading."
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .paragraph = blocks[0] else {
            Issue.record("Expected paragraph, but got: \(blocks[0])")
            return
        }
    }

    @Test("Two consecutive external web links without action schemes are treated as paragraph")
    @MainActor
    func testConsecutiveWebLinksTreatedAsParagraph() {
        let markdown = "[Google](https://google.com) [Apple](https://apple.com)"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .paragraph = blocks[0] else {
            Issue.record("Expected paragraph for external web links")
            return
        }
    }

    // MARK: - 8. Single Standalone Action Unwrapped

    @Test("Single standalone action remains unwrapped top-level .action block")
    @MainActor
    func testSingleActionUnwrapped() {
        let markdown = "[Submit](action:submit){primary}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .action(let a, _) = blocks[0] else {
            Issue.record("Expected single top-level action block")
            return
        }
        #expect(a.rawBody == "Submit")
        #expect(a.style == .primary)
    }

    // MARK: - 9. Panel Reference in Action Row

    @Test("Panel reference inside multi-action row sets referencedPanelId")
    @MainActor
    func testPanelReferenceInActionRow() {
        let markdown = "[>>>cardPanel](action:view) ... [Close]{ghost}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected group block")
            return
        }

        #expect(group.style == .row)
        if case .action(let a, _) = children[0] {
            #expect(a.referencedPanelId == "cardPanel")
        } else {
            Issue.record("Expected panel action")
        }
    }

    // MARK: - 10. Action Link Label Content & Hero Rendering

    @Test("Action links in row generate child paragraph blocks with label text")
    @MainActor
    func testActionLinksGenerateChildParagraphs() {
        let markdown = "[Live Metrics](event:liveMetrics){secondary} ... [Export Executive Brief](event:exportBrief){primary}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected group block")
            return
        }
        #expect(group.style == .row)
        #expect(children.count == 3)

        // First action: Live Metrics
        guard case .action(let liveAction, let liveBlocks) = children[0] else {
            Issue.record("Expected first child to be action")
            return
        }
        #expect(liveAction.style == .secondary)
        #expect(liveBlocks.count == 1)
        if case .paragraph(let text) = liveBlocks[0] {
            #expect(String(text.characters).contains("Live Metrics"))
        } else {
            Issue.record("Expected child block of liveAction to be paragraph")
        }

        // Second: spacer
        guard case .group(let spacerGroup, _) = children[1] else {
            Issue.record("Expected second child to be spacer")
            return
        }
        #expect(spacerGroup.style == .spacer)

        // Third action: Export Executive Brief
        guard case .action(let exportAction, let exportBlocks) = children[2] else {
            Issue.record("Expected third child to be action")
            return
        }
        #expect(exportAction.style == .primary)
        #expect(exportBlocks.count == 1)
        if case .paragraph(let text) = exportBlocks[0] {
            #expect(String(text.characters).contains("Export Executive Brief"))
        } else {
            Issue.record("Expected child block of exportAction to be paragraph")
        }
    }

    @Test("Hero with action row renders cleanly in MarkdownView")
    @MainActor
    func testHeroWithActionRowRendersCleanly() {
        let markdown = """
        ::: hero
        # CloudPulse Analytics
        Real-time telemetry, executive KPI indicators, and rapid single-line operational action controls.

        [Live Metrics](event:liveMetrics){secondary} ... [Export Executive Brief](event:exportBrief){primary}
        :::
        """
        let view = MarkdownView(markdown: markdown)
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        hosting.layoutSubtreeIfNeeded()
        #expect(hosting.frame.width == 800)
        #else
        let hosting = UIHostingController(rootView: view)
        hosting.view.frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        hosting.view.layoutIfNeeded()
        #expect(hosting.view.frame.width == 800)
        #endif
    }

    @Test("Card with split button bar renders cleanly at mobile width")
    @MainActor
    func testCardWithSplitButtonBarAtMobileWidth() {
        let markdown = """
        ::: card
        ### Scheduled Cluster Maintenance
        Database vacuum and cross-region replica synchronization scheduled for **02:00 UTC**.

        ---

        [Reschedule Window](event:reschedule){ghost} ... [Approve Maintenance](event:approve){primary}
        :::
        """
        let view = MarkdownView(markdown: markdown)
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(x: 0, y: 0, width: 393, height: 800)
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.fittingSize
        #expect(size.height > 0)
        #else
        let hosting = UIHostingController(rootView: view)
        hosting.view.frame = CGRect(x: 0, y: 0, width: 393, height: 800)
        hosting.view.layoutIfNeeded()
        let size = hosting.sizeThatFits(in: CGSize(width: 393, height: 800))
        #expect(size.height > 0)
        #endif
    }

    // MARK: - Dynamic Disabled Condition Tests

    @Test("Action link parses disabled condition and evaluates dynamically against state")
    @MainActor
    func testActionLinkDisabledCondition() {
        let markdown = "[−](action:qty_dec?id=item){ghost disabled:\"qty <= 1\"}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .action(let action, _) = blocks[0] else {
            Issue.record("Expected top-level action block")
            return
        }

        #expect(!action.isDisabled)
        #expect(action.disabledCondition != nil)

        // When qty is 1, action is effectively disabled
        let state1: [String: MarkdownVariable] = ["qty": .number(1)]
        #expect(action.isEffectivelyDisabled(state: state1) == true)

        // When qty is 2, action is enabled
        let state2: [String: MarkdownVariable] = ["qty": .number(2)]
        #expect(action.isEffectivelyDisabled(state: state2) == false)
    }

    @Test("Action link parses static disabled flag")
    @MainActor
    func testActionLinkStaticDisabled() {
        let markdown = "[−](action:qty_dec){ghost disabled}"
        let blocks = parseBlocks(markdown)

        #expect(blocks.count == 1)
        guard case .action(let action, _) = blocks[0] else {
            Issue.record("Expected action block")
            return
        }
        #expect(action.isDisabled == true)
        #expect(action.isEffectivelyDisabled(state: [:]) == true)
    }

    @Test("Block action parses disabled condition line")
    @MainActor
    func testBlockActionDisabledCondition() {
        let markdown = """
        !!! decButton
        style: ghost
        disabled: count <= 1
        trigger: event:dec
        ---
        [−]
        !!!
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)
        guard case .action(let action, _) = blocks[0] else {
            Issue.record("Expected action block")
            return
        }
        #expect(action.disabledCondition != nil)
        #expect(action.isEffectivelyDisabled(state: ["count": .number(1)]) == true)
        #expect(action.isEffectivelyDisabled(state: ["count": .number(5)]) == false)
    }
}


