//
//  MarkdownFormInputTests.swift
//  MarkdownUI
//
import Testing
import Foundation
@testable import AMarkdownUI

// MARK: - Helpers

@MainActor
private func parseInputBlocks(_ markdown: String) -> [(input: MarkdownInput, blocks: [ParsedBlockType])] {
    let parser = MarkdownSAXParser(markdown: markdown)
    let accumulator = MarkdownUIAccumulator()
    parser.delegate = accumulator
    parser.parse()
    return accumulator.UIBlocks.compactMap { block in
        if case .input(let type, let blocks) = block { return (type, blocks) }
        return nil
    }
}

@MainActor
private func parseFirstInput(_ markdown: String) -> MarkdownInput? {
    parseInputBlocks(markdown).first?.input
}

// MARK: - Text Fields

@Suite("Text Field Parsing")
@MainActor
struct TextFieldParserTests {

    @Test("type: string infers text widget with .string valueType")
    func stringField() async {
        let input = parseFirstInput("""
            ??? username
            type: string
            ???
            """)
        guard case .text(let cfg) = input?.typeOf,
              case let .text(_, isSecure, inputMask) = cfg.widget else {
            Issue.record("Expected .text with .text widget"); return
        }
        #expect(cfg.valueType == .string)
        #expect(cfg.placeholder == nil)
        #expect(isSecure == false)
        #expect(inputMask == nil)
    }

    @Test("type: email infers text widget with .email valueType")
    func emailField() async {
        let input = parseFirstInput("""
            ??? email
            type: email
            ???
            """)
        guard case .text(let cfg) = input?.typeOf else { Issue.record("Expected .text"); return }
        #expect(cfg.valueType == .email)
    }

    @Test("type: phone infers text widget with .phone valueType")
    func phoneField() async {
        let input = parseFirstInput("""
            ??? phone
            type: phone
            ???
            """)
        guard case .text(let cfg) = input?.typeOf else { Issue.record("Expected .text"); return }
        #expect(cfg.valueType == .phone)
    }

    @Test("type: number infers text widget with .number valueType")
    func numberField() async {
        let input = parseFirstInput("""
            ??? count
            type: number
            ???
            """)
        guard case .text(let cfg) = input?.typeOf else { Issue.record("Expected .text"); return }
        #expect(cfg.valueType == .number)
    }

    @Test("type: decimal infers .decimal valueType")
    func decimalField() async {
        let input = parseFirstInput("""
            ??? price
            type: decimal
            ???
            """)
        guard case .text(let cfg) = input?.typeOf else { Issue.record("Expected .text"); return }
        #expect(cfg.valueType == .decimal)
    }

    @Test("secure: true creates a secure text field")
    func secureField() async {
        let input = parseFirstInput("""
            ??? pwd
            type: string
            secure: true
            ???
            """)
        guard case .text(let cfg) = input?.typeOf,
              case let .text(_, isSecure, _) = cfg.widget else {
            Issue.record("Expected .text with .text widget"); return
        }
        #expect(isSecure == true)
    }

    @Test("placeholder attribute is captured")
    func placeholderField() async {
        let input = parseFirstInput("""
            ??? username
            type: string
            placeholder: Enter your name
            ???
            """)
        guard case .text(let cfg) = input?.typeOf else { Issue.record("Expected .text"); return }
        #expect(cfg.placeholder == "Enter your name")
    }

    @Test("format attribute populates inputMask")
    func maskedField() async {
        let input = parseFirstInput("""
            ??? phone
            type: phone
            format: (###) ###-####
            ???
            """)
        guard case .text(let cfg) = input?.typeOf,
              case let .text(_, _, inputMask) = cfg.widget else {
            Issue.record("Expected .text with .text widget"); return
        }
        #expect(inputMask == "(###) ###-####")
    }

    @Test("textarea widget is parsed")
    func textareaField() async {
        let input = parseFirstInput("""
            ??? bio
            typeOf: textarea
            ???
            """)
        guard case .text(let cfg) = input?.typeOf,
              case .textarea = cfg.widget else {
            Issue.record("Expected .text with .textarea widget"); return
        }
    }

    @Test("lines: attribute is accepted but ignored — textarea height is a style/palette concern, not markdown content")
    func textareaLinesAttributeIsIgnored() async {
        let input = parseFirstInput("""
            ??? bio
            typeOf: textarea
            lines: 4
            ???
            """)
        guard case .text(let cfg) = input?.typeOf,
              case .textarea = cfg.widget else {
            Issue.record("Expected .text with .textarea widget"); return
        }
    }

    @Test("label attribute is captured")
    func labelField() async {
        let input = parseFirstInput("""
            ??? username
            type: string
            label: Username
            ???
            """)
        #expect(input?.label == "Username")
    }

    @Test("disabled attribute sets isDisabled")
    func disabledField() async {
        let input = parseFirstInput("""
            ??? readOnly
            type: string
            disabled: true
            ???
            """)
        #expect(input?.isDisabled == true)
    }
}

// MARK: - Slider

@Suite("Slider Parsing")
@MainActor
struct SliderParserTests {

    @Test("basic slider with min/max/step")
    func basicSlider() async {
        let input = parseFirstInput("""
            ??? rating
            typeOf: slider
            min: 0
            max: 10
            step: 1
            ???
            """)
        guard case .slider(let cfg) = input?.typeOf else { Issue.record("Expected .slider"); return }
        #expect(cfg.min == 0)
        #expect(cfg.max == 10)
        #expect(cfg.step == 1)
    }

    @Test("slider labels are parsed")
    func sliderWithLabels() async {
        let input = parseFirstInput("""
            ??? pain
            typeOf: slider
            min: 0
            max: 10
            step: 1
            labels: None | Moderate | Worst
            ???
            """)
        guard case .slider(let cfg) = input?.typeOf else { Issue.record("Expected .slider"); return }
        let labels = cfg.labels ?? []
        #expect(labels.count == 3)
        #expect(labels[0].text == "None")
        #expect(labels[1].text == "Moderate")
        #expect(labels[2].text == "Worst")
    }
}

// MARK: - Toggle

@Suite("Toggle Parsing")
@MainActor
struct ToggleParserTests {

    @Test("typeOf: toggle creates .toggle input")
    func basicToggle() async {
        let input = parseFirstInput("""
            ??? agree
            typeOf: toggle
            ???
            """)
        if case .toggle = input?.typeOf { } else {
            Issue.record("Expected .toggle input type")
        }
    }
}

// MARK: - Date Picker

@Suite("Date Picker Parsing")
@MainActor
struct DatePickerParserTests {

    @Test("typeOf: datePicker with date style")
    func datePicker() async {
        let input = parseFirstInput("""
            ??? birthday
            typeOf: datePicker
            style: date
            ???
            """)
        guard case .datePicker(let cfg) = input?.typeOf else { Issue.record("Expected .datePicker"); return }
        #expect(cfg.style == .date)
    }

    @Test("typeOf: datePicker with datetime style")
    func dateTimePicker() async {
        let input = parseFirstInput("""
            ??? appointment
            typeOf: datePicker
            style: datetime
            ???
            """)
        guard case .datePicker(let cfg) = input?.typeOf else { Issue.record("Expected .datePicker"); return }
        #expect(cfg.style == .datetime)
    }

    @Test("outputFormat attribute is captured")
    func outputFormat() async {
        let input = parseFirstInput("""
            ??? eventDate
            typeOf: datePicker
            style: date
            format: yyyy-MM-dd
            ???
            """)
        guard case .datePicker(let cfg) = input?.typeOf else { Issue.record("Expected .datePicker"); return }
        #expect(cfg.outputFormat == "yyyy-MM-dd")
    }
}

// MARK: - Selections

@Suite("Selections Parsing")
@MainActor
struct SelectionsParserTests {

    @Test("checkbox group produces .selections input")
    func checkboxGroup() async {
        let md = """
            ??? opt1
            typeOf: selections
            group: myChoices
            ---
            Option 1
            ???

            ??? opt2
            typeOf: selections
            group: myChoices
            ---
            Option 2
            ???
            """
        let blocks = parseInputBlocks(md)
        let selectionInput = blocks.first { input, _ in
            if case .selections = input.typeOf { return true }
            return false
        }
        #expect(selectionInput != nil)
    }

    @Test("radio group produces .singleSelection input")
    func radioGroup() async {
        let md = """
            ??? optA
            typeOf: singleSelection
            group: myRadio
            ---
            A
            ???
            """
        let blocks = parseInputBlocks(md)
        let radioInput = blocks.first { input, _ in
            if case .singleSelection = input.typeOf { return true }
            return false
        }
        #expect(radioInput != nil)
    }
}

// MARK: - Rule Definition Parsing

@Suite("Input Validation Parsing")
@MainActor
struct InputValidationParserTests {

    private func parseInputs(_ markdown: String) -> [MarkdownInput] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        var inputs: [MarkdownInput] = []
        for block in accumulator.UIBlocks {
            if case .input(let input, _) = block {
                inputs.append(input)
            }
        }
        return inputs
    }

    @Test("basic required rule is parsed")
    func basicRule() {
        let inputs = parseInputs("""
            ??? name
            required: Name is required.
            ???
            """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 1)
        #expect(inputs[0].validationRules[0].errorMessage == "Name is required.")
        #expect(inputs[0].validationRules[0].failsIf == .not(.truthy("name")))
    }

    @Test("multiple validation rules on single input are collected in order")
    func multipleRules() {
        let inputs = parseInputs("""
            ??? title
            required: Title is required.
            rule: length < 3 -> "Must be at least 3 characters."
            rule: length > 50 -> "Must not exceed 50 characters."
            ???
            """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 3)
        #expect(inputs[0].validationRules[0].errorMessage == "Title is required.")
        #expect(inputs[0].validationRules[1].errorMessage == "Must be at least 3 characters.")
        #expect(inputs[0].validationRules[2].errorMessage == "Must not exceed 50 characters.")
    }

    @Test("shorthand required and rule are parsed")
    func shorthandValidation() {
        let inputs = parseInputs("""
            ??? email type:email required:"Email is required" rule:"empty -> 'Empty'"
            """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 2)
        #expect(inputs[0].validationRules[0].errorMessage == "Email is required")
    }

    @Test("bare required keyword defaults message to field name")
    func bareRequired() {
        let inputs = parseInputs("""
            ??? username
            required
            ???
            """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 1)
        #expect(inputs[0].validationRules[0].errorMessage == "username is required")
    }
}

// MARK: - Rule Expression Parser

@Suite("Rule Expression Parser — Cross-Field")
struct CrossFieldExprParserTests {

    @Test("truthy — bare field name")
    func truthy() {
        #expect(MarkdownRuleExprParser.parse("name") == .truthy("name"))
    }

    @Test("true/false parse as boolean literals, not field lookups")
    func booleanLiterals() {
        #expect(MarkdownRuleExprParser.parse("true") == .literal(true))
        #expect(MarkdownRuleExprParser.parse("false") == .literal(false))
        #expect(MarkdownRuleExprParser.parse("TRUE") == .literal(true))
    }

    @Test("boolean literal combined with && evaluates without a matching state key")
    func booleanLiteralEvaluation() {
        let required = MarkdownRuleExprParser.parse("true && empty(choice_1)")
        let optional = MarkdownRuleExprParser.parse("false && empty(choice_3)")
        let state: [String: MarkdownVariable] = [:]
        #expect(required?.evaluate(state: state) == true)   // required, nothing selected -> fails
        #expect(optional?.evaluate(state: state) == false)  // optional -> never fails
    }

    @Test("not truthy — !field")
    func notTruthy() {
        #expect(MarkdownRuleExprParser.parse("!name") == .not(.truthy("name")))
    }

    @Test("equals — field=value")
    func equalsLiteral() {
        #expect(MarkdownRuleExprParser.parse("status=active") == .equals(field: "status", value: "active"))
    }

    @Test("notEquals — field!=value")
    func notEqualsLiteral() {
        #expect(MarkdownRuleExprParser.parse("status!=active") == .notEquals(field: "status", value: "active"))
    }

    @Test("equalsField — field=@other parses to .equalsField")
    func equalsField() {
        #expect(MarkdownRuleExprParser.parse("confirm=@password") == .equalsField(lhsField: "confirm", rhsField: "password"))
    }

    @Test("notEqualsField — field!=@other parses to .notEqualsField")
    func notEqualsField() {
        #expect(MarkdownRuleExprParser.parse("confirm!=@password") == .notEqualsField(lhsField: "confirm", rhsField: "password"))
    }

    @Test("equalsField does not affect literal equals")
    func equalsLiteralUnchanged() {
        #expect(MarkdownRuleExprParser.parse("role=admin") == .equals(field: "role", value: "admin"))
    }

    @Test("notEqualsField does not affect literal notEquals")
    func notEqualsLiteralUnchanged() {
        #expect(MarkdownRuleExprParser.parse("role!=admin") == .notEquals(field: "role", value: "admin"))
    }

    @Test("equalsField combined with && operator")
    func equalsFieldWithAnd() {
        let expr = MarkdownRuleExprParser.parse("confirm!=@password && !confirm")
        #expect(expr == .and(
            .notEqualsField(lhsField: "confirm", rhsField: "password"),
            .not(.truthy("confirm"))
        ))
    }

    @Test("equalsField combined with || operator")
    func equalsFieldWithOr() {
        let expr = MarkdownRuleExprParser.parse("a=@b || a=@c")
        #expect(expr == .or(
            .equalsField(lhsField: "a", rhsField: "b"),
            .equalsField(lhsField: "a", rhsField: "c")
        ))
    }

    @Test("@ with no identifier falls back to truthy")
    func atWithNoIdent() {
        // "@" alone with no following identifier is not a valid field reference
        let expr = MarkdownRuleExprParser.parse("field=@")
        #expect(expr == .truthy("field"))
    }
}

// MARK: - Cross-Field Rule Evaluation

@Suite("Cross-Field Rule Evaluation")
struct CrossFieldRuleEvaluationTests {

    // MARK: equalsField

    @Test("equalsField fires (error) when fields are equal")
    func equalsFieldMatch() {
        let state: [String: MarkdownVariable] = ["a": .string("hello"), "b": .string("hello")]
        #expect(MarkdownRuleExpr.equalsField(lhsField: "a", rhsField: "b").evaluate(state: state) == true)
    }

    @Test("equalsField does not fire when fields differ")
    func equalsFieldMismatch() {
        let state: [String: MarkdownVariable] = ["a": .string("hello"), "b": .string("world")]
        #expect(MarkdownRuleExpr.equalsField(lhsField: "a", rhsField: "b").evaluate(state: state) == false)
    }

    @Test("equalsField does not fire when lhs is missing")
    func equalsFieldLhsMissing() {
        let state: [String: MarkdownVariable] = ["b": .string("hello")]
        #expect(MarkdownRuleExpr.equalsField(lhsField: "a", rhsField: "b").evaluate(state: state) == false)
    }

    @Test("equalsField fires when both fields are empty strings")
    func equalsFieldBothEmpty() {
        let state: [String: MarkdownVariable] = ["a": .string(""), "b": .string("")]
        #expect(MarkdownRuleExpr.equalsField(lhsField: "a", rhsField: "b").evaluate(state: state) == true)
    }

    // MARK: notEqualsField — the password-match case

    @Test("notEqualsField returns false (no error) when passwords match")
    func notEqualsFieldMatch() {
        let state: [String: MarkdownVariable] = [
            "password": .string("Secret123"),
            "confirmPassword": .string("Secret123")
        ]
        let expr = MarkdownRuleExpr.notEqualsField(lhsField: "confirmPassword", rhsField: "password")
        #expect(expr.evaluate(state: state) == false)
    }

    @Test("notEqualsField returns true (error) when passwords differ")
    func notEqualsFieldMismatch() {
        let state: [String: MarkdownVariable] = [
            "password": .string("Secret123"),
            "confirmPassword": .string("wrong")
        ]
        let expr = MarkdownRuleExpr.notEqualsField(lhsField: "confirmPassword", rhsField: "password")
        #expect(expr.evaluate(state: state) == true)
    }

    @Test("notEqualsField returns true (error) when confirm is empty but password is not")
    func notEqualsFieldConfirmEmpty() {
        let state: [String: MarkdownVariable] = [
            "password": .string("Secret123"),
            "confirmPassword": .string("")
        ]
        let expr = MarkdownRuleExpr.notEqualsField(lhsField: "confirmPassword", rhsField: "password")
        #expect(expr.evaluate(state: state) == true)
    }

    @Test("notEqualsField returns false (no error) when both are empty strings")
    func notEqualsFieldBothEmpty() {
        let state: [String: MarkdownVariable] = [
            "password": .string(""),
            "confirmPassword": .string("")
        ]
        let expr = MarkdownRuleExpr.notEqualsField(lhsField: "confirmPassword", rhsField: "password")
        #expect(expr.evaluate(state: state) == false)
    }

    @Test("notEqualsField returns true (error) when rhs field is absent from state")
    func notEqualsFieldRhsMissing() {
        let state: [String: MarkdownVariable] = ["confirmPassword": .string("hello")]
        let expr = MarkdownRuleExpr.notEqualsField(lhsField: "confirmPassword", rhsField: "password")
        #expect(expr.evaluate(state: state) == true)
    }

    // MARK: Combining with logical operators

    @Test("not(notEqualsField) inverts the result")
    func notNotEqualsField() {
        let state: [String: MarkdownVariable] = [
            "password": .string("abc"),
            "confirmPassword": .string("abc")
        ]
        let expr = MarkdownRuleExpr.not(.notEqualsField(lhsField: "confirmPassword", rhsField: "password"))
        #expect(expr.evaluate(state: state) == true)
    }

    @Test("AND: notEqualsField combined with truthy — both conditions must hold")
    func notEqualsFieldAndTruthy() {
        // fails-if: confirmPassword!=@password && !confirmPassword
        // Only fires when confirm is non-empty AND differs from password
        let expr = MarkdownRuleExpr.and(
            .notEqualsField(lhsField: "confirmPassword", rhsField: "password"),
            .truthy("confirmPassword")
        )
        let stateTyping: [String: MarkdownVariable] = [
            "password": .string("abc"),
            "confirmPassword": .string("ab") // non-empty and different
        ]
        #expect(expr.evaluate(state: stateTyping) == true)

        let stateEmpty: [String: MarkdownVariable] = [
            "password": .string("abc"),
            "confirmPassword": .string("") // empty — no error yet
        ]
        #expect(expr.evaluate(state: stateEmpty) == false)
    }
}

// MARK: - Cross-Field Rule Integration

@Suite("Cross-Field Rule Integration")
@MainActor
struct CrossFieldRuleIntegrationTests {

    private func parseInputs(_ markdown: String) -> [MarkdownInput] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        var inputs: [MarkdownInput] = []
        for block in accumulator.UIBlocks {
            if case .input(let input, _) = block {
                inputs.append(input)
            }
        }
        return inputs
    }

    @Test("password-match rule block parses into notEqualsField expr")
    func passwordMatchRule() {
        let inputs = parseInputs("""
            ??? confirmPassword
            rule: confirmPassword!=@password -> "Passwords do not match."
            ???
            """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 1)
        #expect(inputs[0].validationRules[0].errorMessage == "Passwords do not match.")
        #expect(inputs[0].validationRules[0].failsIf == .notEqualsField(lhsField: "confirmPassword", rhsField: "password"))
    }

    @Test("equalsField rule block parses correctly")
    func equalsFieldRule() {
        let inputs = parseInputs("""
            ??? newEmail
            rule: newEmail=@currentEmail -> "New email must differ from current email."
            ???
            """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 1)
        #expect(inputs[0].validationRules[0].failsIf == .equalsField(lhsField: "newEmail", rhsField: "currentEmail"))
    }

    @Test("cross-field rule combined with AND in fails-if")
    func crossFieldWithAnd() {
        let inputs = parseInputs("""
            ??? confirmPassword
            rule: confirmPassword!=@password && confirmPassword -> "Passwords do not match."
            ???
            """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 1)
        #expect(inputs[0].validationRules[0].failsIf == .and(
            .notEqualsField(lhsField: "confirmPassword", rhsField: "password"),
            .truthy("confirmPassword")
        ))
    }
}

// MARK: - Date Validation (calendar)

private let calendarDateRegex =
    "^((?!0000)[0-9]{4}((0[13578]|1[02])(0[1-9]|[12][0-9]|3[01])|(0[469]|11)(0[1-9]|[12][0-9]|30)|02(0[1-9]|1[0-9]|2[0-8]))|([0-9]{2}(0[48]|[2468][048]|[13579][26])|(0[48]|[2468][048]|[13579][26])00)0229)$"

// Mirrors the validate() logic in MarkdownView — first matching rule per field wins.
private func validateDobField(dob: String?, todayNumeric: String) -> String? {
    var state: [String: MarkdownVariable] = ["todayNumeric": .string(todayNumeric)]
    if let dob { state["dob"] = .string(dob) }
    let rules: [(MarkdownRuleExpr, String)] = [
        (.regexNotMatch(field: "dob", pattern: calendarDateRegex), "Please enter a valid calendar date."),
        (.numericGTE(field: "dob", rhs: "todayNumeric"), "Date of birth cannot be in the future."),
        (.not(.truthy("dob")), "Date of birth is required."),
    ]
    for (expr, msg) in rules {
        if expr.evaluate(state: state) { return msg }
    }
    return nil
}

@Suite("Date Field Validation Rules")
struct DateFieldValidationTests {

    @Test("empty dob shows required error, not format error")
    func emptyDob() {
        #expect(validateDobField(dob: nil, todayNumeric: "20260905") == "Date of birth is required.")
    }

    @Test("empty string dob shows required error")
    func emptyStringDob() {
        #expect(validateDobField(dob: "", todayNumeric: "20260905") == "Date of birth is required.")
    }

    @Test("Feb 31 shows calendar date error")
    func invalidDateFeb31() {
        #expect(validateDobField(dob: "20000231", todayNumeric: "20260905") == "Please enter a valid calendar date.")
    }

    @Test("month 13 shows calendar date error")
    func invalidDateMonth13() {
        #expect(validateDobField(dob: "20001332", todayNumeric: "20260905") == "Please enter a valid calendar date.")
    }

    @Test("valid future date shows future error, not format error")
    func futureDateValid() {
        #expect(validateDobField(dob: "20300215", todayNumeric: "20260905") == "Date of birth cannot be in the future.")
    }

    @Test("invalid AND future date shows format error, not future error")
    func futureDateInvalid() {
        // 20300231 is both invalid (Feb 31) and future — format rule must win
        #expect(validateDobField(dob: "20300231", todayNumeric: "20260905") == "Please enter a valid calendar date.")
    }

    @Test("valid past date has no errors")
    func validPastDate() {
        #expect(validateDobField(dob: "19900615", todayNumeric: "20260905") == nil)
    }

    @Test("leap year Feb 29 is valid")
    func leapYearFeb29() {
        // 2000 is a leap year
        #expect(validateDobField(dob: "20000229", todayNumeric: "20260905") == nil)
    }

    @Test("non-leap year Feb 29 is invalid")
    func nonLeapYearFeb29() {
        // 2001 is not a leap year
        #expect(validateDobField(dob: "20010229", todayNumeric: "20260905") == "Please enter a valid calendar date.")
    }

    @Test("today's date shows future error (>= is inclusive)")
    func todaysDate() {
        #expect(validateDobField(dob: "20260905", todayNumeric: "20260905") == "Date of birth cannot be in the future.")
    }
}

// MARK: - Inline Variable Interpolation Tests

// Helpers

@MainActor
private func parseText(_ markdown: String) -> AttributedString? {
    let parser = MarkdownSAXParser(markdown: markdown)
    let accumulator = MarkdownUIAccumulator()
    parser.delegate = accumulator
    parser.parse()
    for block in accumulator.UIBlocks {
        if case .paragraph(let text) = block { return text }
    }
    return nil
}

@MainActor
private func resolvedText(_ markdown: String, state: [String: MarkdownVariable]) -> String? {
    guard let text = parseText(markdown) else { return nil }
    return String(text.resolvingInterpolations(state: state).characters)
}

@Suite("Inline Interpolation Parsing")
@MainActor
struct InlineInterpolationParseTests {

    @Test("basic key substitution")
    func basicSubstitution() {
        let result = resolvedText("Hello, {{name}}!", state: ["name": .string("Alex")])
        #expect(result == "Hello, Alex!")
    }

    @Test("fallback used when key is absent")
    func fallbackWhenMissing() {
        let result = resolvedText("Hello, {{name|Guest}}!", state: [:])
        #expect(result == "Hello, Guest!")
    }

    @Test("fallback used when key is present but empty string")
    func fallbackWhenEmpty() {
        let result = resolvedText("Hello, {{name|Guest}}!", state: ["name": .string("")])
        #expect(result == "Hello, Guest!")
    }

    @Test("key used as placeholder when both key and fallback are absent")
    func keyUsedAsFallback() {
        let result = resolvedText("Hello, {{name}}!", state: [:])
        #expect(result == "Hello, name!")
    }

    @Test("key used as placeholder when key is empty and no fallback")
    func keyUsedAsFallbackWhenEmpty() {
        let result = resolvedText("Hello, {{name}}!", state: ["name": .string("")])
        #expect(result == "Hello, name!")
    }

    @Test("array values formatted with comma-space separator")
    func arrayFormatting() {
        let result = resolvedText("Roles: {{roles}}", state: ["roles": .array(["admin", "editor"])])
        #expect(result == "Roles: admin, editor")
    }

    @Test("number variable interpolated without trailing .0")
    func numberValue() {
        let result = resolvedText("Count: {{count}}", state: ["count": .number(42)])
        #expect(result == "Count: 42")
    }

    @Test("bool variable interpolated as true/false")
    func boolValue() {
        let result = resolvedText("Active: {{active}}", state: ["active": .bool(true)])
        #expect(result == "Active: true")
    }

    @Test("multiple tokens in one paragraph")
    func multipleTokens() {
        let result = resolvedText("{{first}} {{last}}", state: ["first": .string("Jane"), "last": .string("Doe")])
        #expect(result == "Jane Doe")
    }

    @Test("whitespace inside braces is trimmed")
    func trimmedKey() {
        let result = resolvedText("Hi {{ name }}", state: ["name": .string("Sam")])
        #expect(result == "Hi Sam")
    }

    @Test("literal {{name}} via escape")
    func literalEscape() {
        // \{{ consumes the entire opening token as a 3-character escape, emitting "{{" literally.
        // The remaining "name}}" is then plain text — no substitution occurs.
        let result = resolvedText(#"\{{name}}"#, state: ["name": .string("Alex")])
        #expect(result == "{{name}}")
    }
}

@Suite("Inline Interpolation — MarkdownVariable.displayValue")
struct DisplayValueTests {

    @Test("string passthrough")
    func stringDisplay() {
        #expect(MarkdownVariable.string("hello").displayValue == "hello")
    }

    @Test("integer number has no decimal")
    func integerDisplay() {
        #expect(MarkdownVariable.number(7).displayValue == "7")
    }

    @Test("fractional number preserves decimal")
    func fractionalDisplay() {
        #expect(MarkdownVariable.number(3.14).displayValue == "3.14")
    }

    @Test("bool true display")
    func boolTrueDisplay() {
        #expect(MarkdownVariable.bool(true).displayValue == "true")
    }

    @Test("array joined with comma-space")
    func arrayDisplay() {
        #expect(MarkdownVariable.array(["a", "b", "c"]).displayValue == "a, b, c")
    }

    @Test("array joined with comma (stringValue differs from displayValue)")
    func arrayStringValueComma() {
        let v = MarkdownVariable.array(["x", "y"])
        #expect(v.stringValue == "x,y")
        #expect(v.displayValue == "x, y")
    }
}

@Suite("URL Template Interpolation")
struct URLTemplateTests {

    @Test("basic URL template resolved")
    func basicURLTemplate() {
        let template = "https://example.com/users/{{userId}}"
        let resolved = template.resolvingInterpolations(state: ["userId": .string("42")])
        #expect(resolved == "https://example.com/users/42")
    }

    @Test("URL template with fallback")
    func urlWithFallback() {
        let template = "https://example.com/{{section|home}}"
        let resolved = template.resolvingInterpolations(state: [:])
        #expect(resolved == "https://example.com/home")
    }

    @Test("URL template with multiple tokens")
    func urlMultipleTokens() {
        let template = "https://example.com/{{org}}/{{repo}}"
        let state: [String: MarkdownVariable] = ["org": .string("acme"), "repo": .string("widget")]
        let resolved = template.resolvingInterpolations(state: state)
        #expect(resolved == "https://example.com/acme/widget")
    }

    @Test("static URL unchanged by resolver")
    func staticURL() {
        let template = "https://example.com/page"
        let resolved = template.resolvingInterpolations(state: ["x": .string("y")])
        #expect(resolved == "https://example.com/page")
    }
}

@Suite("Table Cell Splitting with Interpolation")
@MainActor
struct TableCellSplittingTests {

    @Test("pipe inside fallback is not a column separator")
    func pipeInFallback() {
        let markdown = """
        | Context | Output |
        | :--- | :--- |
        | Greeting | Welcome, {{name|Guest}} |
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        let tableBlock = accumulator.UIBlocks.first { if case .table = $0 { return true }; return false }
        guard case .table(let headers, let rows, _) = tableBlock else {
            Issue.record("Expected a table block"); return
        }
        #expect(headers.count == 2)
        #expect(rows.count == 1)
        #expect(rows[0].count == 2)
        let cellText = String(rows[0][1].resolvingInterpolations(state: [:]).characters)
        #expect(cellText.contains("Guest"))
        #expect(!cellText.isEmpty)
    }

    @Test("multiple interpolation tokens with pipes in one cell")
    func multiplePipesInCell() {
        let markdown = """
        | A | B |
        | --- | --- |
        | {{x|default1}} and {{y|default2}} | plain |
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        guard case .table(_, let rows, _) = accumulator.UIBlocks.first(where: { if case .table = $0 { return true }; return false }) else {
            Issue.record("Expected table"); return
        }
        #expect(rows[0].count == 2)
        #expect(String(rows[0][1].characters) == "plain")
    }

    @Test("pipe outside interpolation is still a column separator")
    func pipeOutsideInterpolation() {
        let markdown = """
        | A | B | C |
        | --- | --- | --- |
        | one | {{name}} | three |
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        guard case .table(_, let rows, _) = accumulator.UIBlocks.first(where: { if case .table = $0 { return true }; return false }) else {
            Issue.record("Expected table"); return
        }
        #expect(rows[0].count == 3)
    }
}

// MARK: - Format Tests

@MainActor @Suite("Inline Interpolation — Format Masks")
struct FormatMaskTests {

    @Test("named 'phone' format")
    func namedPhoneFormat() {
        let result = resolvedText("Call {{phone||phone}}", state: ["phone": .string("5551234567")])
        #expect(result == "Call (555) 123-4567")
    }

    @Test("custom mask pattern")
    func customMask() {
        let result = resolvedText("{{phone||(###) ###-####}}", state: ["phone": .string("8005551234")])
        #expect(result == "(800) 555-1234")
    }

    @Test("mask with fallback — fallback uses mask too")
    func maskWithFallbackKeyAbsent() {
        // Fallback is plain text; format mask only applies to the resolved value.
        // When key is absent, fallback is returned as-is without applying the format.
        let result = resolvedText("{{phone|555-0100|(###) ###-####}}", state: [:])
        #expect(result == "555-0100")
    }

    @Test("mask when key absent — key used as-is (no digits)")
    func maskKeyAbsent() {
        let result = resolvedText("{{phone||(###) ###-####}}", state: [:])
        // No digits in "phone", mask produces empty result — mask stops at first unfilled '#'
        #expect(result == "phone")
    }

    @Test("uppercase format")
    func uppercaseFormat() {
        let result = resolvedText("{{name||uppercase}}", state: ["name": .string("hello world")])
        #expect(result == "HELLO WORLD")
    }

    @Test("lowercase format")
    func lowercaseFormat() {
        let result = resolvedText("{{code||lowercase}}", state: ["code": .string("SWIFT")])
        #expect(result == "swift")
    }

    @Test("capitalize format")
    func capitalizeFormat() {
        let result = resolvedText("{{title||capitalize}}", state: ["title": .string("hello world")])
        #expect(result == "Hello World")
    }

    @Test("number format adds thousands separator")
    func numberFormat() {
        let result = resolvedText("{{amount||number}}", state: ["amount": .number(1234567)])
        let n = NumberFormatter()
        n.numberStyle = .decimal
        let expected = n.string(from: 1234567)
        #expect(result == expected)
    }

    @Test("currency format")
    func currencyFormat() {
        let result = resolvedText("{{price||currency}}", state: ["price": .number(9.99)])
        let n = NumberFormatter()
        n.numberStyle = .currency
        let expected = n.string(from: 9.99 as NSNumber)
        #expect(result == expected)
    }

    @Test("format via URL template with named format")
    func urlTemplateFormat() {
        let template = "https://example.com/search?q={{query||uppercase}}"
        let resolved = template.resolvingInterpolations(state: ["query": .string("swift")])
        #expect(resolved == "https://example.com/search?q=SWIFT")
    }
}

@Suite("Inline Interpolation — Inline Style Modifiers")
@MainActor
struct InlineStyleModifierTests {

    @Test("inline font modifier applied to attribute run")
    func inlineFont() {
        guard let text = parseText("{{name:.bold}}") else { Issue.record("No text"); return }
        let resolved = text.resolvingInterpolations(state: ["name": .string("Alex")])
        let run = resolved.runs.first
        #expect(run?.attributes.markdownFont != nil)
    }

    @Test("inline color modifier applied to attribute run")
    func inlineColor() {
        guard let text = parseText("{{label:.bold,red}}") else { Issue.record("No text"); return }
        let resolved = text.resolvingInterpolations(state: ["label": .string("Warning")])
        let run = resolved.runs.first
        #expect(run?.attributes.markdownColor != nil)
    }

    @Test("inline font and color together")
    func inlineFontAndColor() {
        guard let text = parseText("{{status:.bold,red}}") else { Issue.record("No text"); return }
        let resolved = text.resolvingInterpolations(state: ["status": .string("Error")])
        let run = resolved.runs.first
        #expect(run?.attributes.markdownFont != nil)
        #expect(run?.attributes.markdownColor != nil)
    }

    @Test("style with fallback on second segment")
    func styleOnFallback() {
        guard let text = parseText("{{name|Guest:.bold}}") else { Issue.record("No text"); return }
        // Key absent — fallback "Guest" with .bold font
        let resolved = text.resolvingInterpolations(state: [:])
        #expect(String(resolved.characters) == "Guest")
        let run = resolved.runs.first
        #expect(run?.attributes.markdownFont != nil)
    }

    @Test("style with format on third segment")
    func styleOnFormat() {
        guard let text = parseText("{{phone||phone:.bold}}") else { Issue.record("No text"); return }
        let resolved = text.resolvingInterpolations(state: ["phone": .string("5551234567")])
        #expect(String(resolved.characters) == "(555) 123-4567")
        let run = resolved.runs.first
        #expect(run?.attributes.markdownFont != nil)
    }
}
