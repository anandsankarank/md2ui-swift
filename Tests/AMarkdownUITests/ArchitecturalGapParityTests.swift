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

    @Test("Inline styles disallow raw #hex literals and resolve semantic/host-registered palettes")
    func testInlineHexStyleColors() {
        // Host Swift code can still build colors via Color(hex:) to register in a palette.
        let brandColor = Color(hex: "#38bdf8")
        #expect(brandColor != nil)

        // Direct #hex in .mdui markup is disallowed (not parsed as a styled color token).
        let (hexBlocks, _) = parseBlocks("{#38bdf8}Sky Blue Text{}")
        guard let hexFirst = hexBlocks.first, case .paragraph(let hexAttr) = hexFirst else {
            Issue.record("Expected paragraph")
            return
        }
        let hexResolved = hexAttr.resolvedWithPalettes(fontPalette: .default, colorPalette: .default)
        #expect(!hexResolved.runs.contains { $0.foregroundColor != nil })

        // Semantic/host-registered palette tokens resolve cleanly.
        let customPalette = MarkdownColorPalette(["brand": brandColor!])
        let (brandBlocks, _) = parseBlocks("{.title2, brand}Sky Blue Text{}")
        guard let brandFirst = brandBlocks.first, case .paragraph(let brandAttr) = brandFirst else {
            Issue.record("Expected paragraph")
            return
        }
        let brandResolved = brandAttr.resolvedWithPalettes(fontPalette: .default, colorPalette: customPalette)
        #expect(brandResolved.runs.contains { $0.foregroundColor == brandColor && $0.font != nil })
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

    // MARK: - 6. Claude Review Parity: AST Traversal, Active-Branch Validation, SafeRegex, Decimal Modulo, Deterministic IDs, Shared Conformance

    @Test("Form validator traverses inputs inside accordion, blockquote, and action containers")
    func testFormValidatorTraversesNestedContainers() {
        let md = """
        ^^^ Account Settings
        ??? accordionEmail
        typeOf: email
        default: "nested@example.com"
        required: "Accordion email required"
        ???
        ^^^

        > ??? quotePhone
        > typeOf: phone
        > required: "Quote phone required"
        > ???
        """
        let (blocks, rules) = parseBlocks(md)
        let allInputs = MarkdownFormValidator.collectInputs(from: blocks)
        let ids = Set(allInputs.map(\.id))
        #expect(ids.contains("accordionEmail"))
        #expect(ids.contains("quotePhone"))

        let defaults = MarkdownFormValidator.initializeStandardInputs(from: blocks)
        #expect(defaults["accordionEmail"] == .string("nested@example.com"))

        let errors = MarkdownFormValidator.validate(
            variables: [],
            blocks: blocks,
            values: ["accordionEmail": .string("invalid-email"), "quotePhone": .string("")],
            documentRules: rules
        )
        #expect(errors["accordionEmail"] == "Please enter a valid email address")
        #expect(errors["quotePhone"] == "Quote phone required")
    }

    @Test("Active-branch validation skips required inputs inside hidden ||| and ::: (if: ...) blocks")
    func testActiveBranchValidationSkipsHiddenBranches() {
        let md = """
        @showExtra(false)
        ??? visibleName
        typeOf: text
        required: "Visible name required"
        ???
        ||| @showExtra
        ??? hiddenSecret
        typeOf: text
        required: "Hidden secret required"
        ???
        |||
        ::: card (if: @showExtra)
        ??? hiddenCardField
        typeOf: text
        required: "Hidden card field required"
        ???
        :::
        """
        let (blocks, rules) = parseBlocks(md)

        let errorsWhenHidden = MarkdownFormValidator.validate(
            variables: [],
            blocks: blocks,
            values: ["showExtra": .bool(false), "visibleName": .string("Anand")],
            documentRules: rules
        )
        #expect(errorsWhenHidden.isEmpty)

        let errorsWhenVisible = MarkdownFormValidator.validate(
            variables: [],
            blocks: blocks,
            values: ["showExtra": .bool(true), "visibleName": .string("Anand")],
            documentRules: rules
        )
        #expect(errorsWhenVisible["hiddenSecret"] == "Hidden secret required")
        #expect(errorsWhenVisible["hiddenCardField"] == "Hidden card field required")
    }

    @Test("Rule expression supports 2-arg matches(field, pattern), decimal modulo, @ sigils, and ReDoS guard")
    func testRuleExprMatchesDecimalModuloAndSafeRegex() {
        let matchExpr = MarkdownRuleExprParser.parse("!matches(code, ^[A-Z]{3}$)")
        #expect(matchExpr != nil)
        #expect(matchExpr?.evaluate(state: ["code": .string("ABC")]) == false)
        #expect(matchExpr?.evaluate(state: ["code": .string("ab1")]) == true)

        let decModExpr = MarkdownRuleExprParser.parse("qty % 0.5 != 0")
        #expect(decModExpr != nil)
        #expect(decModExpr?.evaluate(state: ["qty": .number(1.5)]) == false)
        #expect(decModExpr?.evaluate(state: ["qty": .number(1.25)]) == true)

        // ReDoS safety check rejects nested quantifiers
        #expect(MarkdownRuleExpr.isSafeRegexPattern("^[A-Z]{3}$") == true)
        #expect(MarkdownRuleExpr.isSafeRegexPattern("(a+)+$") == false)
        let unsafeExpr = MarkdownRuleExprParser.parse("code ~= (a+)+$")
        #expect(unsafeExpr?.evaluate(state: ["code": .string("aaaaaaaaaaaaaaaaaaaa!")]) == false)
    }

    @Test("Deterministic IDs across re-parses and 3-part compound group styles")
    func testDeterministicIdsAndThreePartCompoundStyle() {
        let md = """
        ::: card+elevated+row (if: @show)
        Hello | World
        :::
        ||| @show
        Branch A
        |||
        """
        let (blocks1, _) = parseBlocks(md)
        let (blocks2, _) = parseBlocks(md)
        #expect(blocks1.count == 2)
        #expect(blocks2.count == 2)

        if case .conditional(let cond1) = blocks1[0],
           case .conditional(let cond2) = blocks2[0] {
            #expect(cond1.id == cond2.id)
            #expect(cond1.id == "group-cond-1")
            if let firstGroup = cond1.trueView.first, case .group(let grp, _) = firstGroup {
                #expect(grp.style == .card)
                #expect(grp.attributes["layout"] == "row")
            } else {
                Issue.record("Expected group inside conditional true branch")
            }
        } else {
            Issue.record("Expected conditional wrapper around group")
        }

        if case .conditional(let c1) = blocks1[1],
           case .conditional(let c2) = blocks2[1] {
            #expect(c1.id == c2.id)
            #expect(c1.id == "cond-1")
        } else {
            Issue.record("Expected second conditional block")
        }
    }

    @Test("Shared cross-platform conformance fixtures pass on Swift")
    func testSharedConformanceFixtures() throws {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let repoRoot = testFileURL
            .deletingLastPathComponent() // AMarkdownUITests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // swift
            .deletingLastPathComponent() // packages
            .deletingLastPathComponent() // MD2UI
        let fixtureURL = repoRoot.appendingPathComponent("spec/conformance/shared-conformance-fixtures.json")
        let data = try Data(contentsOf: fixtureURL)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        func toState(_ raw: [String: Any]) -> [String: MarkdownVariable] {
            var state: [String: MarkdownVariable] = [:]
            for (k, v) in raw {
                if let b = v as? Bool {
                    state[k] = .bool(b)
                } else if let n = v as? NSNumber {
                    if CFGetTypeID(n) == CFBooleanGetTypeID() {
                        state[k] = .bool(n.boolValue)
                    } else {
                        state[k] = .number(n.doubleValue)
                    }
                } else if let s = v as? String {
                    state[k] = .string(s)
                }
            }
            return state
        }

        let interpolationCases = try #require(json["interpolationCases"] as? [[String: Any]])
        for testCase in interpolationCases {
            let template = try #require(testCase["template"] as? String)
            let stateDict = (testCase["state"] as? [String: Any]) ?? [:]
            let actual = template.resolvingInterpolations(state: toState(stateDict))
            if let expected = testCase["expected"] as? String {
                #expect(actual == expected)
            }
            if let expectedContains = testCase["expectedContains"] as? String {
                #expect(actual.contains(expectedContains))
            }
        }

        let ruleCases = try #require(json["ruleCases"] as? [[String: Any]])
        for ruleCase in ruleCases {
            let exprStr = try #require(ruleCase["expr"] as? String)
            let passState = toState(try #require(ruleCase["passState"] as? [String: Any]))
            let failState = toState(try #require(ruleCase["failState"] as? [String: Any]))
            let parsed = try #require(MarkdownRuleExprParser.parse(exprStr))
            // In A-MarkdownUI validation rules, `expr -> "error"` triggers the error when `expr` evaluates to true.
            #expect(parsed.evaluate(state: passState) == false, "Rule \(exprStr) should pass (evaluate to false) on passState")
            #expect(parsed.evaluate(state: failState) == true, "Rule \(exprStr) should fail (evaluate to true) on failState")
        }

        let branchCases = try #require(json["activeBranchValidationCases"] as? [[String: Any]])
        for branchCase in branchCases {
            let md = try #require(branchCase["markdown"] as? String)
            let stateWhenHidden = toState(try #require(branchCase["stateWhenHidden"] as? [String: Any]))
            let expectedHidden = Set(try #require(branchCase["expectedErrorFieldsWhenHidden"] as? [String]))
            let stateWhenVisible = toState(try #require(branchCase["stateWhenVisible"] as? [String: Any]))
            let expectedVisible = Set(try #require(branchCase["expectedErrorFieldsWhenVisible"] as? [String]))

            let (blocks, rules) = parseBlocks(md)
            let errorsHidden = MarkdownFormValidator.validate(
                variables: [],
                blocks: blocks,
                values: stateWhenHidden,
                documentRules: rules
            )
            #expect(Set(errorsHidden.keys) == expectedHidden)

            let errorsVisible = MarkdownFormValidator.validate(
                variables: [],
                blocks: blocks,
                values: stateWhenVisible,
                documentRules: rules
            )
            #expect(Set(errorsVisible.keys) == expectedVisible)
        }
    }

    @Test("Standard input initialization honors default values for text and number inputs")
    func testTextAndNumberInputDefaultsInitialized() {
        let md = """
        ??? name text default:"Alice"
        ??? qty number default:5
        """
        let (blocks, _) = parseBlocks(md)
        let seeded = MarkdownFormValidator.initializeStandardInputs(from: blocks)
        #expect(seeded["name"] == .string("Alice"))
        #expect(seeded["qty"] == .number(5))
    }
}
