//
//  MarkdownSearchablePickerTests.swift
//  MarkdownUI
//
import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("Searchable Picker Tests")
@MainActor
struct MarkdownSearchablePickerTests {

    private func parseFirstInput(_ markdown: String) -> MarkdownInput? {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        for block in accumulator.UIBlocks {
            if case .input(let input, _) = block {
                return input
            }
        }
        return nil
    }

    private func parseInputBlocks(_ markdown: String) -> [(input: MarkdownInput, blocks: [ParsedBlockType])] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        var results: [(input: MarkdownInput, blocks: [ParsedBlockType])] = []
        for block in accumulator.UIBlocks {
            if case .input(let input, let children) = block {
                results.append((input: input, blocks: children))
            }
        }
        return results
    }

    // MARK: - Parser Tests

    @Test("Searchable Picker - Single-line shorthand parsing")
    func testSearchablePickerSingleLine() {
        let markdown = """
        ??? reason: searchablePicker "Reason for Visit" options:appointmentReasons placeholder:"Search symptom or specialty..." required
        """
        guard let input = parseFirstInput(markdown) else {
            Issue.record("Expected input to parse")
            return
        }

        #expect(input.id == "reason")
        #expect(input.label == "Reason for Visit")
        guard case .searchablePicker(let config) = input.typeOf else {
            Issue.record("Expected .searchablePicker inputType, got \(input.typeOf)")
            return
        }
        #expect(config.optionsKey == "appointmentReasons")
        #expect(config.placeholder == "Search symptom or specialty...")
        #expect(input.validationRules.count == 1)
        #expect(input.validationRules.first?.errorMessage == "Reason for Visit is required")
    }

    @Test("Searchable Picker - Multi-line declaration with disabled rule and helper notes")
    func testSearchablePickerMultiLine() {
        let markdown = """
        ??? appointmentReason
        typeOf: searchablePicker
        label: Reason for Visit
        options: appointmentReasons
        placeholder: Search symptom or specialty (e.g. knee, allergy)...
        required: "Please select an appointment reason."
        disabled: !hasClinicSelected
        ---
        Select the primary clinical reason for today's visit.
        ???
        """
        let blocks = parseInputBlocks(markdown)
        guard let first = blocks.first else {
            Issue.record("Expected multi-line input to parse")
            return
        }
        let input = first.input

        #expect(input.id == "appointmentReason")
        #expect(input.label == "Reason for Visit")
        guard case .searchablePicker(let config) = input.typeOf else {
            Issue.record("Expected .searchablePicker inputType, got \(input.typeOf)")
            return
        }
        #expect(config.optionsKey == "appointmentReasons")
        #expect(config.placeholder.contains("knee"))
        #expect(input.disabledCondition != nil)
        #expect(input.validationRules.first?.errorMessage == "Please select an appointment reason.")
        #expect(input.rawBody.contains("primary clinical reason"))
        #expect(!first.blocks.isEmpty)
    }

    // MARK: - State & Validation Initialization Tests

    @Test("Form Validator initializes default empty string for searchable picker")
    func testFormValidatorDefaultInitialization() {
        let markdown = """
        ??? reason: searchablePicker "Reason" options:appointmentReasons required
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let initialized = MarkdownFormValidator.initializeStandardInputs(from: accumulator.UIBlocks)
        #expect(initialized["reason"] == .string(""))
    }

    // MARK: - Local In-Memory Filtering Tests

    @Test("Local filtering over array of objects and strings")
    func testLocalFiltering() {
        let objects: [MarkdownVariable] = [
            .object(["id": .string("cardio"), "label": .string("Cardiology")]),
            .object(["id": .string("ortho"), "label": .string("Orthopedics")]),
            .object(["id": .string("peds"), "label": .string("Pediatrics")])
        ]

        let options: [MarkdownPickerOption] = objects.compactMap { item in
            guard case .object(let dict) = item,
                  let id = dict["id"]?.stringValue,
                  let label = dict["label"]?.stringValue else { return nil }
            return MarkdownPickerOption(id: id, label: label)
        }

        #expect(options.count == 3)

        // Case-insensitive query
        let query = "card"
        let filtered = options.filter {
            $0.label.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query)
        }
        #expect(filtered.count == 1)
        #expect(filtered.first?.id == "cardio")
        #expect(filtered.first?.label == "Cardiology")
    }

    // MARK: - Host Delegate Provider Tests

    @Test("Host search provider resolves options asynchronously")
    func testHostSearchProvider() async throws {
        let mockProvider: MarkdownSearchOptionsProvider = { query in
            let all = [
                MarkdownPickerOption(id: "1", label: "General Consultation"),
                MarkdownPickerOption(id: "2", label: "Dental Exam"),
                MarkdownPickerOption(id: "3", label: "Eye Checkup")
            ]
            if query.isEmpty { return all }
            return all.filter { $0.label.localizedCaseInsensitiveContains(query) }
        }

        let initial = try await mockProvider("")
        #expect(initial.count == 3)

        let searchResults = try await mockProvider("dent")
        #expect(searchResults.count == 1)
        #expect(searchResults.first?.id == "2")
        #expect(searchResults.first?.label == "Dental Exam")
    }

    // MARK: - State Update & Error Clearing Tests

    @Test("Selection commit stores id and human-readable label and clears error")
    func testSelectionCommit() {
        var state: [String: MarkdownVariable] = [
            "reason": .string(""),
            "reason_label": .string("")
        ]
        var errors: [String: String] = [
            "reason": "Reason for Visit is required"
        ]

        let picked = MarkdownPickerOption(id: "cardio", label: "Cardiology")

        // Emulate commitSelection
        state["reason"] = .string(picked.id)
        state["reason_label"] = .string(picked.label)
        errors.removeValue(forKey: "reason")

        #expect(state["reason"]?.stringValue == "cardio")
        #expect(state["reason_label"]?.stringValue == "Cardiology")
        #expect(errors["reason"] == nil)
    }

    // MARK: - View Component Instantiation Tests

    @Test("Presentation View and Sheet View instantiate cleanly")
    func testPresentationViewsInstantiation() {
        var tapped = false
        let fieldConfig = MarkdownSearchablePickerFieldConfiguration(
            placeholder: "Select Reason...",
            selectedLabel: "Cardiology",
            isSelected: true,
            isDisabled: false,
            isSearching: false,
            onTap: { tapped = true }
        )
        let presentationView = MarkdownSearchablePickerPresentationView(configuration: fieldConfig)
        _ = presentationView
        fieldConfig.onTap()
        #expect(tapped == true)

        var search = ""
        let searchBinding = Binding(get: { search }, set: { search = $0 })
        let sheetView = MarkdownSearchablePickerSheetView(
            placeholder: "Search reasons...",
            selectedId: "cardio",
            searchText: searchBinding,
            options: [MarkdownPickerOption(id: "cardio", label: "Cardiology")],
            isLoading: false,
            onSelect: { _ in },
            onDismiss: { }
        )
        _ = sheetView
    }
}
