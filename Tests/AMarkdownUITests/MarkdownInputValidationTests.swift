//
//  MarkdownInputValidationTests.swift
//  MarkdownUI
//
import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("Markdown Input Validation")
@MainActor
struct MarkdownInputValidationTests {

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

    private func validate(
        markdown: String,
        values: [String: MarkdownVariable],
        submitVariables: [String] = []
    ) -> [String: String] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let view = MarkdownView(markdown: markdown)
        return view.validate(variables: submitVariables, blocks: accumulator.UIBlocks, values: values)
    }

    // MARK: - Multiple Rules on Single Input (e.g. Job Title)

    @Test("multiple validation rules cascade sequentially - first failing rule wins")
    func multipleValidationCascading() {
        let markdown = """
        ??? jobTitle
        typeOf: text
        label: Job Title
        required: Job title is required.
        rule: length < 3 -> "Must be at least 3 characters."
        rule: length > 30 -> "Must not exceed 30 characters."
        rule: !matches("^[a-zA-Z ]+$") -> "Letters and spaces only."
        ???
        """

        let inputs = parseInputs(markdown)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 4)

        // Case 1: Empty string -> triggers rule 1 ("Job title is required.")
        let errorsEmpty = validate(markdown: markdown, values: ["jobTitle": .string("")])
        #expect(errorsEmpty["jobTitle"] == "Job title is required.")

        // Case 2: 2 letters -> triggers rule 2 ("Must be at least 3 characters.")
        let errorsTooShort = validate(markdown: markdown, values: ["jobTitle": .string("VP")])
        #expect(errorsTooShort["jobTitle"] == "Must be at least 3 characters.")

        // Case 3: Digits/symbols -> triggers rule 4 ("Letters and spaces only.")
        let errorsDigits = validate(markdown: markdown, values: ["jobTitle": .string("DevOps 123")])
        #expect(errorsDigits["jobTitle"] == "Letters and spaces only.")

        // Case 4: Over 30 characters -> triggers rule 3
        let longTitle = String(repeating: "Engineering Manager ", count: 3)
        let errorsTooLong = validate(markdown: markdown, values: ["jobTitle": .string(longTitle)])
        #expect(errorsTooLong["jobTitle"] == "Must not exceed 30 characters.")

        // Case 5: Valid title -> no error
        let errorsValid = validate(markdown: markdown, values: ["jobTitle": .string("Senior Software Engineer")])
        #expect(errorsValid.isEmpty)
    }

    // MARK: - Length Comparisons

    @Test("length method evaluates string character count")
    func lengthStringComparisons() {
        let markdown = """
        ??? password
        rule: length < 8 -> "Password must be at least 8 characters."
        ???
        """
        let shortErr = validate(markdown: markdown, values: ["password": .string("1234567")])
        #expect(shortErr["password"] == "Password must be at least 8 characters.")

        let validErr = validate(markdown: markdown, values: ["password": .string("12345678")])
        #expect(validErr.isEmpty)
    }

    @Test("length method evaluates selection array item count")
    func lengthArrayComparisons() {
        let markdown = """
        ??? skills
        rule: length < 2 -> "Select at least 2 skills."
        rule: length > 4 -> "Select at most 4 skills."
        ???
        """
        let oneSkill = validate(markdown: markdown, values: ["skills": .array(["Swift"])])
        #expect(oneSkill["skills"] == "Select at least 2 skills.")

        let fiveSkills = validate(markdown: markdown, values: ["skills": .array(["Swift", "Kotlin", "Go", "Rust", "TypeScript"])])
        #expect(fiveSkills["skills"] == "Select at most 4 skills.")

        let threeSkills = validate(markdown: markdown, values: ["skills": .array(["Swift", "Kotlin", "Go"])])
        #expect(threeSkills.isEmpty)
    }

    @Test("multi-container group selections validation: required, min 2, max 3")
    func multiContainerGroupSelectionsValidation() {
        let markdown = """
        ::: row
        ::: card
        ??? swift
        typeOf: selections
        group: skills
        rule: empty(skills) -> "Please select at least one skill."
        rule: length(skills) < 2 -> "Please select at least 2 skills."
        rule: length(skills) > 3 -> "You can select at most 3 skills."
        ---
        Swift
        ???
        ??? kotlin
        typeOf: selections
        group: skills
        ---
        Kotlin
        ???
        :::
        ::: card
        ??? go
        typeOf: selections
        group: skills
        ---
        Go
        ???
        ??? rust
        typeOf: selections
        group: skills
        ---
        Rust
        ???
        :::
        :::
        """

        // Case 1: 0 selected (empty) -> triggers required rule
        let emptyErr = validate(markdown: markdown, values: ["skills": .array([])], submitVariables: ["skills"])
        #expect(emptyErr["skills"] == "Please select at least one skill.")

        // Case 2: 1 selected -> triggers min 2 rule
        let oneErr = validate(markdown: markdown, values: ["skills": .array(["swift"])], submitVariables: ["skills"])
        #expect(oneErr["skills"] == "Please select at least 2 skills.")

        // Case 3: 4 selected -> triggers max 3 rule
        let fourErr = validate(markdown: markdown, values: ["skills": .array(["swift", "kotlin", "go", "rust"])], submitVariables: ["skills"])
        #expect(fourErr["skills"] == "You can select at most 3 skills.")

        // Case 4: 2 selected -> valid
        let twoErr = validate(markdown: markdown, values: ["skills": .array(["swift", "go"])], submitVariables: ["skills"])
        #expect(twoErr.isEmpty)

        // Case 5: 3 selected -> valid
        let threeErr = validate(markdown: markdown, values: ["skills": .array(["swift", "kotlin", "rust"])], submitVariables: ["skills"])
        #expect(threeErr.isEmpty)
    }

    @Test("short form multi-container group selections validation")
    func shortFormGroupSelectionsValidation() {
        let markdown = """
        ::: row
        ::: card
        ??? swift "Swift" selections group:skills style:card rule:"empty(skills) -> 'Please select at least one skill.'" rule:"length(skills) < 2 -> 'Please select at least 2 skills.'" rule:"length(skills) > 3 -> 'You can select at most 3 skills.'"
        ??? kotlin "Kotlin" selections group:skills style:card
        :::
        ::: card
        ??? go "Go" selections group:skills style:card
        ??? rust "Rust" selections group:skills style:card
        :::
        :::
        [Save Selected Skills](submit:skillsForm(skills)){primary}
        """

        let emptyErr = validate(markdown: markdown, values: ["skills": .array([])], submitVariables: ["skills"])
        #expect(emptyErr["skills"] == "Please select at least one skill.")

        let oneErr = validate(markdown: markdown, values: ["skills": .array(["swift"])], submitVariables: ["skills"])
        #expect(oneErr["skills"] == "Please select at least 2 skills.")

        let fourErr = validate(markdown: markdown, values: ["skills": .array(["swift", "kotlin", "go", "rust"])], submitVariables: ["skills"])
        #expect(fourErr["skills"] == "You can select at most 3 skills.")

        let twoErr = validate(markdown: markdown, values: ["skills": .array(["swift", "go"])], submitVariables: ["skills"])
        #expect(twoErr.isEmpty)
    }

    @Test("short form selections with card style renders with label and action button")
    func testShortFormSelectionsWithCardStyleRenders() {
        let markdown = """
        ::: card
        ??? swift "Swift" selections group:skills style:card rule:"empty(skills) -> 'Please select at least one skill.'"
        ??? kotlin "Kotlin" selections group:skills style:card
        :::
        [Save Selected Skills](submit:skillsForm(skills)){primary}
        """
        let view = MarkdownView(markdown: markdown)
            .frame(width: 375, height: 400)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - Cross-Field Length Comparison

    @Test("cross-field length comparison: length <= length(other)")
    func crossFieldLengthCheck() {
        let markdown = """
        ??? title
        placeholder: Title
        ???

        ??? bio
        rule: length <= length(title) -> "Bio must be longer than job title."
        ???
        """

        let sameLength = validate(
            markdown: markdown,
            values: [
                "title": .string("Lead Developer"),
                "bio": .string("Short summary")
            ]
        )
        #expect(sameLength["bio"] == "Bio must be longer than job title.")

        let longerBio = validate(
            markdown: markdown,
            values: [
                "title": .string("Lead Developer"),
                "bio": .string("Lead developer with over ten years of experience building modern iOS apps.")
            ]
        )
        #expect(longerBio.isEmpty)
    }

    // MARK: - Empty Predicate

    @Test("empty method inside input block resolves to context field")
    func emptyContextField() {
        let markdown = """
        ??? fullName
        rule: empty -> "Name is required."
        ???
        """
        let emptyErr = validate(markdown: markdown, values: ["fullName": .string("")])
        #expect(emptyErr["fullName"] == "Name required." || emptyErr["fullName"] == "Name is required.")

        let filledErr = validate(markdown: markdown, values: ["fullName": .string("Jane Doe")])
        #expect(filledErr.isEmpty)
    }

    // MARK: - Cross-Field Password Equality

    @Test("cross-field equality: confirmPassword != password")
    func crossFieldPasswordMatch() {
        let markdown = """
        ??? password
        ???

        ??? confirmPassword
        rule: confirmPassword != password -> "Passwords do not match."
        ???
        """

        let mismatch = validate(
            markdown: markdown,
            values: [
                "password": .string("secret123"),
                "confirmPassword": .string("secret456")
            ]
        )
        #expect(mismatch["confirmPassword"] == "Passwords do not match.")

        let match = validate(
            markdown: markdown,
            values: [
                "password": .string("secret123"),
                "confirmPassword": .string("secret123")
            ]
        )
        #expect(match.isEmpty)
    }

    // MARK: - Form Submit Scoping

    @Test("submit action scopes validation to specified variables")
    func submitScopedValidation() {
        let markdown = """
        ??? fieldA
        required: Field A required.
        ???

        ??? fieldB
        required: Field B required.
        ???

        !!! submitA
        trigger: submit:myForm(fieldA)
        ---
        Submit Step 1
        !!!
        """

        // When only fieldA is scoped, missing fieldB does not trigger error
        let scopedErr = validate(
            markdown: markdown,
            values: ["fieldA": .string("Filled"), "fieldB": .string("")],
            submitVariables: ["fieldA"]
        )
        #expect(scopedErr.isEmpty)

        // When all inputs are validated (empty submitVariables)
        let allErr = validate(
            markdown: markdown,
            values: ["fieldA": .string("Filled"), "fieldB": .string("")],
            submitVariables: []
        )
        #expect(allErr["fieldB"] == "Field B required.")
    }

    // MARK: - Inputs Nested Inside ||| switch Branches

    @Test("required validation reaches inputs declared inside ||| switch case branches")
    func validationInsideSwitchCaseBranches() {
        // Regression test: switch/case branches store their content in
        // MarkdownConditional.branches, not .trueView/.falseView — the collector helpers in
        // MarkdownFormValidator previously only walked trueView/falseView, so any input
        // declared inside a `case N:` block (the documented pattern for multi-step wizards)
        // was invisible to validation and silently passed regardless of its required/rule state.
        let markdown = """
        @step(1)

        ||| switch step
        case 1:
        ??? stepOneField
        required: Step one is required.
        ???

        case 2:
        ??? stepTwoField
        required: Step two is required.
        ???
        |||
        """

        let errOnStepOne = validate(
            markdown: markdown,
            values: ["step": .number(1), "stepOneField": .string("")],
            submitVariables: ["stepOneField"]
        )
        #expect(errOnStepOne["stepOneField"] == "Step one is required.")

        let passesWhenFilled = validate(
            markdown: markdown,
            values: ["step": .number(1), "stepOneField": .string("answer")],
            submitVariables: ["stepOneField"]
        )
        #expect(passesWhenFilled.isEmpty)
    }
}
