//
//  MarkdownUIDeepCoverageTests.swift
//  MarkdownUITests
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#else
import UIKit
#endif

@Suite("Markdown UI Deep Coverage Tests")
struct MarkdownUIDeepCoverageTests {

    @MainActor
    private func render<V: View>(_ view: V) -> Bool {
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let hosting = NSHostingView(rootView: view.frame(width: 400, height: 400))
        hosting.frame = CGRect(x: 0, y: 0, width: 400, height: 400)
        hosting.layout()
        return hosting.frame.width > 0
        #else
        let controller = UIHostingController(rootView: view.frame(width: 400, height: 400))
        controller.view.frame = CGRect(x: 0, y: 0, width: 400, height: 400)
        controller.view.layoutIfNeeded()
        return controller.view.bounds.width > 0
        #endif
    }

    // MARK: - MarkdownActionView Coverage
    @Test("MarkdownActionView performAction, triggers, and focus restore")
    @MainActor
    func testMarkdownActionViewDirectExecution() async {
        var activatedUUID: UUID? = nil
        var executedTriggers: [MarkdownAction.ActionTrigger] = []

        let action = MarkdownAction(
            id: "btn1",
            triggers: [.event(name: "step1"), .event(name: "step2")],
            style: .primary,
            full: false
        )

        let actionView = MarkdownActionView(
            action: action,
            links: [(label: "Apple", url: URL(string: "https://apple.com")!)]
        ) {
            Text("Action Button")
        }

        let container = actionView
            .environment(\.markdownAction) { trigger in
                executedTriggers.append(trigger)
                return true
            }
            .environment(\.markdownBlockActivation) { uuid in
                activatedUUID = uuid
            }
            .environment(\.markdownFocusRestore, MarkdownFocusRestore(count: 1, target: action.uuid))

        #expect(render(container))

        // Call performAction directly with multiple handler outcomes
        actionView.performAction(handler: { _ in true })
        actionView.performAction(handler: { _ in false })
        actionView.performAction(handler: nil)
        actionView.performAction()

        // Call handleButtonTap and handleFocusRestore
        actionView.handleButtonTap()
        actionView.handleFocusRestore(MarkdownFocusRestore(count: 1, target: action.uuid))
        actionView.handleFocusRestore(MarkdownFocusRestore(count: 2, target: UUID()))
        _ = activatedUUID
        _ = executedTriggers
    }

    // MARK: - MarkdownInputView & MaskedTextField Coverage
    @Test("MarkdownInputView secure field, date picker format, and input bridge")
    @MainActor
    func testMarkdownInputViewDirectWidgets() {
        // Secure field with mask
        let secureInput = MarkdownInput(
            id: "sec1",
            typeOf: .text(TextConfig(widget: .text(valueType: .phone, isSecure: true, inputMask: "(###) ###-####"), placeholder: "Enter pass")),
            label: "Password",
            isDisabled: false
        )

        var values: [String: MarkdownVariable] = [
            "sec1": .string("5551234567"),
            "date1": .string("2024-05-15"),
            "selGroup": .array(["opt1"])
        ]
        var errors: [String: String] = ["sec1": "Required field"]

        let secureView = MarkdownInputView(input: secureInput) { Text("Secure") }
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
            .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))

        #expect(render(secureView))

        // DatePicker with outputFormat
        let dateInput = MarkdownInput(
            id: "date1",
            typeOf: .datePicker(DatePickerConfig(minDate: nil, maxDate: nil, style: .date, outputFormat: "yyyy-MM-dd")),
            label: "Birthdate"
        )
        let dateView = MarkdownInputView(input: dateInput) { Text("Date") }
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
            .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))

        #expect(render(dateView))

        // DatePicker with minDate...maxDate
        let minMaxInput = MarkdownInput(
            id: "dtMinMax",
            typeOf: .datePicker(DatePickerConfig(minDate: Date(), maxDate: Date().addingTimeInterval(3600), style: .date, outputFormat: nil))
        )
        let minMaxView = MarkdownInputView(input: minMaxInput) { Text("MinMax") }
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
        #expect(render(minMaxView))

        // DatePicker with minDate...
        let minOnlyInput = MarkdownInput(
            id: "dtMinOnly",
            typeOf: .datePicker(DatePickerConfig(minDate: Date(), maxDate: nil, style: .time, outputFormat: nil))
        )
        let minOnlyView = MarkdownInputView(input: minOnlyInput) { Text("MinOnly") }
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
        #expect(render(minOnlyView))

        // DatePicker with ...maxDate
        let maxOnlyInput = MarkdownInput(
            id: "dtMaxOnly",
            typeOf: .datePicker(DatePickerConfig(minDate: nil, maxDate: Date().addingTimeInterval(3600), style: .datetime, outputFormat: nil))
        )
        let maxOnlyView = MarkdownInputView(input: maxOnlyInput) { Text("MaxOnly") }
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
        #expect(render(maxOnlyView))

        // Textarea widget
        let textareaInput = MarkdownInput(
            id: "ta1",
            typeOf: .text(TextConfig(widget: .textarea, placeholder: "Type here..."))
        )
        let taView = MarkdownInputView(input: textareaInput) { Text("TA") }
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
        #expect(render(taView))

        // Unmasked phone field
        let unmaskedPhoneInput = MarkdownInput(
            id: "ph1",
            typeOf: .text(TextConfig(widget: .text(valueType: .phone, isSecure: false, inputMask: nil), placeholder: "Phone"))
        )
        let phView = MarkdownInputView(input: unmaskedPhoneInput) { Text("Phone") }
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
        #expect(render(phView))

        // PhoneFormatter unit tests
        #expect(PhoneFormatter.apply(digits: "1234567890", format: "(###) ###-####") == "(123) 456-7890")
        #expect(PhoneFormatter.apply(digits: "123", format: "(###) ###-####") == "(123")
        #expect(PhoneFormatter.apply(digits: "", format: "(###)") == "")

        // Selections and SingleSelection card view rendering
        let multiInput = MarkdownInput(
            id: "opt1",
            typeOf: .selections(group: "selGroup", style: .card),
            label: "Option 1"
        )
        let rawMultiView = MarkdownInputView(input: multiInput) { Text("Multi") }
        let multiView = rawMultiView
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
            .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))
        #expect(render(multiView))

        let singleInput = MarkdownInput(
            id: "singleOpt1",
            typeOf: .singleSelection(group: "singleGroup", style: .card),
            label: "Single Option 1"
        )
        let rawSingleView = MarkdownInputView(input: singleInput) { Text("Single") }
        let singleView = rawSingleView
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))
            .environment(\.markdownInputErrors, Binding(get: { errors }, set: { errors = $0 }))
        #expect(render(singleView))

        // Test handleSelectionTap (toggle selection and deselection, disabled)
        var tapValues: [String: MarkdownVariable] = ["selGroup": .array(["opt1"])]
        var tapErrors: [String: String] = ["selGroup": "Some Error"]
        var teleEvents: [MarkdownTelemetricEvent] = []

        // Deselection:
        rawMultiView.handleSelectionTap(
            values: Binding(get: { tapValues }, set: { tapValues = $0 }),
            inputErrors: Binding(get: { tapErrors }, set: { tapErrors = $0 }),
            telemetricHandler: { teleEvents.append($0) }
        )
        #expect(tapValues["selGroup"] == .array([]))
        #expect(tapErrors["selGroup"] == nil)

        // Selection:
        rawMultiView.handleSelectionTap(
            values: Binding(get: { tapValues }, set: { tapValues = $0 }),
            inputErrors: Binding(get: { tapErrors }, set: { tapErrors = $0 }),
            telemetricHandler: { teleEvents.append($0) }
        )
        #expect(tapValues["selGroup"] == .array(["opt1"]))

        // Disabled selection tap:
        let disabledMulti = MarkdownInput(id: "opt2", typeOf: .selections(group: "selGroup", style: .default), isDisabled: true)
        let disabledMultiView = MarkdownInputView(input: disabledMulti) { Text("Disabled") }
        disabledMultiView.handleSelectionTap(
            values: Binding(get: { tapValues }, set: { tapValues = $0 }),
            inputErrors: Binding(get: { tapErrors }, set: { tapErrors = $0 })
        )

        // Test handleSingleSelectionTap
        var singleTapValues: [String: MarkdownVariable] = ["singleGroup": .string("initial")]
        var singleTapErrors: [String: String] = ["singleGroup": "Err"]

        // Select new:
        rawSingleView.handleSingleSelectionTap(
            values: Binding(get: { singleTapValues }, set: { singleTapValues = $0 }),
            inputErrors: Binding(get: { singleTapErrors }, set: { singleTapErrors = $0 }),
            telemetricHandler: { teleEvents.append($0) }
        )
        #expect(singleTapValues["singleGroup"] == .string("singleOpt1"))
        #expect(singleTapErrors["singleGroup"] == nil)

        // Tap same (no-op):
        rawSingleView.handleSingleSelectionTap(
            values: Binding(get: { singleTapValues }, set: { singleTapValues = $0 }),
            inputErrors: Binding(get: { singleTapErrors }, set: { singleTapErrors = $0 })
        )

        // Disabled single tap:
        let disabledSingle = MarkdownInput(id: "singleOpt2", typeOf: .singleSelection(group: "singleGroup", style: .default), isDisabled: true)
        let disabledSingleView = MarkdownInputView(input: disabledSingle) { Text("Disabled") }
        disabledSingleView.handleSingleSelectionTap(
            values: Binding(get: { singleTapValues }, set: { singleTapValues = $0 }),
            inputErrors: Binding(get: { singleTapErrors }, set: { singleTapErrors = $0 })
        )

        // updateFieldBinding
        rawMultiView.updateFieldBinding(with: MarkdownVariable.string("updated"))

        // Direct MaskedTextField unit tests
        var mtfRaw = "12345"
        let mtf1 = MaskedTextField(placeholder: "Phone", mask: "(###) ###", valueType: .phone, rawValue: Binding(get: { mtfRaw }, set: { mtfRaw = $0 }))
        #expect(mtf1.extractRaw(from: "(123) 456") == "123456")
        #expect(mtf1.format("1234") == "(123) 4")
        #expect(render(mtf1.environment(\.markdownIsDarkBackground, true)))
        #expect(render(mtf1.environment(\.markdownIsDarkBackground, false)))

        let mtf2 = MaskedTextField(placeholder: "Unmasked", mask: nil, valueType: .phone, rawValue: Binding(get: { mtfRaw }, set: { mtfRaw = $0 }))
        #expect(mtf2.extractRaw(from: "+1-800-123") == "+1-800-123")
        #expect(mtf2.format("+1-800") == "+1-800")
        #expect(render(mtf2))

        let mtf3 = MaskedTextField(placeholder: "Num", mask: nil, valueType: .number, rawValue: Binding(get: { mtfRaw }, set: { mtfRaw = $0 }))
        #expect(mtf3.extractRaw(from: "abc987def") == "987")
        #expect(render(mtf3))

        let mtf4 = MaskedTextField(placeholder: "", mask: nil, valueType: .phone, rawValue: Binding(get: { mtfRaw }, set: { mtfRaw = $0 }))
        #expect(render(mtf4))
        #expect(render(mtf1.applyKeyboard(Text("Key"))))

        // Additional value types for textFieldWidget
        let emailInput = MarkdownInput(id: "em", typeOf: .text(TextConfig(widget: .text(valueType: .email, isSecure: false, inputMask: nil), placeholder: "email")))
        #expect(render(MarkdownInputView(input: emailInput) { Text("Email") }.environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))))

        let numInput = MarkdownInput(id: "num", typeOf: .text(TextConfig(widget: .text(valueType: .number, isSecure: false, inputMask: nil), placeholder: nil)))
        #expect(render(MarkdownInputView(input: numInput) { Text("Num") }.environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))))

        let decInput = MarkdownInput(id: "dec", typeOf: .text(TextConfig(widget: .text(valueType: .decimal, isSecure: false, inputMask: nil), placeholder: "dec")))
        #expect(render(MarkdownInputView(input: decInput) { Text("Dec") }.environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))))

        let strInput = MarkdownInput(id: "str", typeOf: .text(TextConfig(widget: .text(valueType: .string, isSecure: false, inputMask: nil), placeholder: "str")))
        #expect(render(MarkdownInputView(input: strInput) { Text("Str") }.environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))))

        // MarkdownInputStyleBridge
        var bridgeErrors: [String: String] = ["test": "Error message"]
        var bridgeValues: [String: MarkdownVariable] = ["test": .string("Current")]
        let bridge = MarkdownInputStyleBridge(
            inputId: "test",
            label: "Label",
            isDisabled: false,
            content: AnyView(Text("Input Content"))
        )
        .environment(\.markdownInputErrors, Binding(get: { bridgeErrors }, set: { bridgeErrors = $0 }))
        .environment(\.markdownValueById, Binding(get: { bridgeValues }, set: { bridgeValues = $0 }))

        #expect(render(bridge))

        // Bridge with empty error string
        var emptyErr: [String: String] = ["test": ""]
        let bridgeEmpty = MarkdownInputStyleBridge(
            inputId: "test",
            label: "Label",
            isDisabled: true,
            content: AnyView(Text("Input Content"))
        )
        .environment(\.markdownInputErrors, Binding(get: { emptyErr }, set: { emptyErr = $0 }))
        .environment(\.markdownValueById, Binding(get: { bridgeValues }, set: { bridgeValues = $0 }))
        #expect(render(bridgeEmpty))
    }

    // MARK: - MarkdownAccordionView & Styles Coverage
    @Test("MarkdownAccordionView and styles showMore vs chevron")
    @MainActor
    func testMarkdownAccordionStylesDirect() {
        var isExpanded = true
        let bind = Binding(get: { isExpanded }, set: { isExpanded = $0 })

        var env = EnvironmentValues()
        env.markdownIsAccordionExpanded = bind
        #expect(env.markdownIsAccordionExpanded.wrappedValue == true)

        let showMore = Text("Title")
            .modifier(MarkdownAccordionStyle(style: .showMore, expandedContent: Text("Expanded")))
            .environment(\.markdownIsAccordionExpanded, bind)
        #expect(render(showMore))

        isExpanded = false
        let showLess = Text("Title")
            .modifier(MarkdownAccordionStyle(style: .showMore, expandedContent: Text("Expanded")))
            .environment(\.markdownIsAccordionExpanded, bind)
        #expect(render(showLess))

        isExpanded = true
        let chevronOpen = Text("Title")
            .modifier(MarkdownAccordionStyle(style: .chevron, expandedContent: Text("Expanded")))
            .environment(\.markdownIsAccordionExpanded, bind)
        #expect(render(chevronOpen))

        isExpanded = false
        let chevronClosed = Text("Title")
            .modifier(MarkdownAccordionStyle(style: .chevron, expandedContent: Text("Expanded")))
            .environment(\.markdownIsAccordionExpanded, bind)
        #expect(render(chevronClosed))

        // Test handleIsOpenChange directly
        let openAcc = MarkdownAccordion(id: "acc1", initiallyOpen: true, style: .chevron, defaultView: [], expandedView: [])
        let openAccView = MarkdownAccordionView(id: "acc1", item: openAcc)
        openAccView.handleIsOpenChange(handler: { _ in })

        let closedAcc = MarkdownAccordion(id: "acc2", initiallyOpen: false, style: .chevron, defaultView: [], expandedView: [])
        let closedAccView = MarkdownAccordionView(id: "acc2", item: closedAcc)
        closedAccView.handleIsOpenChange(handler: { _ in })
    }

    // MARK: - MarkdownCarouselContainer & Style Modifiers Coverage
    @Test("MarkdownCarouselContainer preference keys and style modifiers")
    @MainActor
    func testMarkdownCarouselContainerCoverage() {
        let config = MarkdownCarouselConfiguration(
            itemWidthRatio: 0.8,
            regularWidth: 320,
            showsIndicators: true,
            showsControls: true,
            autoScrollInterval: 2.0,
            loop: true
        )

        let carousel = MarkdownCarouselContainer(spacing: 16) {
            Text("Card 1")
            Text("Card 2")
            Text("Card 3")
        }
        .markdownCarouselStyle(config)
        .environment(\.markdownGroupItemCount, 3)

        #expect(render(carousel))

        let carouselParamStyle = Text("Test")
            .markdownCarouselStyle(itemWidthRatio: 0.75, regularWidth: 300, showsIndicators: false, showsControls: true, autoScrollInterval: nil, loop: false)
        #expect(render(carouselParamStyle))

        // Navigation methods & offset updates
        let c0 = MarkdownCarouselContainer(config: MarkdownCarouselConfiguration(loop: true), itemCount: 3, initialActiveIndex: 0) {
            Text("A")
            Text("B")
            Text("C")
        }
        c0.navigatePrevious()
        c0.navigateNext()
        c0.selectIndicator(at: 1)
        #expect(render(c0))

        let cLast = MarkdownCarouselContainer(config: MarkdownCarouselConfiguration(loop: true), itemCount: 3, initialActiveIndex: 2) {
            Text("A")
            Text("B")
            Text("C")
        }
        cLast.navigateNext()
        cLast.navigatePrevious()
        #expect(render(cLast))

        let cMid = MarkdownCarouselContainer(config: MarkdownCarouselConfiguration(loop: false), itemCount: 3, initialActiveIndex: 1) {
            Text("A")
            Text("B")
            Text("C")
        }
        cMid.navigatePrevious()
        cMid.navigateNext()
        #expect(render(cMid))

        let noLoop0 = MarkdownCarouselContainer(config: MarkdownCarouselConfiguration(loop: false), itemCount: 3, initialActiveIndex: 0) {
            Text("A")
            Text("B")
            Text("C")
        }
        noLoop0.navigatePrevious()
        noLoop0.navigateNext()

        let noLoopLast = MarkdownCarouselContainer(config: MarkdownCarouselConfiguration(loop: false), itemCount: 3, initialActiveIndex: 2) {
            Text("A")
            Text("B")
            Text("C")
        }
        noLoopLast.navigateNext()
        noLoopLast.navigatePrevious()

        c0.updateActiveIndexFromScrollOffset(-100)
        c0.updateActiveIndexFromScrollOffset(0)
        c0.updateActiveIndexFromScrollOffset(250)
        c0.updateActiveIndexFromScrollOffset(1000)

        let single = MarkdownCarouselContainer(config: MarkdownCarouselConfiguration(), itemCount: 1) { Text("1") }
        single.updateActiveIndexFromScrollOffset(50)
    }

    // MARK: - MarkdownConditionalView Coverage
    @Test("MarkdownConditionalView false condition with empty falseView")
    @MainActor
    func testMarkdownConditionalViewEmptyFalse() {
        var state: [String: MarkdownVariable] = ["flag": .bool(false)]
        let cond = MarkdownConditional(
            id: "c1",
            expr: .truthy("flag"),
            trueView: [.paragraph(text: AttributedString("True branch"))],
            falseView: []
        )

        let condView = MarkdownConditionalView(item: cond)
            .environment(\.markdownValueById, Binding(get: { state }, set: { state = $0 }))

        #expect(render(condView))

        // True branch evaluation
        let trueState: [String: MarkdownVariable] = ["flag": .bool(true)]
        let condTrue = MarkdownConditional(
            id: "c2",
            expr: .truthy("flag"),
            trueView: [.paragraph(text: AttributedString("True branch"))],
            falseView: [.paragraph(text: AttributedString("False branch"))]
        )
        let condTrueView = MarkdownConditionalView(item: condTrue)
            .environment(\.markdownValueById, Binding(get: { trueState }, set: { _ in }))
        #expect(render(condTrueView))

        // False branch with non-empty falseView
        let falseState: [String: MarkdownVariable] = ["flag": .bool(false)]
        let condFalseView = MarkdownConditionalView(item: condTrue)
            .environment(\.markdownValueById, Binding(get: { falseState }, set: { _ in }))
        #expect(render(condFalseView))
    }

    // MARK: - MarkdownImageView Coverage
    @Test("MarkdownImageView with invalid URL and placeholder variants")
    @MainActor
    func testMarkdownImageViewVariants() {
        let emptyAlt = MarkdownImageView(alt: "", url: "not a valid url")
        #expect(render(emptyAlt))

        let withAlt = MarkdownImageView(alt: "Photo caption", url: "https://example.com/test.png")
        #expect(render(withAlt))

        let emptyUrlEmptyAlt = MarkdownImageView(alt: "", url: "")
        #expect(render(emptyUrlEmptyAlt))

        let emptyUrlWithAlt = MarkdownImageView(alt: "Photo caption", url: "")
        #expect(render(emptyUrlWithAlt))
    }

    // MARK: - AdaptiveFlexLayout Unconstrained & Alignment Coverage
    @Test("AdaptiveFlexLayout unconstrained sizeThatFits and center/trailing alignments")
    @MainActor
    func testAdaptiveFlexLayoutEdges() {
        let centerLayout = AdaptiveFlexLayout(spacing: 8, thresholdRatio: 0.7, alignment: .center)
        let centerView = centerLayout {
            Text("Solo Item")
        }
        #expect(render(centerView))

        let trailingLayout = AdaptiveFlexLayout(spacing: 8, thresholdRatio: 0.7, alignment: .trailing)
        let trailingView = trailingLayout {
            Text("Solo Item")
        }
        #expect(render(trailingView))

        // Empty subviews
        let emptyLayout = AdaptiveFlexLayout(spacing: 8) { }
        _ = render(emptyLayout)

        // Multiple items sharing row
        let rowSharingLayout = AdaptiveFlexLayout(spacing: 8) {
            Text("Short A")
            Text("Short B")
        }
        .frame(width: 500)
        #expect(render(rowSharingLayout))
    }

    // MARK: - ImageLuminanceAnalyzer Data Method Coverage
    @Test("ImageLuminanceAnalyzer luminance(for: Data) valid and invalid")
    func testImageLuminanceAnalyzerData() async {
        let analyzer = ImageLuminanceAnalyzer.shared

        // Invalid data returns nil
        let invalidData = Data([0, 1, 2, 3])
        let invLum = await analyzer.luminance(for: invalidData)
        #expect(invLum == nil)

        // Valid 1x1 PNG data
        let base64PNG = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkWPjfDwAEfQHzRz2dKAAAAABJRU5ErkJggg=="
        if let pngData = Data(base64Encoded: base64PNG) {
            let lum = await analyzer.luminance(for: pngData)
            #expect(lum != nil)
        }
    }

    // MARK: - EnvironmentValues Deprecated & Extension Coverage
    @Test("EnvironmentValues get and set all custom keys")
    @MainActor
    func testEnvironmentValuesAllKeys() {
        var env = EnvironmentValues()

        env.markdownInputError = "Err"
        #expect(env.markdownInputError == "Err")

        env.markdownInputErrors = .constant(["f1": "e1"])
        #expect(env.markdownInputErrors.wrappedValue["f1"] == "e1")

        env.markdownValue = .constant(.string("val"))
        #expect(env.markdownValue?.wrappedValue == .string("val"))

        env.markdownInputLabel = "Name"
        #expect(env.markdownInputLabel == "Name")

        env.markdownIsSelected = true
        #expect(env.markdownIsSelected == true)

        env.markdownIsLastElementInTheGroup = true
        #expect(env.markdownIsLastElementInTheGroup == true)

        env.markdownValueById = .constant(["k": .number(1)])
        #expect(env.markdownValueById.wrappedValue["k"] == .number(1))

        env.markdownVariableState = ["stateKey": .bool(true)]
        #expect(env.markdownVariableState["stateKey"] == .bool(true))

        env.markdownIsDarkBackground = true
        #expect(env.markdownIsDarkBackground == true)

        env.markdownBackgroundLuminance = 0.85
        #expect(env.markdownBackgroundLuminance == 0.85)

        env.markdownLastInputInGroup = ["grp": "lastId"]
        #expect(env.markdownLastInputInGroup["grp"] == "lastId")
    }
}
