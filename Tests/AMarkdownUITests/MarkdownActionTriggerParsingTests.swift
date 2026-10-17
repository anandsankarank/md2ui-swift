//
//  MarkdownActionTriggerParsingTests.swift
//  MarkdownUI
//
//  Created on 9/18/26.
//

import Testing
import Foundation
@testable import AMarkdownUI

@MainActor
private func parseBlocks(_ text: String) -> [ParsedBlockType] {
    let parser = MarkdownSAXParser(markdown: text)
    let accumulator = MarkdownUIAccumulator()
    parser.delegate = accumulator
    parser.parse()
    return accumulator.UIBlocks
}

@Suite("MarkdownAction Trigger Parsing Tests")
struct MarkdownActionTriggerParsingTests {

    // MARK: - 1. Web URL Triggers
    @Test("Parses bare http and https URLs into openURL triggers")
    func testBareWebURLTriggers() {
        let triggerHttp = ActionHandler.parseTrigger("http://localhost:8080")
        #expect(triggerHttp == .openURL(url: URL(string: "http://localhost:8080")!))

        let triggerHttps = ActionHandler.parseTrigger("https://apple.com/developer")
        #expect(triggerHttps == .openURL(url: URL(string: "https://apple.com/developer")!))

        let triggerPrefixed = ActionHandler.parseTrigger("open-url: https://apple.com")
        #expect(triggerPrefixed == .openURL(url: URL(string: "https://apple.com")!))

        let triggerShortPrefix = ActionHandler.parseTrigger("url: https://swift.org")
        #expect(triggerShortPrefix == .openURL(url: URL(string: "https://swift.org")!))
    }

    @Test("Parses template URLs into openURLTemplate triggers")
    func testTemplateURLTriggers() {
        let template1 = ActionHandler.parseTrigger("https://apple.com/search?q={{searchQuery}}")
        #expect(template1 == .openURLTemplate(template: "https://apple.com/search?q={{searchQuery}}"))

        let template2 = ActionHandler.parseTrigger("open-url: https://example.com/user/{{userId}}/profile")
        #expect(template2 == .openURLTemplate(template: "https://example.com/user/{{userId}}/profile"))
    }

    // MARK: - 2. Panel Triggers
    @Test("Parses panel triggers with open-panel, panel, slashes, and >>>")
    func testPanelTriggers() {
        #expect(ActionHandler.parseTrigger("panel: detailsSheet") == .openPanel(panelId: "detailsSheet"))
        #expect(ActionHandler.parseTrigger("open-panel: settingsModal") == .openPanel(panelId: "settingsModal"))
        #expect(ActionHandler.parseTrigger("panel://profileSheet") == .openPanel(panelId: "profileSheet"))
        #expect(ActionHandler.parseTrigger("open-panel://menuDrawer") == .openPanel(panelId: "menuDrawer"))
        #expect(ActionHandler.parseTrigger(">>>sidebarPanel") == .openPanel(panelId: "sidebarPanel"))
        #expect(ActionHandler.parseTrigger("panel: >>>infoSheet") == .openPanel(panelId: "infoSheet"))
    }

    // MARK: - 3. Multi-Trigger & Multi-Assignment
    @Test("Parses multi-assignments under set:")
    func testMultiAssignmentsUnderSet() {
        let triggers = ActionHandler.parseTriggers("set: a=1, b=2, c=3")
        #expect(triggers.count == 3)
        #expect(triggers[0] == .setState(key: "a", value: "1"))
        #expect(triggers[1] == .setState(key: "b", value: "2"))
        #expect(triggers[2] == .setState(key: "c", value: "3"))

        // Single trigger parse returns first
        let single = ActionHandler.parseTrigger("set: x=10, y=20")
        #expect(single == .setState(key: "x", value: "10"))

        // Comma-separated array assignment (no '=' in remaining items) stays single
        let arrayAssignment = ActionHandler.parseTriggers("set: tags = swift, ui, macos")
        #expect(arrayAssignment.count == 1)
        #expect(arrayAssignment[0] == .setState(key: "tags", value: "swift, ui, macos"))
    }

    @Test("Parses semicolon-separated multi-trigger sequence")
    func testSemicolonSeparatedSequence() {
        let triggers = ActionHandler.parseTriggers("set: count = 0; panel: resultSheet; event: cleared")
        #expect(triggers.count == 3)
        #expect(triggers[0] == .setState(key: "count", value: "0"))
        #expect(triggers[1] == .openPanel(panelId: "resultSheet"))
        #expect(triggers[2] == .event(name: "cleared"))
    }

    // MARK: - 4. Action Wrapper and Normalization
    @Test("Normalizes action: wrapper and leading slashes")
    func testActionWrapperNormalization() {
        #expect(ActionHandler.parseTrigger("action: saveChanges") == .event(name: "saveChanges"))
        #expect(ActionHandler.parseTrigger("action://saveChanges") == .event(name: "saveChanges"))
        #expect(ActionHandler.parseTrigger("action:set:theme=dark") == .setState(key: "theme", value: "dark"))
        #expect(ActionHandler.parseTrigger("action:panel:mySheet") == .openPanel(panelId: "mySheet"))
        #expect(ActionHandler.parseTrigger("action:https://apple.com") == .openURL(url: URL(string: "https://apple.com")!))
    }

    // MARK: - 5. MarkdownURLRouter Integration
    @Test("MarkdownURLRouter delegates properly to ActionHandler")
    func testMarkdownURLRouterDelegation() {
        // System URL fallback for raw web links
        let sysRes = MarkdownURLRouter.handle(url: URL(string: "https://apple.com")!)
        if case .systemAction(let u) = sysRes {
            #expect(u.absoluteString == "https://apple.com")
        } else {
            Issue.record("Expected systemAction for bare https URL")
        }

        // Action scheme triggers
        let actRes = MarkdownURLRouter.handle(url: URL(string: "action:checkout")!)
        if case .actionTrigger(let t) = actRes {
            #expect(t == .event(name: "checkout"))
        } else {
            Issue.record("Expected actionTrigger event")
        }

        let setRes = MarkdownURLRouter.handle(url: URL(string: "set:activeTab=profile")!)
        if case .actionTrigger(let t) = setRes {
            #expect(t == .setState(key: "activeTab", value: "profile"))
        } else {
            Issue.record("Expected actionTrigger setState")
        }

        let panelRes = MarkdownURLRouter.handle(url: URL(string: "panel:settingsDialog")!)
        if case .actionTrigger(let t) = panelRes {
            #expect(t == .openPanel(panelId: "settingsDialog"))
        } else {
            Issue.record("Expected actionTrigger openPanel")
        }

        let openURLRes = MarkdownURLRouter.handle(url: URL(string: "open-url:https://swift.org")!)
        if case .actionTrigger(let t) = openURLRes {
            #expect(t == .openURL(url: URL(string: "https://swift.org")!))
        } else {
            Issue.record("Expected actionTrigger openURL")
        }
    }

    // MARK: - 6. End-to-End Action Block Parsing
    @Test("Parses button block with web URL and multi-assignment trigger")
    @MainActor
    func testActionBlockParsing() {
        let markdown = """
        !!! urlBtn
        trigger: https://apple.com
        style: primary
        ---
        Visit Apple
        !!!

        !!! multiBtn
        trigger: set: a=1, b=2
        ---
        Increment All
        !!!
        """

        let blocks = parseBlocks(markdown)
        var actions: [MarkdownAction] = []
        for block in blocks {
            if case .action(let act, _) = block {
                actions.append(act)
            }
        }

        #expect(actions.count == 2)
        #expect(actions[0].triggers == [.openURL(url: URL(string: "https://apple.com")!)])
        #expect(actions[1].triggers == [.setState(key: "a", value: "1"), .setState(key: "b", value: "2")])
    }
}
