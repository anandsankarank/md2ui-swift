//
//  MarkdownArithmeticTests.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/17/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("Markdown Arithmetic & Interpolation Tests")
struct MarkdownArithmeticTests {

    // MARK: - Basic Arithmetic Operations

    @Test("Addition and subtraction")
    func testAdditionAndSubtraction() {
        let state: [String: MarkdownVariable] = [:]
        #expect(MarkdownArithmeticEvaluator.evaluate("2 + 3", state: state) == 5.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("10 - 4", state: state) == 6.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("10 - 4 - 2", state: state) == 4.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("1.5 + 2.25", state: state) == 3.75)
    }

    @Test("Multiplication and division")
    func testMultiplicationAndDivision() {
        let state: [String: MarkdownVariable] = [:]
        #expect(MarkdownArithmeticEvaluator.evaluate("3 * 4", state: state) == 12.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("20 / 4", state: state) == 5.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("2.5 * 4", state: state) == 10.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("7 / 2", state: state) == 3.5)
    }

    @Test("Operator precedence")
    func testOperatorPrecedence() {
        let state: [String: MarkdownVariable] = [:]
        #expect(MarkdownArithmeticEvaluator.evaluate("2 + 3 * 4", state: state) == 14.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("(2 + 3) * 4", state: state) == 20.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("100 - 10 * 5", state: state) == 50.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("(100 - 10) * 5", state: state) == 450.0)
    }

    @Test("Unary operators")
    func testUnaryOperators() {
        let state: [String: MarkdownVariable] = [:]
        #expect(MarkdownArithmeticEvaluator.evaluate("-5 + 10", state: state) == 5.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("+5 + 10", state: state) == 15.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("-(2 + 3)", state: state) == -5.0)
    }

    // MARK: - Modulo and Percentage

    @Test("Modulo operations (% and mod)")
    func testModulo() {
        let state: [String: MarkdownVariable] = [:]
        #expect(MarkdownArithmeticEvaluator.evaluate("10 % 3", state: state) == 1.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("14 mod 5", state: state) == 4.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("20 % 5", state: state) == 0.0)
    }

    @Test("Division by zero safety")
    func testDivisionByZero() {
        let state: [String: MarkdownVariable] = [:]
        #expect(MarkdownArithmeticEvaluator.evaluate("10 / 0", state: state) == 0.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("10 % 0", state: state) == 0.0)
    }

    @Test("Percentage operations")
    func testPercentage() {
        let state: [String: MarkdownVariable] = [:]
        #expect(MarkdownArithmeticEvaluator.evaluate("15%", state: state) == 0.15)
        #expect(MarkdownArithmeticEvaluator.evaluate("100 * 15%", state: state) == 15.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("200 * 8.25%", state: state) == 16.5)
        #expect(MarkdownArithmeticEvaluator.evaluate("100 - (100 * 20%)", state: state) == 80.0)
    }

    // MARK: - State Variable Lookup

    @Test("Arithmetic with state variables")
    func testStateVariables() {
        let state: [String: MarkdownVariable] = [
            "headphonePrice": .number(299.99),
            "headphoneQty": .number(2),
            "taxRate": .number(0.0825),
            "shipping": .number(15.00)
        ]

        let itemTotal = MarkdownArithmeticEvaluator.evaluate("headphonePrice * headphoneQty", state: state)
        #expect(itemTotal != nil)
        #expect(abs((itemTotal ?? 0) - 599.98) < 0.001)

        let tax = MarkdownArithmeticEvaluator.evaluate("headphonePrice * headphoneQty * taxRate", state: state)
        #expect(tax != nil)
        #expect(abs((tax ?? 0) - 49.49835) < 0.001)

        let grandTotal = MarkdownArithmeticEvaluator.evaluate("(headphonePrice * headphoneQty) + shipping", state: state)
        #expect(grandTotal != nil)
        #expect(abs((grandTotal ?? 0) - 614.98) < 0.001)
    }

    @Test("Safe identification of non-arithmetic strings")
    func testNonArithmeticSafety() {
        let state: [String: MarkdownVariable] = [
            "step": .string("checkout")
        ]
        #expect(!MarkdownArithmeticEvaluator.hasArithmeticOperators("checkout"))
        #expect(!MarkdownArithmeticEvaluator.hasArithmeticOperators("cart"))
        #expect(MarkdownArithmeticEvaluator.evaluate("checkout", state: state) == nil)

        // Strings with hyphens that are not arithmetic expressions should return nil
        #expect(MarkdownArithmeticEvaluator.evaluate("same-day", state: state) == nil)
    }

    // MARK: - String Interpolation with Arithmetic

    @Test("Interpolation with arithmetic expressions")
    func testInterpolationArithmetic() {
        let state: [String: MarkdownVariable] = [
            "headphonePrice": .number(299.99),
            "headphoneQty": .number(2),
            "subtotal": .number(599.98)
        ]

        let plain = "Item Total: {{ headphonePrice * headphoneQty }}"
        let resolved = plain.resolvingInterpolations(state: state)
        #expect(resolved == "Item Total: 599.98")

        let withFilter = "Item Total: {{ headphonePrice * headphoneQty | currency }}"
        let resolvedFilter = withFilter.resolvingInterpolations(state: state)
        #expect(resolvedFilter.contains("599.98"))

        let sumInterpolation = "Grand Total: {{ subtotal + 15 | currency }}"
        let resolvedSum = sumInterpolation.resolvingInterpolations(state: state)
        #expect(resolvedSum.contains("614.98"))
    }

    @Test("Currency formatting enforces 2 decimal points and currency symbol")
    func testCurrencyFormattingTwoDecimalPoints() {
        let state: [String: MarkdownVariable] = [
            "headphonePrice": .number(199.00),
            "headphoneQty": .number(1),
            "cablePrice": .number(29.00),
            "cableQty": .number(2),
            "walletPrice": .number(60.00),
            "walletQty": .number(1),
            "shippingFee": .number(0.00)
        ]

        // 29 * 2 = 58 -> $58.00
        let lineItem1 = "{{ cablePrice * cableQty | currency }}".resolvingInterpolations(state: state)
        #expect(lineItem1 == "$58.00")

        // 60 * 1 = 60 -> $60.00
        let lineItem2 = "{{ walletPrice * walletQty | currency }}".resolvingInterpolations(state: state)
        #expect(lineItem2 == "$60.00")

        // 199 + 58 + 60 = 317 -> $317.00
        let subtotal = "{{ headphonePrice * headphoneQty + cablePrice * cableQty + walletPrice * walletQty | currency }}".resolvingInterpolations(state: state)
        #expect(subtotal == "$317.00")

        // 0 -> $0.00
        let shipping = "{{ shippingFee | currency }}".resolvingInterpolations(state: state)
        #expect(shipping == "$0.00")

        // 317 * 0.0825 = 26.1525 -> $26.15
        let tax = "{{ (headphonePrice * headphoneQty + cablePrice * cableQty + walletPrice * walletQty) * 8.25% | currency }}".resolvingInterpolations(state: state)
        #expect(tax == "$26.15")

        // 317 * 1.0825 = 343.1525 -> $343.15
        let total = "{{ (headphonePrice * headphoneQty + cablePrice * cableQty + walletPrice * walletQty) * 1.0825 + shippingFee | currency }}".resolvingInterpolations(state: state)
        #expect(total == "$343.15")
    }

    @Test("AttributedString interpolation with arithmetic")
    func testAttributedStringInterpolation() {
        let state: [String: MarkdownVariable] = [
            "price": .number(50.0),
            "qty": .number(3)
        ]

        var attr = AttributedString("Total: ")
        var interpSegment = AttributedString("price * qty")
        interpSegment.markdownInterpolation = MarkdownInterpolation(key: "price * qty")
        attr.append(interpSegment)

        let resolved = attr.resolvingInterpolations(state: state)
        #expect(String(resolved.characters) == "Total: 150")
    }

    @Test("Markdown parser block interpolation with arithmetic")
    @MainActor
    func testMarkdownParserArithmetic() {
        let state: [String: MarkdownVariable] = [
            "price": .number(50.0),
            "qty": .number(3)
        ]
        let md = "Total: {{ price * qty }}"
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        if case .paragraph(let text) = accumulator.UIBlocks.first {
            let resolved = text.resolvingInterpolations(state: state)
            #expect(String(resolved.characters) == "Total: 150")
        }
    }

    // MARK: - State Mutation in MarkdownView

    @Test("Action setState with arithmetic evaluation")
    @MainActor
    func testSetStateWithArithmetic() async {
        let action = MarkdownAction(
            id: "btn-increment",
            triggers: [
                .setState(key: "qty", value: "qty + 1"),
                .setState(key: "total", value: "price * (qty + 1)")
            ],
            style: .secondary
        )
        #expect(action.triggers.count == 2)
        if case .setState(let key, let val) = action.triggers[0] {
            #expect(key == "qty")
            #expect(val == "qty + 1")
            let state: [String: MarkdownVariable] = ["qty": .number(2)]
            let result = MarkdownArithmeticEvaluator.evaluate(val, state: state)
            #expect(result == 3.0)
        }
    }

    @Test("MarkdownURLRouter routes action:set: to setState trigger")
    func testCartURLRouterActionSet() {
        let url = URL(string: "action:set:headphoneQty=headphoneQty%20%2B%201")!
        let result = MarkdownURLRouter.handle(url: url)
        if case .actionTrigger(let trigger) = result {
            if case .setState(let key, let val) = trigger {
                #expect(key == "headphoneQty")
                #expect(val == "headphoneQty + 1")
            } else {
                #expect(Bool(false), "Expected setState trigger")
            }
        } else {
            #expect(Bool(false), "Expected actionTrigger result")
        }
    }

    @Test("Cart arithmetic workflow: inc, dec, remove and total calculation")
    func testCartArithmeticWorkflow() {
        var state: [String: MarkdownVariable] = [
            "headphonePrice": .number(199.00),
            "headphoneQty": .number(1),
            "cablePrice": .number(29.00),
            "cableQty": .number(1),
            "walletPrice": .number(60.00),
            "walletQty": .number(1),
            "shippingFee": .number(0.00)
        ]

        let subtotalExpr = "headphonePrice * headphoneQty + cablePrice * cableQty + walletPrice * walletQty"
        let taxExpr = "(\(subtotalExpr)) * 8.25%"
        let totalExpr = "(\(subtotalExpr)) * 1.0825 + shippingFee"

        // Initial total: 199 + 29 + 60 = 288, tax = 23.76, total = 311.76
        #expect(MarkdownArithmeticEvaluator.evaluate(subtotalExpr, state: state) == 288.00)
        let initialTax = MarkdownArithmeticEvaluator.evaluate(taxExpr, state: state)!
        #expect(abs(initialTax - 23.76) < 0.001)
        let initialTotal = MarkdownArithmeticEvaluator.evaluate(totalExpr, state: state)!
        #expect(abs(initialTotal - 311.76) < 0.001)

        // Increment headphoneQty: headphoneQty = headphoneQty + 1 (1 -> 2)
        if let newHeadphoneQty = MarkdownArithmeticEvaluator.evaluate("headphoneQty + 1", state: state) {
            state["headphoneQty"] = .number(newHeadphoneQty)
        }
        #expect(state["headphoneQty"] == .number(2.0))
        #expect(MarkdownArithmeticEvaluator.evaluate(subtotalExpr, state: state) == 487.00)

        // Decrement cableQty: cableQty = cableQty - 1 (1 -> 0)
        if let newCableQty = MarkdownArithmeticEvaluator.evaluate("cableQty - 1", state: state) {
            state["cableQty"] = .number(newCableQty)
        }
        #expect(state["cableQty"] == .number(0.0))
        #expect(MarkdownArithmeticEvaluator.evaluate(subtotalExpr, state: state) == 458.00)

        // Remove wallet: set walletQty = 0
        state["walletQty"] = .number(0.0)
        #expect(MarkdownArithmeticEvaluator.evaluate(subtotalExpr, state: state) == 398.00)

        // Total for 2 headphones only: 398 * 1.0825 = 430.835
        let finalTotal = MarkdownArithmeticEvaluator.evaluate(totalExpr, state: state)!
        #expect(abs(finalTotal - 430.835) < 0.001)
    }

    @Test("Delivery method selection calculates shipping based on selection case without set action on inputs")
    @MainActor
    func testDeliveryMethodUpdatesShippingFeeAndTotal() {
        // Test parsing of pure singleSelection without set action attribute
        let line = "shipExpress: singleSelection \"Express Courier (1–2 Days) — $15.00\" group:shippingOption style:card"
        let frame = MarkdownInputHandler.parseSingleLine(remainder: line)
        #expect(frame != nil)
        #expect(frame?.id == "shipExpress")
        #expect(frame?.group == "shippingOption")
        #expect(frame?.attributes["set"] == nil)

        // Dynamic case expression for shippingFee based on selection type
        let feeCaseExpr = "case(shippingOption, shipExpress: 15.00, shipSameDay: 25.00, 0.00)"
        let nameCaseExpr = "case(shippingOption, shipExpress: 'Express Courier (1–2 Days)', shipSameDay: 'Same-Day Priority Dispatch', 'Standard Ground (3–5 Days)')"
        let ternaryExpr = "shippingOption == 'shipExpress' ? 15.00 : (shippingOption == 'shipSameDay' ? 25.00 : 0.00)"

        var state: [String: MarkdownVariable] = [
            "shippingOption": .string("shipGround"),
            "shippingFee": .string(feeCaseExpr),
            "shippingMethodName": .string(nameCaseExpr),
            "headphonePrice": .number(199.00),
            "headphoneQty": .number(1),
            "cablePrice": .number(29.00),
            "cableQty": .number(1),
            "walletPrice": .number(60.00),
            "walletQty": .number(1)
        ]

        let totalExpr = "(headphonePrice * headphoneQty + cablePrice * cableQty + walletPrice * walletQty) * 1.0825 + shippingFee"

        // Initial total with Free Ground Shipping (calculated as $0.00)
        #expect(MarkdownArithmeticEvaluator.evaluate("shippingFee", state: state) == 0.00)
        #expect(MarkdownArithmeticEvaluator.evaluate(ternaryExpr, state: state) == 0.00)
        #expect(MarkdownArithmeticEvaluator.evaluateString(nameCaseExpr, state: state) == "Standard Ground (3–5 Days)")
        let initialTotal = MarkdownArithmeticEvaluator.evaluate(totalExpr, state: state)!
        #expect(abs(initialTotal - 311.76) < 0.001)

        // Select Express Courier without any action/set attribute on the input
        let expressInput = MarkdownInput(
            id: "shipExpress",
            typeOf: .singleSelection(group: "shippingOption", style: .card),
            label: "Express Courier"
        )

        var errors: [String: String] = [:]
        let stateBinding = Binding<[String: MarkdownVariable]>(
            get: { state },
            set: { state = $0 }
        )
        let errorsBinding = Binding<[String: String]>(
            get: { errors },
            set: { errors = $0 }
        )

        let inputView = MarkdownInputView(input: expressInput) { EmptyView() }
        inputView.handleSingleSelectionTap(values: stateBinding, inputErrors: errorsBinding)

        #expect(state["shippingOption"] == .string("shipExpress"))

        // Dynamic case calculation evaluates shippingFee to 15.00
        #expect(MarkdownArithmeticEvaluator.evaluate("shippingFee", state: state) == 15.00)
        #expect(MarkdownArithmeticEvaluator.evaluate(ternaryExpr, state: state) == 15.00)
        #expect(MarkdownArithmeticEvaluator.evaluateString(nameCaseExpr, state: state) == "Express Courier (1–2 Days)")

        // Total should now dynamically include $15.00: 311.76 + 15.00 = 326.76
        let expressTotal = MarkdownArithmeticEvaluator.evaluate(totalExpr, state: state)!
        #expect(abs(expressTotal - 326.76) < 0.001)

        // Interpolation with currency filter evaluates to $326.76
        let formattedExpress = "{{ (headphonePrice * headphoneQty + cablePrice * cableQty + walletPrice * walletQty) * 1.0825 + shippingFee | currency }}".resolvingInterpolations(state: state)
        #expect(formattedExpress == "$326.76")

        // Select Same-Day Priority Dispatch
        let sameDayInput = MarkdownInput(
            id: "shipSameDay",
            typeOf: .singleSelection(group: "shippingOption", style: .card),
            label: "Same-Day Priority Dispatch"
        )
        let sameDayView = MarkdownInputView(input: sameDayInput) { EmptyView() }
        sameDayView.handleSingleSelectionTap(values: stateBinding, inputErrors: errorsBinding)

        #expect(state["shippingOption"] == .string("shipSameDay"))

        // Dynamic case calculation evaluates shippingFee to 25.00
        #expect(MarkdownArithmeticEvaluator.evaluate("shippingFee", state: state) == 25.00)
        #expect(MarkdownArithmeticEvaluator.evaluate(ternaryExpr, state: state) == 25.00)
        #expect(MarkdownArithmeticEvaluator.evaluateString(nameCaseExpr, state: state) == "Same-Day Priority Dispatch")

        // Total should now dynamically include $25.00: 311.76 + 25.00 = 336.76
        let sameDayTotal = MarkdownArithmeticEvaluator.evaluate(totalExpr, state: state)!
        #expect(abs(sameDayTotal - 336.76) < 0.001)

        // Formatted display should include currency and 2 decimal points
        let formattedSameDay = "{{ (headphonePrice * headphoneQty + cablePrice * cableQty + walletPrice * walletQty) * 1.0825 + shippingFee | currency }}".resolvingInterpolations(state: state)
        #expect(formattedSameDay == "$336.76")
    }

    @Test("Computed formulas @subtotal, @tax, and @total resolve recursively and format cleanly")
    func testComputedFormulasSubtotalTaxTotal() {
        var state: [String: MarkdownVariable] = [
            "headphonePrice": .number(199.00),
            "headphoneQty": .number(1),
            "cablePrice": .number(29.00),
            "cableQty": .number(1),
            "walletPrice": .number(60.00),
            "walletQty": .number(1),
            "shippingOption": .string("shipGround"),
            "shippingFee": .string("case(shippingOption, shipExpress: 15.00, shipSameDay: 25.00, 0.00)"),
            "subtotal": .string("headphonePrice * headphoneQty + cablePrice * cableQty + walletPrice * walletQty"),
            "tax": .string("subtotal * 8.25%"),
            "total": .string("subtotal + tax + shippingFee"),
            "itemCount": .string("headphoneQty + cableQty + walletQty")
        ]

        #expect("{{ subtotal | currency }}".resolvingInterpolations(state: state) == "$288.00")
        #expect("{{ tax | currency }}".resolvingInterpolations(state: state) == "$23.76")
        #expect("{{ total | currency }}".resolvingInterpolations(state: state) == "$311.76")
        #expect("{{ itemCount }}".resolvingInterpolations(state: state) == "3")

        // Switch to express courier (+$15.00)
        state["shippingOption"] = .string("shipExpress")
        #expect("{{ shippingFee | currency }}".resolvingInterpolations(state: state) == "$15.00")
        #expect("{{ total | currency }}".resolvingInterpolations(state: state) == "$326.76")

        // Increase headphone quantity (+$199.00)
        state["headphoneQty"] = .number(2)
        #expect("{{ itemCount }}".resolvingInterpolations(state: state) == "4")
        #expect("{{ subtotal | currency }}".resolvingInterpolations(state: state) == "$487.00")
        #expect("{{ tax | currency }}".resolvingInterpolations(state: state) == "$40.18")
        #expect("{{ total | currency }}".resolvingInterpolations(state: state) == "$542.18")
    }

    @Test("Todo task list workflow: check/uncheck, delete, add, and live top summary")
    func testTodoTaskListWorkflow() {
        var state: [String: MarkdownVariable] = [
            "task1Active": .number(1),
            "task1Done": .number(1),
            "task2Active": .number(1),
            "task2Done": .number(0),
            "task3Active": .number(1),
            "task3Done": .number(0),
            "task4Active": .number(0),
            "task4Done": .number(0),
            "task5Active": .number(0),
            "task5Done": .number(0),
            "totalTasks": .string("task1Active + task2Active + task3Active + task4Active + task5Active"),
            "completedTasks": .string("(task1Active * task1Done) + (task2Active * task2Done) + (task3Active * task3Done) + (task4Active * task4Done) + (task5Active * task5Done)"),
            "pendingTasks": .string("totalTasks - completedTasks"),
            "completionPercent": .string("totalTasks > 0 ? (completedTasks / totalTasks) * 100 : 0")
        ]

        // Initial state: 3 active, 1 completed (33%)
        #expect("{{ totalTasks }}".resolvingInterpolations(state: state) == "3")
        #expect("{{ completedTasks }}".resolvingInterpolations(state: state) == "1")
        #expect("{{ pendingTasks }}".resolvingInterpolations(state: state) == "2")

        // Complete task 2: toggle task2Done 0 -> 1 (now 2 of 3 completed, 66.67%)
        state["task2Done"] = .number(1)
        #expect("{{ completedTasks }}".resolvingInterpolations(state: state) == "2")
        #expect("{{ pendingTasks }}".resolvingInterpolations(state: state) == "1")

        // Complete task 3: toggle task3Done 0 -> 1 (all 3 completed, 100%)
        state["task3Done"] = .number(1)
        #expect("{{ completedTasks }}".resolvingInterpolations(state: state) == "3")
        #expect("{{ pendingTasks }}".resolvingInterpolations(state: state) == "0")
        #expect("{{ completionPercent }}".resolvingInterpolations(state: state) == "100")

        // Delete task 1: set task1Active = 0 (now 2 active, 2 completed)
        state["task1Active"] = .number(0)
        #expect("{{ totalTasks }}".resolvingInterpolations(state: state) == "2")
        #expect("{{ completedTasks }}".resolvingInterpolations(state: state) == "2")
        #expect("{{ pendingTasks }}".resolvingInterpolations(state: state) == "0")

        // Quick add task 4: set task4Active = 1, task4Done = 0 (now 3 active, 2 completed)
        state["task4Active"] = .number(1)
        state["task4Done"] = .number(0)
        #expect("{{ totalTasks }}".resolvingInterpolations(state: state) == "3")
        #expect("{{ completedTasks }}".resolvingInterpolations(state: state) == "2")
        #expect("{{ pendingTasks }}".resolvingInterpolations(state: state) == "1")
    }

    @Test("Math rounding functions round, floor, ceil, and abs evaluate correctly")
    func testRoundingAndMathFunctions() {
        let state: [String: MarkdownVariable] = [
            "rawPercent": .number(33.333333),
            "negativeVal": .number(-42.7)
        ]

        #expect(MarkdownArithmeticEvaluator.evaluate("round(33.333333)", state: [:]) == 33.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("round(33.6)", state: [:]) == 34.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("floor(33.9)", state: [:]) == 33.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("ceil(33.1)", state: [:]) == 34.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("abs(-42.5)", state: [:]) == 42.5)

        #expect("{{ round(rawPercent) }}".resolvingInterpolations(state: state) == "33")
        #expect("{{ abs(negativeVal) }}".resolvingInterpolations(state: state) == "42.7")
        #expect("{{ floor(abs(negativeVal)) }}".resolvingInterpolations(state: state) == "42")
    }
}
