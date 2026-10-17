//
//  ConditionalSwitchTests.swift
//  MarkdownUITests
//
import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Conditional Switch Feature Tests")
@MainActor
struct ConditionalSwitchTests {

    private func parseConditionals(_ markdown: String) -> [MarkdownConditional] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks.compactMap { block in
            if case .conditional(let item) = block { return item }
            return nil
        }
    }

    @Test func testSwitchParsingMultipleCasesAndTransitions() {
        let md = """
        ||| switch agentState
        case idle:
        Do you want to connect with a live agent?

        case connecting:
        after: 2s -> waiting
        Connecting now...

        case waiting:
        after: 3s -> connected
        Waiting for agent to join...

        case connected:
        Connected with agent!

        default:
        Unknown state
        |||
        """

        let conditionals = parseConditionals(md)
        #expect(conditionals.count == 1)
        let cond = conditionals[0]

        if case .switchCase(let varName) = cond.kind {
            #expect(varName == "agentState")
        } else {
            Issue.record("Expected switchCase kind")
        }

        #expect(cond.branches.count == 4)
        #expect(cond.branches[0].caseValue == "idle")
        #expect(cond.branches[0].transitionDelay == nil)
        #expect(cond.branches[0].transitionTarget == nil)

        #expect(cond.branches[1].caseValue == "connecting")
        #expect(cond.branches[1].transitionDelay == 2.0)
        #expect(cond.branches[1].transitionTarget == "waiting")

        #expect(cond.branches[2].caseValue == "waiting")
        #expect(cond.branches[2].transitionDelay == 3.0)
        #expect(cond.branches[2].transitionTarget == "connected")

        #expect(cond.branches[3].caseValue == "connected")
        #expect(cond.branches[3].transitionDelay == nil)

        #expect(!cond.falseView.isEmpty) // default block present
    }

    @Test func testInlineTransitionSyntax() {
        let md = """
        ||| switch orderState
        case pending [after: 500ms -> processing]:
        Order is pending...
        case processing:
        Processing order...
        |||
        """

        let conditionals = parseConditionals(md)
        #expect(conditionals.count == 1)
        let cond = conditionals[0]
        #expect(cond.branches.count == 2)
        #expect(cond.branches[0].caseValue == "pending")
        #expect(cond.branches[0].transitionDelay == 0.5)
        #expect(cond.branches[0].transitionTarget == "processing")
    }

    @Test func testBinaryConditionalBackwardCompatibility() {
        let md = """
        ||| isPro
        ### Pro User
        else:
        ### Free User
        |||
        """

        let conditionals = parseConditionals(md)
        #expect(conditionals.count == 1)
        let cond = conditionals[0]

        if case .ifElse = cond.kind {
            #expect(cond.trueView.count == 1)
            #expect(cond.falseView.count == 1)
        } else {
            Issue.record("Expected ifElse kind for binary conditional")
        }
    }

    @Test func testSwitchWithActionsInsideBranches() {
        let md = """
        ||| switch agentState
        case idle:
        ### Need Assistance?
        !!! connectBtn
        trigger: set:agentState=connecting
        style: primary
        ---
        Connect with Live Agent
        !!!

        case connected:
        ### Connected
        !!! closeBtn
        trigger: set:agentState=idle
        style: destructive
        ---
        Close Session
        !!!
        |||
        """

        let conditionals = parseConditionals(md)
        #expect(conditionals.count == 1)
        let cond = conditionals[0]
        #expect(cond.branches.count == 2)

        // Branch 0 should contain paragraph/header and action block
        let branch0 = cond.branches[0]
        let hasActionIn0 = branch0.blocks.contains { block in
            if case .action(let act, _) = block { return act.id == "connectBtn" }
            return false
        }
        #expect(hasActionIn0)

        // Branch 1 should contain action closeBtn
        let branch1 = cond.branches[1]
        let hasActionIn1 = branch1.blocks.contains { block in
            if case .action(let act, _) = block { return act.id == "closeBtn" }
            return false
        }
        #expect(hasActionIn1)
    }
}
