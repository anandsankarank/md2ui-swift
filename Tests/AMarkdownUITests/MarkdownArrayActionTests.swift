//
//  MarkdownArrayActionTests.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/18/26.
//

import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("Markdown Array Actions (Insert, Remove, Update & Todo Scenarios)")
struct MarkdownArrayActionTests {

    // MARK: - Parser Tests

    @Test("Parse insert and push triggers")
    func testParseInsertAndPushTriggers() {
        let insertStr = "insert: tasks = { id: UUID(), title: newTaskTitle, isCompleted: false }"
        let insertTrigger = ActionHandler.parseTrigger(insertStr)
        #expect(insertTrigger == .insertItem(arrayKey: "tasks", payload: "{ id: UUID(), title: newTaskTitle, isCompleted: false }"))

        let pushStr = "push: tags = \"Swift\""
        let pushTrigger = ActionHandler.parseTrigger(pushStr)
        #expect(pushTrigger == .insertItem(arrayKey: "tags", payload: "\"Swift\""))
    }

    @Test("Parse remove and delete triggers")
    func testParseRemoveAndDeleteTriggers() {
        let removeBracket = "remove: tasks[task1]"
        let removeTrigger = ActionHandler.parseTrigger(removeBracket)
        #expect(removeTrigger == .removeItem(arrayKey: "tasks", match: "task1"))

        let deleteBracket = "delete: tasks[0]"
        let deleteTrigger = ActionHandler.parseTrigger(deleteBracket)
        #expect(deleteTrigger == .removeItem(arrayKey: "tasks", match: "0"))

        let removeEq = "remove: tags = Swift"
        let removeEqTrigger = ActionHandler.parseTrigger(removeEq)
        #expect(removeEqTrigger == .removeItem(arrayKey: "tags", match: "Swift"))

        let deleteParen = "delete: tasks(task1)"
        let deleteParenTrigger = ActionHandler.parseTrigger(deleteParen)
        #expect(deleteParenTrigger == .removeItem(arrayKey: "tasks", match: "task1"))
    }

    @Test("Parse chained multi-triggers separated by semicolon")
    func testParseChainedTriggers() {
        let chained = "insert: tasks = { id: UUID(), title: newTaskTitle, isCompleted: false }; set: newTaskTitle = \"\""
        let triggers = ActionHandler.parseTriggers(chained)
        #expect(triggers.count == 2)
        #expect(triggers[0] == .insertItem(arrayKey: "tasks", payload: "{ id: UUID(), title: newTaskTitle, isCompleted: false }"))
        #expect(triggers[1] == .setState(key: "newTaskTitle", value: "\"\""))
    }

    @Test("Parse angle-bracketed CommonMark link destinations")
    func testParseAngleBracketedTriggers() {
        let bracketed = "<insert: tasks = { id: UUID(), title: newTaskTitle, isCompleted: false }; set: newTaskTitle = \"\">"
        let triggers = ActionHandler.parseTriggers(bracketed)
        #expect(triggers.count == 2)
        #expect(triggers[0] == .insertItem(arrayKey: "tasks", payload: "{ id: UUID(), title: newTaskTitle, isCompleted: false }"))
        #expect(triggers[1] == .setState(key: "newTaskTitle", value: "\"\""))
    }

    // MARK: - Engine Evaluation Tests

    @Test("Evaluate dynamic payload with UUID(), now(), and state variables")
    func testEvaluateDynamicPayload() {
        let state: [String: MarkdownVariable] = [
            "newTaskTitle": .string("Write Documentation"),
            "defaultPriority": .number(1)
        ]

        let payload = "{ id: UUID(), title: newTaskTitle, isCompleted: false, priority: defaultPriority }"
        let parsed = MarkdownArrayActionEngine.evaluatePayload(payload, state: state)

        guard case .object(let dict) = parsed else {
            Issue.record("Expected object from evaluatePayload")
            return
        }

        // UUID() verification
        let uuidStr = dict["id"]?.stringValue ?? ""
        #expect(!uuidStr.isEmpty)
        #expect(UUID(uuidString: uuidStr) != nil)

        // State variable resolution
        #expect(dict["title"]?.stringValue == "Write Documentation")

        // Boolean resolution
        #expect(dict["isCompleted"]?.boolValue == false)

        // Number resolution
        #expect(dict["priority"]?.doubleValue == 1.0)
    }

    @Test("Evaluate array and primitive payloads")
    func testEvaluateArrayAndPrimitives() {
        let state: [String: MarkdownVariable] = ["hero": .string("Batman")]

        let prim = MarkdownArrayActionEngine.evaluatePayload("hero", state: state)
        #expect(prim.stringValue == "Batman")

        let quoted = MarkdownArrayActionEngine.evaluatePayload("\"Hello ${hero}\"", state: state)
        #expect(quoted.stringValue == "Hello Batman")

        let arrPayload = "[ \"Apple\", \"Banana\", hero ]"
        let arr = MarkdownArrayActionEngine.evaluatePayload(arrPayload, state: state)
        guard case .array(let items) = arr else {
            Issue.record("Expected array")
            return
        }
        #expect(items.count == 3)
        #expect(items[0].stringValue == "Apple")
        #expect(items[1].stringValue == "Banana")
        #expect(items[2].stringValue == "Batman")
    }

    // MARK: - Mutation Tests

    @Test("Insert item into array")
    func testInsertItemMutation() {
        var state: [String: MarkdownVariable] = [:]

        // Insert into empty state
        MarkdownArrayActionEngine.insertItem(
            into: "tasks",
            payload: "{ id: UUID(), title: \"First Task\", isCompleted: false }",
            state: &state
        )

        guard case .array(let items1) = state["tasks"] else {
            Issue.record("Expected tasks array")
            return
        }
        #expect(items1.count == 1)
        #expect(items1[0]["title"]?.stringValue == "First Task")

        // Insert second task
        MarkdownArrayActionEngine.insertItem(
            into: "tasks",
            payload: "{ id: UUID(), title: \"Second Task\", isCompleted: true }",
            state: &state
        )

        guard case .array(let items2) = state["tasks"] else {
            Issue.record("Expected tasks array")
            return
        }
        #expect(items2.count == 2)
        #expect(items2[1]["title"]?.stringValue == "Second Task")

        // Reject empty string and empty title item
        MarkdownArrayActionEngine.insertItem(
            into: "tasks",
            payload: "",
            state: &state
        )
        #expect((state["tasks"]?.arrayValue?.count ?? 0) == 2)

        MarkdownArrayActionEngine.insertItem(
            into: "tasks",
            payload: "{ id: UUID(), title: \"   \", isCompleted: false }",
            state: &state
        )
        #expect((state["tasks"]?.arrayValue?.count ?? 0) == 2)

        state["emptyTitle"] = .string("")
        MarkdownArrayActionEngine.insertItem(
            into: "tasks",
            payload: "{ id: UUID(), title: emptyTitle, isCompleted: false }",
            state: &state
        )
        #expect((state["tasks"]?.arrayValue?.count ?? 0) == 2)
    }

    @Test("Parse empty string variable declaration")
    func testEmptyStringVariableDeclaration() {
        let emptyDbl = MarkdownDataParser.parsePayload("\"\"")
        #expect(emptyDbl == .string(""))

        let emptySgl = MarkdownDataParser.parsePayload("''")
        #expect(emptySgl == .string(""))

        let emptyBare = MarkdownDataParser.parsePayload("")
        #expect(emptyBare == .string(""))
    }

    @Test("Remove item by index, id, or value")
    func testRemoveItemMutation() {
        var state: [String: MarkdownVariable] = [
            "tasks": .array([
                .object(["id": .string("task-1"), "title": .string("Task 1")]),
                .object(["id": .string("task-2"), "title": .string("Task 2")]),
                .object(["id": .string("task-3"), "title": .string("Task 3")])
            ]),
            "tags": .array([.string("Swift"), .string("iOS"), .string("Rust")])
        ]

        // Remove by ID
        MarkdownArrayActionEngine.removeItem(from: "tasks", match: "task-2", state: &state)
        guard case .array(let remainingTasks) = state["tasks"] else {
            Issue.record("Expected tasks array")
            return
        }
        #expect(remainingTasks.count == 2)
        #expect(remainingTasks.allSatisfy { $0["id"]?.stringValue != "task-2" })

        // Remove by numeric index (remove first item)
        MarkdownArrayActionEngine.removeItem(from: "tasks", match: "0", state: &state)
        guard case .array(let remainingTasks2) = state["tasks"] else {
            Issue.record("Expected tasks array")
            return
        }
        #expect(remainingTasks2.count == 1)
        #expect(remainingTasks2[0]["id"]?.stringValue == "task-3")

        // Remove primitive item
        MarkdownArrayActionEngine.removeItem(from: "tags", match: "iOS", state: &state)
        guard case .array(let remainingTags) = state["tags"] else {
            Issue.record("Expected tags array")
            return
        }
        #expect(remainingTags.count == 2)
        #expect(remainingTags.map(\.stringValue) == ["Swift", "Rust"])
    }

    @Test("Update item property and toggle via subscript paths")
    func testUpdatePathAndToggle() {
        var state: [String: MarkdownVariable] = [
            "tasks": .array([
                .object(["id": .string("t1"), "title": .string("Task One"), "isCompleted": .bool(false)]),
                .object(["id": .string("t2"), "title": .string("Task Two"), "isCompleted": .bool(true)])
            ])
        ]

        // Toggle via ID
        let handledToggle = MarkdownArrayActionEngine.updatePath(key: "tasks[t1].isCompleted", value: nil, toggle: true, state: &state)
        #expect(handledToggle)
        #expect(state["tasks"]?[0]?["isCompleted"]?.boolValue == true)

        // Set property via ID
        let handledSet = MarkdownArrayActionEngine.updatePath(key: "tasks[t1].title", value: "\"Updated Title\"", toggle: false, state: &state)
        #expect(handledSet)
        #expect(state["tasks"]?[0]?["title"]?.stringValue == "Updated Title")

        // Set property via index
        let handledIndexSet = MarkdownArrayActionEngine.updatePath(key: "tasks[1].isCompleted", value: "false", toggle: false, state: &state)
        #expect(handledIndexSet)
        #expect(state["tasks"]?[1]?["isCompleted"]?.boolValue == false)
    }

    // MARK: - End-to-End Todo Flow in MarkdownView

    @Test("Interactive Todo List scenario with dynamic insertion, toggle, and removal")
    @MainActor
    func testInteractiveTodoListScenario() async {
        let markdown = """
        @tasks([{"id": "t1", "title": "Buy milk", "isCompleted": false}])
        @newTaskTitle("Walk the dog")

        ::: loop task in tasks
        - {{task.title}} [Done: {{task.isCompleted}}]
        ::: end
        """

        let view = MarkdownView(markdown: markdown)
        let _ = view.body

        // 1. Add Task action with dynamic UUID(), newTaskTitle, isCompleted: false
        let addTrigger = MarkdownAction.ActionTrigger.insertItem(
            arrayKey: "tasks",
            payload: "{ id: UUID(), title: newTaskTitle, isCompleted: false }"
        )
        let resetTrigger = MarkdownAction.ActionTrigger.setState(
            key: "newTaskTitle",
            value: ""
        )

        let addHandled = await view.executeAction(trigger: addTrigger)
        #expect(addHandled)

        let resetHandled = await view.executeAction(trigger: resetTrigger)
        #expect(resetHandled)

        // 2. Toggle completion on task t1
        let toggleTrigger = MarkdownAction.ActionTrigger.toggleState(key: "tasks[t1].isCompleted")
        let toggleHandled = await view.executeAction(trigger: toggleTrigger)
        #expect(toggleHandled)

        // 3. Delete task t1
        let removeTrigger = MarkdownAction.ActionTrigger.removeItem(arrayKey: "tasks", match: "t1")
        let removeHandled = await view.executeAction(trigger: removeTrigger)
        #expect(removeHandled)
    }

    @Test("Reset tasks action parses array of objects with unquoted or quoted keys correctly")
    func testResetTasksArrayWithUnquotedAndQuotedKeys() {
        let unquotedStr = "[ { id: \"task-1\", title: \"Task 1\", isCompleted: false }, { id: \"task-2\", title: \"Task 2\", isCompleted: true } ]"
        let parsedUnquoted = MarkdownDataParser.parsePayload(unquotedStr)
        guard case .array(let items1) = parsedUnquoted else {
            Issue.record("Expected array for unquoted keys")
            return
        }
        #expect(items1.count == 2)
        #expect(items1[0]["id"]?.stringValue == "task-1")
        #expect(items1[0]["title"]?.stringValue == "Task 1")
        #expect(items1[0]["isCompleted"]?.boolValue == false)
        #expect(items1[1]["id"]?.stringValue == "task-2")
        #expect(items1[1]["isCompleted"]?.boolValue == true)

        let quotedStr = "[ { \"id\": \"task-1\", \"title\": \"Task 1\", \"isCompleted\": false } ]"
        let parsedQuoted = MarkdownDataParser.parsePayload(quotedStr)
        guard case .array(let items2) = parsedQuoted else {
            Issue.record("Expected array for quoted keys")
            return
        }
        #expect(items2.count == 1)
        #expect(items2[0]["id"]?.stringValue == "task-1")
    }

    @Test("MarkdownURLRouter parses multi-trigger action URL")
    func testMarkdownURLRouterMultiTrigger() {
        let url = URL(string: "insert:tasks={id:UUID(),title:newTaskTitle,isCompleted:false};set:newTaskTitle=\"\"")!
        let result = MarkdownURLRouter.handle(url: url)

        if case .actionTriggers(let triggers) = result {
            #expect(triggers.count == 2)
            #expect(triggers[0] == .insertItem(arrayKey: "tasks", payload: "{id:UUID(),title:newTaskTitle,isCompleted:false}"))
            #expect(triggers[1] == .setState(key: "newTaskTitle", value: "\"\""))
        } else {
            Issue.record("Expected .actionTriggers result from MarkdownURLRouter")
        }
    }

    @Test("Arithmetic evaluator calculates tasks.count, completedCount, and pendingCount")
    func testArrayMetricsArithmeticEvaluation() {
        let state: [String: MarkdownVariable] = [
            "tasks": .array([
                .object(["id": "1", "title": "Task 1", "isCompleted": true]),
                .object(["id": "2", "title": "Task 2", "isCompleted": false]),
                .object(["id": "3", "title": "Task 3", "isCompleted": false])
            ])
        ]

        let total = MarkdownArithmeticEvaluator.evaluate("tasks.count", state: state)
        #expect(total == 3.0)

        let completed = MarkdownArithmeticEvaluator.evaluate("tasks.completedCount", state: state)
        #expect(completed == 1.0)

        let pending = MarkdownArithmeticEvaluator.evaluate("tasks.pendingCount", state: state)
        #expect(pending == 2.0)

        let percent = MarkdownArithmeticEvaluator.evaluate("(tasks.completedCount / tasks.count) * 100", state: state)
        #expect(percent != nil)
        #expect(abs((percent ?? 0) - 33.3333) < 0.1)
    }

    @Test("Todo.mdui parses cleanly without errors or warnings")
    @MainActor
    func testTodoMduiParsing() {
        let pkgRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let workspaceRoot = pkgRoot.deletingLastPathComponent().deletingLastPathComponent()
        let candidates = [
            pkgRoot.appendingPathComponent("DemoMarkdownUI/DemoMarkdownUI/mdui/Todo.mdui"),
            workspaceRoot.appendingPathComponent("samples/mdui/Todo.mdui"),
            workspaceRoot.appendingPathComponent("apps/ios/DemoMarkdownUI/DemoMarkdownUI/mdui/Todo.mdui")
        ]
        guard let todoURL = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }),
              let content = try? String(contentsOf: todoURL, encoding: .utf8) else {
            return
        }

        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(!accumulator.UIBlocks.isEmpty)
        #expect(accumulator.parsedVariables["tasks"] != nil)
        #expect(parser.parsedRecords["tasks"]?.count == 3)

        // Verify that the "Add New Task" section places both the text field and action button inside the row group
        var foundRowWithInputAndAction = false
        func checkBlocks(_ blocks: [ParsedBlockType]) {
            for b in blocks {
                if case .group(let grp, let children) = b {
                    if grp.style == .row || grp.attributes["layout"] == "row" {
                        let hasInput = children.contains { if case .input(let inp, _) = $0, inp.id == "newTaskTitle" { return true }; return false }
                        let hasAction = children.contains { if case .action = $0 { return true }; return false }
                        if hasInput && hasAction {
                            foundRowWithInputAndAction = true
                        }
                    }
                    checkBlocks(children)
                }
            }
        }
        checkBlocks(accumulator.UIBlocks)
        #expect(foundRowWithInputAndAction, "Expected '::: row' to contain both newTaskTitle input and Add Task action as siblings")

        var foundTasksConditional = false
        for b in accumulator.UIBlocks {
            if case .conditional(let cond) = b {
                if case .ifElse(let expr) = cond.kind {
                    if expr.evaluate(state: accumulator.parsedVariables) {
                        foundTasksConditional = true
                    }
                }
            }
        }
        #expect(foundTasksConditional, "Tasks list conditional should evaluate to true when tasks are present")
    }

    @Test("Row group with input field and action button are parsed as siblings in single row")
    @MainActor
    func testRowGroupWithInputAndActionInSingleRow() {
        let md = """
        ::: card
        ::: row
        ??? newTaskTitle
        placeholder: Enter task title...
        required
        ???

        [Add Task](<action:none>){primary}
        :::
        :::
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        guard case .group(let card, let cardChildren) = accumulator.UIBlocks.first,
              card.style == .card,
              let rowBlock = cardChildren.first,
              case .group(let row, let rowChildren) = rowBlock,
              row.style == .row else {
            Issue.record("Failed to parse outer card and inner row")
            return
        }

        #expect(rowChildren.count == 2)
        guard case .input(let input, _) = rowChildren[0],
              case .action(let action, _) = rowChildren[1] else {
            Issue.record("Expected first child to be input and second to be action")
            return
        }

        #expect(input.id == "newTaskTitle")
        #expect(action.attributes["style"] == "primary")

        // Also test view evaluation
        let view = MarkdownView(markdown: md)
        let _ = view.body
    }

    @Test("Toggle input binds directly to array element property via subscript path")
    @MainActor
    func testToggleInputBoundToArrayProperty() {
        let md = """
        @tasks([{"id": "t1", "title": "Buy milk", "isCompleted": false}])

        ??? tasks[t1].isCompleted
        type: toggle
        label: Buy milk
        ???
        """

        let view = MarkdownView(markdown: md)
        let _ = view.body

        let toggleInput = MarkdownInput(
            id: "tasks[t1].isCompleted",
            typeOf: .toggle(ToggleConfig()),
            label: "Buy milk"
        )
        let inputView = MarkdownInputView(input: toggleInput) { EmptyView() }
        let _ = inputView.body

        var state: [String: MarkdownVariable] = [
            "tasks": .array([
                .object(["id": "t1", "title": "Buy milk", "isCompleted": false])
            ])
        ]
        _ = MarkdownArrayActionEngine.updatePath(key: "tasks[t1].isCompleted", value: "true", toggle: false, state: &state)
        #expect(state["tasks"]?[0]?["isCompleted"]?.boolValue == true)
    }

    @Test("Toggle input with title in body parses correctly and toggles")
    @MainActor
    func testToggleInputWithBodyNotes() {
        let md = """
        @tasks([{"id": "t1", "title": "Buy milk", "isCompleted": false}])

        ~~~ tasks as task
        ??? tasks[{{task.id}}].isCompleted
        type: toggle
        style: plain
        ---
        {{task.title}}
        ???
        ~~~
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(!accumulator.UIBlocks.isEmpty)

        func findInputs(in blocks: [ParsedBlockType]) -> [MarkdownInput] {
            var result: [MarkdownInput] = []
            for b in blocks {
                switch b {
                case .input(let type, _):
                    result.append(type)
                case .group(_, let children):
                    result.append(contentsOf: findInputs(in: children))
                default:
                    break
                }
            }
            return result
        }

        // Verify that the parsed input has typeOf == .toggle, NOT .text!
        let allInputs = findInputs(in: accumulator.UIBlocks)
        #expect(!allInputs.isEmpty)
        let foundToggle = allInputs.contains { input in
            if case .toggle = input.typeOf { return true }
            return false
        }
        #expect(foundToggle, "Input with type: toggle must parse as .toggle, not .text")

        var state: [String: MarkdownVariable] = [
            "tasks": .array([
                .object(["id": "t1", "title": "Buy milk", "isCompleted": false])
            ])
        ]

        // Simulate toggling via subscript action or binding
        _ = MarkdownArrayActionEngine.updatePath(key: "tasks[t1].isCompleted", value: "", toggle: true, state: &state)
        #expect(state["tasks"]?[0]?["isCompleted"]?.boolValue == true)

        _ = MarkdownArrayActionEngine.updatePath(key: "tasks[t1].isCompleted", value: "", toggle: true, state: &state)
        #expect(state["tasks"]?[0]?["isCompleted"]?.boolValue == false)
    }

    @Test("Reset demo tasks action restores task array from empty state")
    @MainActor
    func testResetDemoTasksAction() {
        var state: [String: MarkdownVariable] = [
            "tasks": .array([])
        ]
        #expect(state["tasks"]?.arrayValue?.isEmpty == true)

        let triggerStr = "set:tasks=[{\"id\":\"task-1\",\"title\":\"Review pull request and architecture\",\"isCompleted\":false},{\"id\":\"task-2\",\"title\":\"Implement dynamic case evaluation\",\"isCompleted\":false},{\"id\":\"task-3\",\"title\":\"Verify 100% test coverage\",\"isCompleted\":false}]"
        let triggers = ActionHandler.parseTriggers(triggerStr)
        #expect(!triggers.isEmpty)
        guard let first = triggers.first, case .setState(let key, let value) = first else {
            Issue.record("Expected setState trigger, got \(triggers)")
            return
        }
        #expect(key == "tasks")
        state[key]?.assign(value)
        #expect(state["tasks"]?.arrayValue?.count == 3)
        #expect(state["tasks"]?[0]?["title"]?.stringValue == "Review pull request and architecture")
    }

    @Test("RuleExpr evaluates computed expression variable like totalTasks")
    func testRuleExprComputedVariable() {
        var state: [String: MarkdownVariable] = [
            "tasks": .array([
                .object(["id": "t1", "title": "A", "isCompleted": false]),
                .object(["id": "t2", "title": "B", "isCompleted": false]),
                .object(["id": "t3", "title": "C", "isCompleted": false])
            ]),
            "totalTasks": .string("tasks.count")
        ]
        let exprGT = MarkdownRuleExprParser.parse("totalTasks > 0")!
        #expect(exprGT.evaluate(state: state) == true)
        let exprEQ = MarkdownRuleExprParser.parse("totalTasks == 0")!
        #expect(exprEQ.evaluate(state: state) == false)

        // When tasks are cleared:
        state["tasks"] = .array([])
        #expect(exprGT.evaluate(state: state) == false)
        #expect(exprEQ.evaluate(state: state) == true)
    }
}
