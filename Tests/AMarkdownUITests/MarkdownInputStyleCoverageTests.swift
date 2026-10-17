//
//  MarkdownInputStyleCoverageTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Input Component & Style Coverage Tests")
@MainActor
struct MarkdownInputStyleCoverageTests {

    // MARK: - MarkdownSelectionsStyle Tests

    @Test func testSelectionsCardStyleRenderingSelectedAndUnselected() {
        let selectedButton = Button("Option A") {}
            .markdownSelections(style: .card, full: false)
            .environment(\.markdownIsSelected, true)
            .environment(\.markdownIsLastElementInTheGroup, true)
            .environment(\.markdownInputError, nil)
            .frame(width: 300)

        let selectedRenderer = ImageRenderer(content: selectedButton)
        #if os(macOS)
        #expect(selectedRenderer.nsImage != nil)
        #else
        #expect(selectedRenderer.uiImage != nil)
        #endif

        let unselectedWithError = Button("Option B") {}
            .markdownSelections(style: .card, full: true)
            .environment(\.markdownIsSelected, false)
            .environment(\.markdownIsLastElementInTheGroup, true)
            .environment(\.markdownInputError, "Please choose an option")
            .frame(width: 300)

        let unselectedRenderer = ImageRenderer(content: unselectedWithError)
        #if os(macOS)
        #expect(unselectedRenderer.nsImage != nil)
        #else
        #expect(unselectedRenderer.uiImage != nil)
        #endif
    }

    @Test func testSelectionsDefaultStyleRendering() {
        let defaultButton = Button("Check me") {}
            .markdownSelections(style: .default, full: false)
            .environment(\.markdownIsSelected, false)
            .frame(width: 250)

        let renderer = ImageRenderer(content: defaultButton)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif

        let checkedButton = Button("Checked") {}
            .markdownSelections(style: .default, full: false)
            .environment(\.markdownIsSelected, true)
            .frame(width: 250)

        let checkedRenderer = ImageRenderer(content: checkedButton)
        #if os(macOS)
        #expect(checkedRenderer.nsImage != nil)
        #else
        #expect(checkedRenderer.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownTextAreaModifier Tests

    @Test func testTextAreaModifierRenderingVariants() {
        let areaView = TextEditor(text: .constant("Sample body text"))
            .markdownTextAreaStyle(placeholder: "Enter additional comments...", full: true) {
                Text("Maximum 500 characters allowed.")
            }
            .environment(\.markdownInputLabel, "Feedback")
            .environment(\.markdownInputError, nil)
            .frame(width: 360, height: 200)

        let renderer = ImageRenderer(content: areaView)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif

        let areaWithError = TextEditor(text: .constant(""))
            .markdownTextAreaStyle(placeholder: "Required notes", full: false) {
                EmptyView()
            }
            .environment(\.markdownInputLabel, "Required Notes")
            .environment(\.markdownInputError, "This field cannot be empty")
            .environment(\.markdownIsDarkBackground, true)
            .frame(width: 360, height: 180)

        let errorRenderer = ImageRenderer(content: areaWithError)
        #if os(macOS)
        #expect(errorRenderer.nsImage != nil)
        #else
        #expect(errorRenderer.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownDatePickerModifier Tests

    @Test func testDatePickerModifierRenderingVariants() {
        let config = DatePickerConfig(
            minDate: Date(timeIntervalSince1970: 0),
            maxDate: Date(timeIntervalSinceNow: 86400 * 365),
            style: .date,
            outputFormat: "yyyy-MM-dd"
        )

        let dateView = DatePicker("Select Date", selection: .constant(Date()))
            .markdownDatePickerStyle(config: config, full: true) {
                Text("Select your preferred departure date")
            }
            .environment(\.markdownInputLabel, "Departure Date")
            .environment(\.markdownInputError, nil)
            .frame(width: 360, height: 120)

        let renderer = ImageRenderer(content: dateView)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif

        let dateWithError = DatePicker("Select Date", selection: .constant(Date()))
            .markdownDatePickerStyle(config: config, full: false) {
                EmptyView()
            }
            .environment(\.markdownInputLabel, "Return Date")
            .environment(\.markdownInputError, "Return date must be after departure")
            .environment(\.markdownIsDarkBackground, true)
            .frame(width: 360, height: 120)

        let errorRenderer = ImageRenderer(content: dateWithError)
        #if os(macOS)
        #expect(errorRenderer.nsImage != nil)
        #else
        #expect(errorRenderer.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownSliderModifier Tests

    @Test func testSliderModifierRenderingAcrossColorBands() {
        let labels = [
            SliderLabel(position: 0, text: "Min"),
            SliderLabel(position: 50, text: "Mid"),
            SliderLabel(position: 100, text: "Max")
        ]
        let config = SliderConfig(min: 0, max: 100, step: 1, labels: labels)

        // Low fraction (< 0.25 -> blue)
        let sliderLow = Slider(value: .constant(10), in: 0...100)
            .markdownSliderStyle(config: config, full: true) {
                Text("Adjust volume")
            }
            .environment(\.markdownInputLabel, "Volume (Low)")
            .environment(\.markdownValue, .constant(.number(10)))
            .frame(width: 360, height: 100)

        let rendererLow = ImageRenderer(content: sliderLow)
        #if os(macOS)
        #expect(rendererLow.nsImage != nil)
        #else
        #expect(rendererLow.uiImage != nil)
        #endif

        // Mid fraction (0.5 -> teal)
        let sliderMid = Slider(value: .constant(50), in: 0...100)
            .markdownSliderStyle(config: config, full: false) {
                EmptyView()
            }
            .environment(\.markdownInputLabel, "Volume (Mid)")
            .environment(\.markdownValue, .constant(.number(50)))
            .frame(width: 360, height: 100)

        let rendererMid = ImageRenderer(content: sliderMid)
        #if os(macOS)
        #expect(rendererMid.nsImage != nil)
        #else
        #expect(rendererMid.uiImage != nil)
        #endif

        // High fraction (0.7 -> orange)
        let sliderHigh = Slider(value: .constant(70), in: 0...100)
            .markdownSliderStyle(config: config, full: false) {
                EmptyView()
            }
            .environment(\.markdownInputLabel, "Volume (High)")
            .environment(\.markdownValue, .constant(.number(70)))
            .frame(width: 360, height: 100)

        let rendererHigh = ImageRenderer(content: sliderHigh)
        #if os(macOS)
        #expect(rendererHigh.nsImage != nil)
        #else
        #expect(rendererHigh.uiImage != nil)
        #endif

        // Max fraction (0.95 -> red) with error
        let sliderMax = Slider(value: .constant(95), in: 0...100)
            .markdownSliderStyle(config: config, full: true) {
                Text("Warning: high volume may damage hearing")
            }
            .environment(\.markdownInputLabel, "Volume (Max)")
            .environment(\.markdownValue, .constant(.number(95)))
            .environment(\.markdownInputError, "Level too high")
            .frame(width: 360, height: 100)

        let rendererMax = ImageRenderer(content: sliderMax)
        #if os(macOS)
        #expect(rendererMax.nsImage != nil)
        #else
        #expect(rendererMax.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownInputView Direct Tests

    @Test func testMarkdownInputViewDirectRendering() {
        var stateValues: [String: MarkdownVariable] = [
            "pref": .array(["opt1"]),
            "radioPref": .string("r1"),
            "sliderVal": .number(45),
            "toggleVal": .bool(true)
        ]
        var errors: [String: String] = [:]

        // 1. Multi selections checkbox input
        let multiInput = MarkdownInput(
            id: "opt1",
            typeOf: .selections(group: "pref", style: .card),
            label: "Option 1"
        )
        let multiView = MarkdownInputView(input: multiInput) {
            Text("Option 1 Label")
        }
        .environment(\.markdownValueById, Binding(get: { stateValues }, set: { stateValues = $0 }))
        .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))
        .frame(width: 300)

        let multiRenderer = ImageRenderer(content: multiView)
        #if os(macOS)
        #expect(multiRenderer.nsImage != nil)
        #else
        #expect(multiRenderer.uiImage != nil)
        #endif

        // 2. Single selection radio input
        let singleInput = MarkdownInput(
            id: "r1",
            typeOf: .singleSelection(group: "radioPref", style: .default),
            label: "Radio 1"
        )
        let singleView = MarkdownInputView(input: singleInput) {
            Text("Radio 1 Label")
        }
        .environment(\.markdownValueById, Binding(get: { stateValues }, set: { stateValues = $0 }))
        .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))
        .frame(width: 300)

        let singleRenderer = ImageRenderer(content: singleView)
        #if os(macOS)
        #expect(singleRenderer.nsImage != nil)
        #else
        #expect(singleRenderer.uiImage != nil)
        #endif

        // 3. Toggle input
        let toggleInput = MarkdownInput(
            id: "toggleVal",
            typeOf: .toggle(ToggleConfig()),
            label: "Enable Notifications"
        )
        let toggleView = MarkdownInputView(input: toggleInput) {
            Text("Enable Notifications")
        }
        .environment(\.markdownValueById, Binding(get: { stateValues }, set: { stateValues = $0 }))
        .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))
        .frame(width: 300)

        let toggleRenderer = ImageRenderer(content: toggleView)
        #if os(macOS)
        #expect(toggleRenderer.nsImage != nil)
        #else
        #expect(toggleRenderer.uiImage != nil)
        #endif

        // 4. Slider input
        let sliderInput = MarkdownInput(
            id: "sliderVal",
            typeOf: .slider(SliderConfig(min: 0, max: 100, step: 1, labels: nil)),
            label: "Volume"
        )
        let sliderView = MarkdownInputView(input: sliderInput) {
            EmptyView()
        }
        .environment(\.markdownValueById, Binding(get: { stateValues }, set: { stateValues = $0 }))
        .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))
        .frame(width: 300)

        let sliderRenderer = ImageRenderer(content: sliderView)
        #if os(macOS)
        #expect(sliderRenderer.nsImage != nil)
        #else
        #expect(sliderRenderer.uiImage != nil)
        #endif

        // 5. DatePicker input with outputFormat
        let dateInput = MarkdownInput(
            id: "dateVal",
            typeOf: .datePicker(DatePickerConfig(minDate: nil, maxDate: nil, style: .date, outputFormat: "yyyy-MM-dd")),
            label: "Birthdate"
        )
        let dateView = MarkdownInputView(input: dateInput) {
            EmptyView()
        }
        .environment(\.markdownValueById, Binding(get: { stateValues }, set: { stateValues = $0 }))
        .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))
        .frame(width: 300)

        let dateRenderer = ImageRenderer(content: dateView)
        #if os(macOS)
        #expect(dateRenderer.nsImage != nil)
        #else
        #expect(dateRenderer.uiImage != nil)
        #endif
    }

    @Test func testToggleLabelNotStruckThroughInOnOrOffState() {
        // Default environment: strikethroughOnCompletion must be false
        let env = EnvironmentValues()
        #expect(env.markdownToggleStrikethroughOnCompletion == false)

        // Verify Toggle renders both on and off states without crashing or requiring strikethrough
        let toggleOn = Toggle("Active Mode", isOn: .constant(true))
            .markdownToggleStyle { Text("Secondary notes") }
        let toggleOff = Toggle("Active Mode", isOn: .constant(false))
            .markdownToggleStyle { Text("Secondary notes") }

        let onRenderer = ImageRenderer(content: toggleOn.frame(width: 300))
        let offRenderer = ImageRenderer(content: toggleOff.frame(width: 300))

        #if os(macOS)
        #expect(onRenderer.nsImage != nil)
        #expect(offRenderer.nsImage != nil)
        #else
        #expect(onRenderer.uiImage != nil)
        #expect(offRenderer.uiImage != nil)
        #endif
    }
}

