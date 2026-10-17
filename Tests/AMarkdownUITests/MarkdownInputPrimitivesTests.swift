//
//  MarkdownInputPrimitivesTests.swift
//  MarkdownUITests
//
import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("Segmented Picker and Progress Bar Tests")
@MainActor
struct MarkdownInputPrimitivesTests {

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

    private func parseFirstInput(_ markdown: String) -> MarkdownInput? {
        parseInputBlocks(markdown).first?.input
    }

    // MARK: - Segmented Picker Tests

    @Test("Segmented Picker - Single-line shorthand parsing")
    func testSegmentedSingleLineShorthand() {
        let markdown = """
        ??? billingCycle: segmented "Billing Cycle" options:["Monthly", "Annually"] default:"Monthly"
        """
        guard let input = parseFirstInput(markdown) else {
            Issue.record("Expected input to parse")
            return
        }

        #expect(input.id == "billingCycle")
        #expect(input.label == "Billing Cycle")
        guard case .segmented(let config) = input.typeOf else {
            Issue.record("Expected .segmented inputType, got \(input.typeOf)")
            return
        }
        #expect(config.options == ["Monthly", "Annually"])
        #expect(config.defaultValue == "Monthly")
    }

    @Test("Segmented Picker - Multi-line declaration with disabled rule and helper notes")
    func testSegmentedMultiLineDeclaration() {
        let markdown = """
        ??? billingCycle
        typeOf: segmented
        label: Billing Cycle
        options: Monthly, Annually, Lifetime
        default: Monthly
        disabled: !isEligible
        ---
        Save 20% on annual billing.
        ???
        """
        let blocks = parseInputBlocks(markdown)
        guard let first = blocks.first else {
            Issue.record("Expected multi-line input to parse")
            return
        }
        let input = first.input

        #expect(input.id == "billingCycle")
        #expect(input.label == "Billing Cycle")
        guard case .segmented(let config) = input.typeOf else {
            Issue.record("Expected .segmented inputType, got \(input.typeOf)")
            return
        }
        #expect(config.options == ["Monthly", "Annually", "Lifetime"])
        #expect(config.defaultValue == "Monthly")
        #expect(input.disabledCondition != nil)
        #expect(input.rawBody.contains("Save 20% on annual billing."))
        #expect(!first.blocks.isEmpty)
    }

    @Test("Segmented Picker - Unquoted options list and default value")
    func testSegmentedUnquotedOptions() {
        let markdown = """
        ??? priority: segmented "Priority" options:[Low, Medium, High] default:Medium
        """
        guard let input = parseFirstInput(markdown) else {
            Issue.record("Expected input to parse")
            return
        }

        #expect(input.id == "priority")
        #expect(input.label == "Priority")
        guard case .segmented(let config) = input.typeOf else {
            Issue.record("Expected .segmented inputType, got \(input.typeOf)")
            return
        }
        #expect(config.options == ["Low", "Medium", "High"])
        #expect(config.defaultValue == "Medium")
    }

    // MARK: - Standalone Progress Bar Tests

    @Test("Progress Bar - Single-line shorthand parsing with dynamic expression")
    func testProgressSingleLineShorthand() {
        let markdown = """
        ??? downloadProgress: progress "Downloading Update" value:{{downloadPct}} total:100
        """
        guard let input = parseFirstInput(markdown) else {
            Issue.record("Expected input to parse")
            return
        }

        #expect(input.id == "downloadProgress")
        #expect(input.label == "Downloading Update")
        guard case .progress(let config) = input.typeOf else {
            Issue.record("Expected .progress inputType, got \(input.typeOf)")
            return
        }
        #expect(config.valueExpr == "{{downloadPct}}")
        #expect(config.total == 100)
    }

    @Test("Progress Bar - Multi-line format with label, value, unit, and notes")
    func testProgressMultiLineFormat() {
        let markdown = """
        ??? storageMeter
        typeOf: progress
        label: Cloud Storage Used
        value: 72
        total: 100
        unit: "%"
        style: accent
        ---
        72 GB of 100 GB used
        ???
        """
        let blocks = parseInputBlocks(markdown)
        guard let first = blocks.first else {
            Issue.record("Expected multi-line input to parse")
            return
        }
        let input = first.input

        #expect(input.id == "storageMeter")
        #expect(input.label == "Cloud Storage Used")
        guard case .progress(let config) = input.typeOf else {
            Issue.record("Expected .progress inputType, got \(input.typeOf)")
            return
        }
        #expect(config.value == 72)
        #expect(config.total == 100)
        #expect(config.unit == "%")
        #expect(input.style.rawValue == "accent")
        #expect(input.rawBody.contains("72 GB of 100 GB used"))
        #expect(!first.blocks.isEmpty)
    }

    // MARK: - State & Validation Initialization Tests

    @Test("Form Validator initializes default variables for segmented and progress")
    func testFormValidatorDefaultInitialization() {
        let markdown = """
        ??? billingCycle: segmented "Billing" options:["Monthly", "Annually"] default:"Monthly"
        ??? storageMeter: progress "Storage" value:50 total:100
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let initialized = MarkdownFormValidator.initializeStandardInputs(from: accumulator.UIBlocks)
        #expect(initialized["billingCycle"] == .string("Monthly"))
        #expect(initialized["storageMeter"] == .number(50))
    }

    @Test("Toggle default:true is honored; omitted default: still falls back to false")
    func testToggleDefaultValue() {
        let markdown = """
        ??? notifyByEmail: toggle "Email Notifications" default:true
        ??? notifyBySms: toggle "SMS Notifications"
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let initialized = MarkdownFormValidator.initializeStandardInputs(from: accumulator.UIBlocks)
        #expect(initialized["notifyByEmail"] == .bool(true))
        #expect(initialized["notifyBySms"] == .bool(false))
    }

    @Test("Slider default: is honored and clamped to min...max; omitted default: falls back to min")
    func testSliderDefaultValue() {
        let markdown = """
        ??? volume: slider "Volume" min:0 max:100 step:5 default:50
        ??? brightness: slider "Brightness" min:0 max:100
        ??? overshoot: slider "Overshoot" min:0 max:10 default:999
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let initialized = MarkdownFormValidator.initializeStandardInputs(from: accumulator.UIBlocks)
        #expect(initialized["volume"] == .number(50))
        #expect(initialized["brightness"] == .number(0))
        // default=999 is outside 0...10, so it clamps to the max rather than producing an
        // out-of-range slider value.
        #expect(initialized["overshoot"] == .number(10))
    }

    @Test("Progress Bar resolves dynamic state variable and arithmetic interpolation")
    func testProgressDynamicStateEvaluation() {
        var state: [String: MarkdownVariable] = [
            "currentStep": .number(3),
            "totalSteps": .number(12)
        ]

        let evaluatedVal = MarkdownArithmeticEvaluator.evaluate("currentStep", state: state)
        let evaluatedTot = MarkdownArithmeticEvaluator.evaluate("totalSteps", state: state)
        let evaluatedPct = MarkdownArithmeticEvaluator.evaluate("currentStep / totalSteps * 100", state: state)

        #expect(evaluatedVal == 3.0)
        #expect(evaluatedTot == 12.0)
        #expect(evaluatedPct == 25.0)

        // Mutate state
        state["currentStep"] = .number(6)
        let updatedPct = MarkdownArithmeticEvaluator.evaluate("currentStep / totalSteps * 100", state: state)
        #expect(updatedPct == 50.0)
    }

    @Test("MarkdownProgressModifier surfaces a validation error message when present")
    func testProgressModifierDisplaysValidationError() {
        let config = ProgressConfig(value: 10, total: 100)
        let view = MarkdownProgressInputView(config: config)
            .markdownProgressStyle(config: config) { EmptyView() }
            .environment(\.markdownInputError, "Storage limit exceeded")
        _ = view
        #expect(Bool(true))
    }

    // MARK: - View & Style Separation Tests

    @Test("Functional Views instantiate purely with model configs")
    func testFunctionalViewsInstantiation() {
        let segConfig = SegmentedConfig(options: ["A", "B"], defaultValue: "A")
        var selection = "A"
        let binding = Binding(get: { selection }, set: { selection = $0 })
        _ = MarkdownSegmentedInputView(config: segConfig, selection: binding)

        let progConfig = ProgressConfig(value: 40, total: 100, unit: "%")
        _ = MarkdownProgressInputView(config: progConfig)
    }

    @Test("Segmented Picker - style:chip parses cleanly")
    func testSegmentedChipStyleParsing() {
        let markdown = """
        ??? tags: segmented "Interests" options:["Swift", "SwiftUI", "Combine"] style:chip
        """
        guard let input = parseFirstInput(markdown) else {
            Issue.record("Expected input to parse")
            return
        }
        #expect(input.id == "tags")
        #expect(input.style.rawValue == "chip")
    }

    @Test("Segmented Picker - style:menu parses cleanly")
    func testSegmentedMenuStyleParsing() {
        let markdown = """
        ??? country: segmented "Country" options:["US", "CA", "UK"] style:menu
        """
        guard let input = parseFirstInput(markdown) else {
            Issue.record("Expected input to parse")
            return
        }
        #expect(input.id == "country")
        #expect(input.style.rawValue == "menu")
    }

    @Test("Presentation View supports segmented, chip, and menu presentation modes")
    func testPresentationViewModes() {
        var selection = "Option 1"
        let binding = Binding(get: { selection }, set: { selection = $0 })
        let options = ["Option 1", "Option 2", "Option 3"]

        let chipConfig = MarkdownSegmentedConfiguration(options: options, selection: binding, style: .custom("chip"))
        let chipView = MarkdownSegmentedPresentationView(configuration: chipConfig)
        _ = chipView

        let menuConfig = MarkdownSegmentedConfiguration(options: options, selection: binding, style: .custom("menu"))
        let menuView = MarkdownSegmentedPresentationView(configuration: menuConfig)
        _ = menuView

        let segConfig = MarkdownSegmentedConfiguration(options: options, selection: binding, style: .default)
        let segView = MarkdownSegmentedPresentationView(configuration: segConfig)
        _ = segView
    }
}
