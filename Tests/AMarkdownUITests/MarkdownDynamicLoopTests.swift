//
//  MarkdownDynamicLoopTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/18/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("Dynamic Reactive Loop Tests")
struct MarkdownDynamicLoopTests {

    @Test("Adding an item to an array at runtime expands the loop with the new item")
    @MainActor
    func testDynamicLoopItemAppended() {
        var state: [String: MarkdownVariable] = [
            "albums": .array([
                .object(["title": .string("Abbey Road")])
            ])
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { state },
            set: { state = $0 }
        )

        let md = """
        ~~~ albums as album
        ### {{album.title}}
        ~~~
        """

        let view = MarkdownView(markdown: md, values: binding)
        var blocks = view.parseAndSetup()

        #expect(blocks.count == 1)

        // Append second item
        state["albums"] = .array([
            .object(["title": .string("Abbey Road")]),
            .object(["title": .string("Thriller")])
        ])

        blocks = view.parseAndSetup()
        #expect(blocks.count == 2)
    }

    @Test("Removing an item from an array at runtime removes the item from the loop")
    @MainActor
    func testDynamicLoopItemRemoved() {
        var state: [String: MarkdownVariable] = [
            "items": .array([
                .object(["name": .string("Item 1")]),
                .object(["name": .string("Item 2")]),
                .object(["name": .string("Item 3")])
            ])
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { state },
            set: { state = $0 }
        )

        let md = """
        ~~~ items as item
        {{item.name}}
        ~~~
        """

        let view = MarkdownView(markdown: md, values: binding)
        var blocks = view.parseAndSetup()
        #expect(blocks.count == 3)

        // Remove item 2
        state["items"] = .array([
            .object(["name": .string("Item 1")]),
            .object(["name": .string("Item 3")])
        ])

        blocks = view.parseAndSetup()
        #expect(blocks.count == 2)
    }

    @Test("Modifying an item property inside the array updates the rendered loop text")
    @MainActor
    func testDynamicLoopItemPropertyModified() {
        var state: [String: MarkdownVariable] = [
            "todos": .array([
                .object(["title": .string("Initial Title"), "status": .string("pending")])
            ])
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { state },
            set: { state = $0 }
        )

        let md = """
        ~~~ todos as todo
        Title: {{todo.title}}
        ~~~
        """

        let view = MarkdownView(markdown: md, values: binding)
        var blocks = view.parseAndSetup()

        // Modify in place
        state["todos"] = .array([
            .object(["title": .string("Updated Title"), "status": .string("done")])
        ])

        blocks = view.parseAndSetup()
        #expect(blocks.count == 1)
        if case .paragraph(let text) = blocks[0] {
            #expect(String(text.characters).contains("Updated Title"))
        }
    }

    @Test("Clearing an array to empty results in zero rendered loop items")
    @MainActor
    func testDynamicLoopClearedToEmpty() {
        var state: [String: MarkdownVariable] = [
            "posts": .array([
                .object(["title": .string("Post 1")]),
                .object(["title": .string("Post 2")])
            ])
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { state },
            set: { state = $0 }
        )

        let md = """
        ~~~ posts as post
        {{post.title}}
        ~~~
        """

        let view = MarkdownView(markdown: md, values: binding)
        var blocks = view.parseAndSetup()
        #expect(blocks.count == 2)

        // Clear array
        state["posts"] = .array([])
        blocks = view.parseAndSetup()
        #expect(blocks.isEmpty)
    }

    @Test("Primitive string arrays can be looped using {{alias}} and update dynamically")
    @MainActor
    func testPrimitiveArrayLooping() {
        var state: [String: MarkdownVariable] = [
            "tags": .array([
                .string("Swift"),
                .string("SwiftUI")
            ])
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { state },
            set: { state = $0 }
        )

        let md = """
        ~~~ tags as tag
        Tag: {{tag}}
        ~~~
        """

        let view = MarkdownView(markdown: md, values: binding)
        var blocks = view.parseAndSetup()
        #expect(blocks.count == 2)

        if case .paragraph(let text0) = blocks[0] {
            #expect(String(text0.characters).contains("Swift"))
        }
        if case .paragraph(let text1) = blocks[1] {
            #expect(String(text1.characters).contains("SwiftUI"))
        }

        // Add third primitive tag
        state["tags"] = .array([
            .string("Swift"),
            .string("SwiftUI"),
            .string("Xcode")
        ])
        blocks = view.parseAndSetup()
        #expect(blocks.count == 3)
    }

    @Test("Host array state overrides in-document markdown defaults")
    @MainActor
    func testHostArrayOverridesMarkdownInDocumentDefaults() {
        let md = """
        @servers([
          {"host": "default-1"},
          {"host": "default-2"}
        ])

        ~~~ servers as s
        Server: {{s.host}}
        ~~~
        """

        var state: [String: MarkdownVariable] = [
            "servers": .array([
                .object(["host": .string("prod-01")])
            ])
        ]
        let binding = Binding<[String: MarkdownVariable]>(
            get: { state },
            set: { state = $0 }
        )

        let view = MarkdownView(markdown: md, values: binding)
        let blocks = view.parseAndSetup()

        // Host array of 1 item should override the markdown default 2 items
        #expect(blocks.count == 1)
        if !blocks.isEmpty, case .paragraph(let text) = blocks[0] {
            #expect(String(text.characters).contains("prod-01"))
        }
    }

    // MARK: - Nested Loops

    private func paragraphTexts(_ blocks: [ParsedBlockType]) -> [String] {
        blocks.compactMap { if case .paragraph(let t) = $0 { return String(t.characters) } else { return nil } }
    }

    @Test("A loop nested inside another loop's body expands once per outer item, times once per inner item")
    @MainActor
    func testNestedLoopOverObjectArrayField() {
        let md = """
        @questions([
          {"id": 1, "prompt": "Pick a doctor", "options": ["Dentist", "Eye Doctor"]},
          {"id": 2, "prompt": "Pick a time", "options": ["Morning", "Afternoon", "Evening"]}
        ])

        ~~~ questions as question
        Q{{question.id}}: {{question.prompt}}
        ~~~ question.options as option
        Option: {{option}}
        ~~~
        ~~~
        """
        let view = MarkdownView(markdown: md)
        let blocks = view.parseAndSetup()
        let texts = paragraphTexts(blocks)

        // 2 question lines + (2 + 3) option lines = 7 total paragraphs
        #expect(texts.count == 7)
        #expect(texts.contains("Q1: Pick a doctor"))
        #expect(texts.contains("Option: Dentist"))
        #expect(texts.contains("Option: Eye Doctor"))
        #expect(texts.contains("Q2: Pick a time"))
        #expect(texts.contains("Option: Morning"))
        #expect(texts.contains("Option: Afternoon"))
        #expect(texts.contains("Option: Evening"))
    }

    @Test("The inner loop body can reference both its own alias and the enclosing loop's alias simultaneously")
    @MainActor
    func testNestedLoopInnerBodySeesOuterAliasToo() {
        let md = """
        @questions([
          {"id": 1, "options": ["A", "B"]}
        ])

        ~~~ questions as question
        ~~~ question.options as option
        {{question.id}}-{{option}}
        ~~~
        ~~~
        """
        let view = MarkdownView(markdown: md)
        let texts = paragraphTexts(view.parseAndSetup())
        #expect(texts == ["1-A", "1-B"])
    }

    @Test("$loop.* metadata reflects the innermost loop, not the enclosing one")
    @MainActor
    func testNestedLoopDollarLoopReflectsInnermost() {
        let md = """
        @questions([
          {"id": 1, "options": ["A", "B", "C"]}
        ])

        ~~~ questions as question
        outer-index:{{$loop.index}}
        ~~~ question.options as option
        inner-index:{{$loop.index}} inner-count:{{$loop.count}}
        ~~~
        ~~~
        """
        let view = MarkdownView(markdown: md)
        let texts = paragraphTexts(view.parseAndSetup())
        #expect(texts[0] == "outer-index:0")
        #expect(texts[1] == "inner-index:0 inner-count:3")
        #expect(texts[2] == "inner-index:1 inner-count:3")
        #expect(texts[3] == "inner-index:2 inner-count:3")
    }

    @Test("A nested loop over an array of objects (not just primitives) resolves each inner field")
    @MainActor
    func testNestedLoopOverObjectItems() {
        let md = """
        @questions([
          {"id": 1, "choices": [{"label": "Dentist", "value": "dentist"}, {"label": "Eye Doctor", "value": "eye_doctor"}]}
        ])

        ~~~ questions as question
        ~~~ question.choices as choice
        {{choice.label}} = {{choice.value}}
        ~~~
        ~~~
        """
        let view = MarkdownView(markdown: md)
        let texts = paragraphTexts(view.parseAndSetup())
        #expect(texts == ["Dentist = dentist", "Eye Doctor = eye_doctor"])
    }

    @Test("Dynamic host state updates re-expand a nested loop correctly")
    @MainActor
    func testNestedLoopDynamicReexpansion() {
        let md = """
        ~~~ questions as question
        {{question.id}}
        ~~~ question.options as option
        {{option}}
        ~~~
        ~~~
        """
        var state: [String: MarkdownVariable] = [
            "questions": .array([
                .object(["id": .string("1"), "options": .array([.string("A")])])
            ])
        ]
        let binding = Binding<[String: MarkdownVariable]>(get: { state }, set: { state = $0 })
        let view = MarkdownView(markdown: md, values: binding)

        var texts = paragraphTexts(view.parseAndSetup())
        #expect(texts == ["1", "A"])

        state["questions"] = .array([
            .object(["id": .string("1"), "options": .array([.string("A"), .string("B")])])
        ])
        texts = paragraphTexts(view.parseAndSetup())
        #expect(texts == ["1", "A", "B"])
    }

    @Test("A nested loop can still reference a separate top-level array by key as a fallback")
    @MainActor
    func testNestedLoopFallsBackToTopLevelArray() {
        let md = """
        @questions([{"id": 1}])
        @sharedTags(["x", "y"])

        ~~~ questions as question
        ~~~ sharedTags as tag
        {{question.id}}:{{tag}}
        ~~~
        ~~~
        """
        let view = MarkdownView(markdown: md)
        let texts = paragraphTexts(view.parseAndSetup())
        #expect(texts == ["1:x", "1:y"])
    }

    @Test("A loop-scoped ||| conditional supports an else: branch, like the runtime ConditionalHandler does")
    @MainActor
    func testLoopScopedConditionalSupportsElseBranch() {
        let md = """
        @items([
          {"name": "A"},
          {"name": "B"},
          {"name": "C"}
        ])

        ~~~ items as item
        ||| $loop.isLast
        last:{{item.name}}
        else:
        notlast:{{item.name}}
        |||
        ~~~
        """
        let view = MarkdownView(markdown: md)
        let texts = paragraphTexts(view.parseAndSetup())
        #expect(texts == ["notlast:A", "notlast:B", "last:C"])
    }

    @Test("A rule referencing a per-record boolean field via {{question.required}} bakes a boolean literal into the parsed rule, honoring each question's own required flag")
    @MainActor
    func testLoopInterpolatedBooleanFieldBakesLiteralIntoRule() {
        let md = """
        @questions([
          {"id": 1, "required": true},
          {"id": 2, "required": false}
        ])

        ~~~ questions as question
        ??? choice_{{question.id}}
        rule: {{question.required}} && empty(choice_{{question.id}}) -> "Required"
        ???
        ~~~
        """
        let view = MarkdownView(markdown: md)
        let blocks = view.parseAndSetup()
        let inputs: [MarkdownInput] = blocks.compactMap {
            if case .input(let input, _) = $0 { return input }
            return nil
        }
        #expect(inputs.count == 2)
        #expect(inputs[0].validationRules.first?.failsIf == .and(.literal(true), .not(.truthy("choice_1"))))
        #expect(inputs[1].validationRules.first?.failsIf == .and(.literal(false), .not(.truthy("choice_2"))))

        let emptyState: [String: MarkdownVariable] = ["choice_1": .string(""), "choice_2": .string("")]
        #expect(inputs[0].validationRules.first?.failsIf.evaluate(state: emptyState) == true)
        #expect(inputs[1].validationRules.first?.failsIf.evaluate(state: emptyState) == false)
    }

    @Test("A loop-scoped else: branch can itself contain a nested ~~~ loop")
    @MainActor
    func testLoopScopedConditionalElseBranchCanContainNestedLoop() {
        let md = """
        @questions([
          {"id": 1, "options": ["A", "B"]},
          {"id": 2, "options": ["C"]}
        ])

        ~~~ questions as question
        ||| $loop.isLast
        final:{{question.id}}
        else:
        ~~~ question.options as option
        opt:{{question.id}}-{{option}}
        ~~~
        |||
        ~~~
        """
        let view = MarkdownView(markdown: md)
        let texts = paragraphTexts(view.parseAndSetup())
        #expect(texts == ["opt:1-A", "opt:1-B", "final:2"])
    }
}
