//
//  MarkdownInputStyleTests.swift
//  MarkdownUI
//
import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("Input Element Style Attribute Tests")
@MainActor
struct MarkdownInputStyleTests {

    private func parseFirstInput(_ markdown: String) -> MarkdownInput? {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks.compactMap { block in
            if case .input(let type, _) = block { return type }
            return nil
        }.first
    }

    @Test func inputFieldWithoutStyleDefaultsToDefault() {
        let md = """
        ??? username
        type: string
        label: Username
        ???
        """
        guard let input = parseFirstInput(md) else {
            Issue.record("Expected input to parse"); return
        }
        #expect(input.style == .default)
    }

    @Test func inputFieldWithExplicitDefaultStyle() {
        let md = """
        ??? username
        type: string
        style: default
        ???
        """
        guard let input = parseFirstInput(md) else {
            Issue.record("Expected input to parse"); return
        }
        #expect(input.style == .default)
    }

    @Test func inputFieldWithCustomStyle() {
        let md = """
        ??? username
        type: string
        style: outlined
        label: Username
        ???
        """
        guard let input = parseFirstInput(md) else {
            Issue.record("Expected input to parse"); return
        }
        #expect(input.style == .custom("outlined"))
    }

    @Test func inputAreaWithCustomStyle() {
        let md = """
        ??? bio
        typeOf: textarea
        style: floating
        ???
        """
        guard let input = parseFirstInput(md) else {
            Issue.record("Expected input to parse"); return
        }
        #expect(input.style == .custom("floating"))
    }

    @Test func toggleAndSliderWithCustomStyles() {
        let toggleMd = """
        ??? agree
        typeOf: toggle
        style: switchPill
        ???
        """
        let toggleInput = parseFirstInput(toggleMd)
        #expect(toggleInput?.style == .custom("switchPill"))

        let sliderMd = """
        ??? volume
        typeOf: slider
        style: rotaryDial
        min: 0
        max: 10
        ???
        """
        let sliderInput = parseFirstInput(sliderMd)
        #expect(sliderInput?.style == .custom("rotaryDial"))
    }

    @Test func datePickerLegacyModeVsCustomStyle() {
        // Legacy style: time sets picker mode to time and style to .default
        let legacyMd = """
        ??? appointment
        typeOf: datepicker
        style: time
        ???
        """
        guard let legacyInput = parseFirstInput(legacyMd) else {
            Issue.record("Expected datepicker to parse"); return
        }
        #expect(legacyInput.style == .default)
        if case .datePicker(let config) = legacyInput.typeOf {
            #expect(config.style == .time)
        } else {
            Issue.record("Expected datePicker typeOf")
        }

        // Custom style with datestyle: mode
        let customMd = """
        ??? meeting
        typeOf: datepicker
        datestyle: datetime
        style: compactCalendar
        ???
        """
        guard let customInput = parseFirstInput(customMd) else {
            Issue.record("Expected datepicker to parse"); return
        }
        #expect(customInput.style == .custom("compactCalendar"))
        if case .datePicker(let config) = customInput.typeOf {
            #expect(config.style == .datetime)
        } else {
            Issue.record("Expected datePicker typeOf")
        }
    }

    @Test func styleTrimmingAndCaseInsensitivityForDefault() {
        #expect(MarkdownInput.InputStyle.style(for: "") == .default)
        #expect(MarkdownInput.InputStyle.style(for: "   ") == .default)
        #expect(MarkdownInput.InputStyle.style(for: "default") == .default)
        #expect(MarkdownInput.InputStyle.style(for: "DEFAULT") == .default)
        #expect(MarkdownInput.InputStyle.style(for: "  Default  ") == .default)
        #expect(MarkdownInput.InputStyle.style(for: "  customPill  ") == .custom("customPill"))
    }

    @Test func consumingAppCustomBlockStyleIntercept() {
        var interceptedCustom = false
        var fellThroughDefault = false

        let hostStyle = MarkdownBlockStyle { config in
            if case .inputField(let style, _) = config.type {
                switch style {
                case .custom("outlined", _):
                    interceptedCustom = true
                    return AnyView(Text("Custom Outlined Control"))
                case .default:
                    fellThroughDefault = true
                    return nil
                default:
                    return nil
                }
            }
            return nil
        }

        let customConfig = MarkdownBlockConfiguration(
            content: AnyView(Text("Raw")),
            type: .inputField(style: .custom("outlined"), full: false)
        )
        let customRendered = hostStyle.render(customConfig, fallback: MarkdownBlockStyle.defaultStyle)
        #expect(interceptedCustom == true)
        _ = customRendered

        let defaultConfig = MarkdownBlockConfiguration(
            content: AnyView(Text("Raw")),
            type: .inputField(style: .default, full: false)
        )
        let defaultRendered = hostStyle.render(defaultConfig, fallback: MarkdownBlockStyle.defaultStyle)
        #expect(fellThroughDefault == true)
        _ = defaultRendered
    }

    @Test func testTargetedBlockStyleModifierOnView() {
        let view = MarkdownView(markdown: "?? test [outlined] | label: Name")
            .markdownBlockStyle(.inputField, style: .custom("outlined")) { config in
                Text("Custom Outlined")
            }
        _ = view
    }
}
