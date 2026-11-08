//
//  ArchitecturalGapParityTests.swift
//  MarkdownUITests
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("Architectural Gap Parity Tests")
@MainActor
struct ArchitecturalGapParityTests {

    private func parseBlocks(_ markdown: String) -> (blocks: [ParsedBlockType], rules: [String: [MarkdownValidationRule]]) {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return (accumulator.UIBlocks, parser.parsedRules)
    }

    private func resolvedText(_ markdown: String, state: [String: MarkdownVariable]) -> String? {
        let (blocks, _) = parseBlocks(markdown)
        guard let first = blocks.first, case .paragraph(let attr) = first else { return nil }
        return String(attr.resolvingInterpolations(state: state).characters)
    }

    // MARK: - 1. Standalone /// Document Validation Rules

    @Test("Standalone /// rules are evaluated alongside block-level input rules")
    func testStandaloneDocumentValidationRules() async {
        let md = """
        ??? email
        type: email
        label: Email
        ???

        ??? age
        type: number
        label: Age
        rule: age > 120 -> "Invalid age"
        ???

        /// email: empty -> "Email is required"
        /// age < 18 -> "Must be 18 or older"
        """

        let (blocks, rules) = parseBlocks(md)
        #expect(rules["email"]?.count == 1)
        #expect(rules["age"]?.count == 1)

        // Both documentRules and block-level rules must be evaluated when blocks are passed
        let errorsUnderage = MarkdownFormValidator.validate(
            variables: ["email", "age"],
            blocks: blocks,
            values: ["email": .string(""), "age": .number(16)],
            documentRules: rules,
            fallbackMarkdown: md
        )
        #expect(errorsUnderage["email"] == "Email is required")
        #expect(errorsUnderage["age"] == "Must be 18 or older")

        let errorsBlockRule = MarkdownFormValidator.validate(
            variables: ["email", "age"],
            blocks: blocks,
            values: ["email": .string("user@example.com"), "age": .number(150)],
            documentRules: rules,
            fallbackMarkdown: md
        )
        #expect(errorsBlockRule["email"] == nil)
        #expect(errorsBlockRule["age"] == "Invalid age")

        // Also verify MarkdownView.validate() uses parsedRules
        let view = MarkdownView(markdown: md)
        let viewErrors = view.validate(
            variables: ["email", "age"],
            blocks: blocks,
            values: ["email": .string(""), "age": .number(15)],
            documentRules: rules
        )
        #expect(viewErrors["email"] == "Email is required")
        #expect(viewErrors["age"] == "Must be 18 or older")
    }

    // MARK: - 2. Direct Dot/Bracket Path & Array Property Interpolation + Single-Pipe Currency/Date/Decimal

    @Test("Direct bracket path and array property interpolation in AttributedString and String")
    func testDirectBracketAndArrayPropertyInterpolation() {
        let state: [String: MarkdownVariable] = [
            "tasks": .array([
                .object(["id": .string("t1"), "title": .string("Ship Swift Parity"), "isCompleted": .bool(true)]),
                .object(["id": .string("t2"), "title": .string("Write Unit Tests"), "isCompleted": .bool(false)]),
                .object(["id": .string("t3"), "title": .string("Update Docs"), "isCompleted": .bool(true)])
            ]),
            "user": .object(["name": .string("Ada")])
        ]

        let text = resolvedText(
            "First: {{tasks[0].title}}, Total: {{tasks.count}}, Done: {{tasks.completedCount}}, Pending: {{tasks.pendingCount}}, User: {{user.name}}",
            state: state
        )
        #expect(text == "First: Ship Swift Parity, Total: 3, Done: 2, Pending: 1, User: Ada")

        let plain = "Task={{tasks[1].title}} ({{tasks.completedCount}}/{{tasks.count}})".resolvingInterpolations(state: state)
        #expect(plain == "Task=Write Unit Tests (2/3)")
    }

    @Test("Single-pipe currency:SYM, date:FMT, decimal, and string/numeric date formatting")
    func testSinglePipeFormatFiltersAndStringDateFormatting() {
        let state: [String: MarkdownVariable] = [
            "price": .number(49.5),
            "amount": .number(1234.56),
            "isoDate": .string("2026-09-18"),
            "slashDate": .string("2026/09/18"),
            "dateTimeStr": .string("2026-09-18T14:30:00"),
            "unixTs": .number(1_789_732_800)
        ]

        let euroText = resolvedText("Price: {{price | currency:€}}", state: state)
        #expect(euroText?.contains("€") == true)
        #expect(euroText?.contains("49.50") == true)

        let decimalText = resolvedText("Amount: {{amount | decimal}}", state: state)
        #expect(decimalText == "Amount: 1,234.56" || decimalText?.contains("1234") == true)

        let customDateText = resolvedText("Date: {{isoDate | date:yyyy-MM-dd}}", state: state)
        #expect(customDateText == "Date: 2026-09-18")

        let slashDateText = resolvedText("Slash: {{slashDate | date:yyyy-MM-dd}}", state: state)
        #expect(slashDateText == "Slash: 2026-09-18")

        let dtFormatted = resolvedText("DT: {{dateTimeStr | date:yyyy-MM-dd HH:mm}}", state: state)
        #expect(dtFormatted == "DT: 2026-09-18 14:30")

        let mediumDate = resolvedText("Medium: {{isoDate | date}}", state: state)
        #expect(mediumDate != "Medium: 2026-09-18")
        #expect(mediumDate?.contains("2026") == true)

        let numericDate = resolvedText("TS: {{unixTs | date:yyyy}}", state: state)
        #expect(numericDate == "TS: 2026")
    }

    // MARK: - 3. Modulo (%) Operator in MarkdownArithmeticEvaluator

    @Test("Modulo operator in MarkdownArithmeticEvaluator")
    func testModuloOperator() {
        let state: [String: MarkdownVariable] = ["count": .number(17), "step": .number(5)]
        #expect(MarkdownArithmeticEvaluator.evaluate("10 % 3", state: state) == 1.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("count % step", state: state) == 2.0)
        #expect(MarkdownArithmeticEvaluator.evaluate("10 % 0", state: state) == 0.0)
        #expect(resolvedText("Mod: {{count % step}}", state: state) == "Mod: 2")
    }

    // MARK: - 4. Single-Line Input (=) Attributes & Inline #hex Style Colors

    @Test("Single-line ??? input supports key=value attributes")
    func testSingleLineInputEqualsAttributes() {
        let md = """
        ??? name text placeholder="Enter full name" default="Alice" required
        ??? volume slider min=0 max=100 step=5 default=25
        """
        let (blocks, _) = parseBlocks(md)
        let inputs: [MarkdownInput] = blocks.compactMap {
            if case .input(let inp, _) = $0 { return inp }
            return nil
        }
        #expect(inputs.count == 2)

        if case .text(let textCfg) = inputs[0].typeOf {
            #expect(textCfg.placeholder == "Enter full name")
        } else {
            Issue.record("Expected text input")
        }
        #expect(inputs[0].attributes["default"] == "Alice")
        #expect(inputs[0].validationRules.count == 1)

        if case .slider(let sliderCfg) = inputs[1].typeOf {
            #expect(sliderCfg.min == 0)
            #expect(sliderCfg.max == 100)
            #expect(sliderCfg.step == 5)
            #expect(sliderCfg.defaultValue == 25)
        } else {
            Issue.record("Expected slider input")
        }
    }

    @Test("Inline #hex style colors resolve via Color(hex:)")
    func testInlineHexStyleColors() {
        let hexColor = Color(hex: "#38bdf8")
        #expect(hexColor != nil)

        let shortHex = Color(hex: "#f00")
        #expect(shortHex != nil)

        let paletteColor = MarkdownColorPalette.default.color(for: .color(for: "#38bdf8"))
        #expect(paletteColor == hexColor)

        let (blocks, _) = parseBlocks("{#38bdf8}Sky Blue Text{}")
        guard let first = blocks.first, case .paragraph(let attr) = first else {
            Issue.record("Expected paragraph")
            return
        }
        let resolved = attr.resolvedWithPalettes(fontPalette: .default, colorPalette: .default)
        let hasForeground = resolved.runs.contains { $0.foregroundColor != nil }
        #expect(hasForeground)
    }

    // MARK: - 5. Responsive Grid (columns:), Bare ::: chart, & Single-Section Accordion

    @Test("Grid honors authored columns attribute via ::: grid(2) and ::: grid columns:2")
    func testGridColumnsAttribute() {
        let md = """
        ::: grid(2)
        Card 1 | Card 2
        :::

        ::: grid columns:3
        A
        :::
        """
        let (blocks, _) = parseBlocks(md)
        #expect(blocks.count == 2)
        if case .group(let g1, _) = blocks[0] {
            #expect(g1.style == .grid)
            #expect(g1.attributes["columns"] == "2")
        } else {
            Issue.record("Expected first block to be grid group")
        }

        if case .group(let g2, _) = blocks[1] {
            #expect(g2.style == .grid)
            #expect(g2.attributes["columns"] == "3")
        } else {
            Issue.record("Expected second block to be grid group")
        }
    }

    @Test("Bare ::: chart maps to barChart / chart with .bar chartType")
    func testBareChartMapping() {
        let style = MarkdownGroup.Style.style(for: "chart")
        #expect(style == .barChart)
        #expect(style == .chart)
        #expect(style.isChart)
        #expect(style.chartType == .bar)
    }

    @Test("Single-section accordion does not duplicate content in defaultView and expandedView")
    func testSingleSectionAccordionNoDuplication() {
        let md = """
        ^^^
        Hidden single section body.
        ^^^

        ^^^ Custom Header
        Expanded body content only.
        ^^^
        """
        let (blocks, _) = parseBlocks(md)
        let accordions: [MarkdownAccordion] = blocks.compactMap {
            if case .accordion(_, let item) = $0 { return item }
            return nil
        }
        #expect(accordions.count == 2)

        // First: bare ^^^ -> defaultView has "Details", expandedView has "Hidden single section body."
        #expect(accordions[0].defaultView.count == 1)
        #expect(accordions[0].expandedView.count == 1)
        if case .paragraph(let headerAttr) = accordions[0].defaultView[0],
           case .paragraph(let bodyAttr) = accordions[0].expandedView[0] {
            #expect(String(headerAttr.characters) == "Details")
            #expect(String(bodyAttr.characters) == "Hidden single section body.")
        } else {
            Issue.record("Expected paragraph blocks in defaultView and expandedView")
        }

        // Second: ^^^ Custom Header -> defaultView has "Custom Header", expandedView has "Expanded body content only."
        #expect(accordions[1].defaultView.count == 1)
        #expect(accordions[1].expandedView.count == 1)
        if case .paragraph(let headerAttr) = accordions[1].defaultView[0],
           case .paragraph(let bodyAttr) = accordions[1].expandedView[0] {
            #expect(String(headerAttr.characters) == "Custom Header")
            #expect(String(bodyAttr.characters) == "Expanded body content only.")
        } else {
            Issue.record("Expected paragraph blocks in defaultView and expandedView")
        }
    }
}
