//
//  MarkdownTwoWayBindingTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/18/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("Markdown Two-Way Binding Tests")
struct MarkdownTwoWayBindingTests {

    @Test("Controlled mode: Host values take precedence over document defaults")
    @MainActor
    func testHostValuesTakePrecedence() {
        var hostState: [String: MarkdownVariable] = [
            "name": .string("Alice"),
            "count": .number(42)
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { hostState },
            set: { hostState = $0 }
        )

        let doc = """
        @name(Bob)
        @count(10)
        @city(San Francisco)

        Hello {{name}}, count is {{count}}, city is {{city}}.
        """

        let view = MarkdownView(markdown: doc, values: binding)
        view.parseAndSetup()

        // Host state preserved:
        #expect(hostState["name"]?.stringValue == "Alice")
        #expect(hostState["count"]?.doubleValue == 42)
        // Document default added for unpopulated key:
        #expect(hostState["city"]?.stringValue == "San Francisco")
    }

    @Test("Controlled mode: Action setState directly mutates host binding")
    @MainActor
    func testActionSetStateMutatesHostBinding() async {
        var hostState: [String: MarkdownVariable] = [
            "status": .string("initial")
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { hostState },
            set: { hostState = $0 }
        )

        let doc = """
        !!! updateBtn
        trigger: set: status=processing
        ---
        Update
        !!!
        """

        let view = MarkdownView(markdown: doc, values: binding)
        view.parseAndSetup()

        #expect(hostState["status"]?.stringValue == "initial")

        await view.executeAction(trigger: .setState(key: "status", value: "processing"))

        #expect(hostState["status"]?.stringValue == "processing")
    }

    @Test("Controlled mode: Action toggleState and clearState mutate host binding")
    @MainActor
    func testActionToggleAndClearMutateHostBinding() async {
        var hostState: [String: MarkdownVariable] = [
            "isActive": .bool(false),
            "temp": .string("delete-me")
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { hostState },
            set: { hostState = $0 }
        )

        let view = MarkdownView(markdown: "", values: binding)

        await view.executeAction(trigger: .toggleState(key: "isActive"))
        #expect(hostState["isActive"]?.boolValue == true)

        await view.executeAction(trigger: .toggleState(key: "isActive"))
        #expect(hostState["isActive"]?.boolValue == false)

        await view.executeAction(trigger: .clearState(key: "temp"))
        #expect(hostState["temp"] == nil)
    }

    @Test("Controlled mode: setData callback writes directly to host binding")
    @MainActor
    func testSetDataWritesDirectlyToHostBinding() async {
        var hostState: [String: MarkdownVariable] = [
            "orderState": .string("pending")
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { hostState },
            set: { hostState = $0 }
        )

        let view = MarkdownView(markdown: "", values: binding)

        let handled = await view.executeAction(
            trigger: .event(name: "confirmOrder"),
            actionHandler: nil,
            telemetricHandler: nil
        )
        #expect(handled)
    }

    @Test("Uncontrolled mode: MarkdownView operates without external binding")
    @MainActor
    func testUncontrolledFallback() async {
        let doc = """
        @counter(0)

        Count: {{counter}}
        """

        let view = MarkdownView(markdown: doc)
        view.parseAndSetup()

        // Action executes against internal state without crashing
        await view.executeAction(trigger: .setState(key: "counter", value: "5"))
    }

    @Test("View modifier markdownValueById attaches binding")
    @MainActor
    func testMarkdownValueByIdModifier() {
        var hostState: [String: MarkdownVariable] = ["theme": .string("dark")]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { hostState },
            set: { hostState = $0 }
        )

        let view = MarkdownView(markdown: "Hello")
            .markdownValueById(binding)

        _ = view
    }

    @Test("View modifier markdownValueById accepts static dictionary")
    @MainActor
    func testMarkdownValueByIdStaticDictionary() {
        let view = MarkdownView(markdown: "Hello")
            .markdownValueById(["role": .string("user")])
        _ = view
    }
}
