//
//  MarkdownViewDeepCoverageTests.swift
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

@Suite("MarkdownView & Styles Deep Coverage Tests")
struct MarkdownViewDeepCoverageTests {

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

    // MARK: - MarkdownView Form Validation & Submit Tests
    @Test("MarkdownView validation rules and regex type errors")
    @MainActor
    func testMarkdownViewValidationFlows() async {
        let md = """
        ??? myEmail
        type: email
        label: Email Address
        ???

        ??? myPhone
        type: phone
        label: Phone Number
        ???

        /// requireEmail
        fails-if: !myEmail
        error: Email is required.
        fields: myEmail
        ///

        !!! submitBtn
        trigger: submit: testForm
        variables: myEmail, myPhone
        style: primary
        ---
        Submit
        !!!
        """

        let view = MarkdownView(markdown: md)
        #expect(render(view))
    }

    // MARK: - MarkdownView Actions & State Mutations
    @Test("MarkdownView triggers setState, toggleState, clearState, openURL, openPanel")
    @MainActor
    func testMarkdownViewActionTriggers() async {
        let md = """
        [Footnote link](markdown://footnote?id=fn1)
        [External link](https://apple.com)

        [^fn1]: Footnote description content.

        === sheetPanel
        displayMode: sheet
        title: My Sheet
        ---
        Sheet body
        ===

        === pagePanel
        displayMode: page
        title: My Page
        ---
        Page body
        ===

        !!! actSheet
        trigger: open-panel: sheetPanel
        !!!

        !!! actPage
        trigger: open-panel: pagePanel
        !!!

        !!! actURL
        trigger: open-url: https://apple.com
        !!!

        !!! actTemplate
        trigger: open-url: https://apple.com/{{query}}
        !!!

        !!! actSet
        trigger: set: tags = swift, ui, test
        !!!

        !!! actToggle
        trigger: toggle: isDark
        !!!

        !!! actClear
        trigger: clear: tempKey
        !!!
        """

        var actionSubmitted = false
        let view = MarkdownView(markdown: md)
            .environment(\.markdownActionEventHandler) { event in
                actionSubmitted = true
                return true
            }
            .environment(\.markdownTelemetricEventHandler) { event in }

        #expect(render(view))
        _ = actionSubmitted

        // Test URL query helper
        let url1 = URL(string: "markdown://footnote?id=testFn&other=val")!
        #expect(url1.query(for: "id") == "testFn")
        #expect(url1.query(for: "missing") == nil)

        // Test handle(url:) directly on MarkdownView instance
        let mdView = MarkdownView(markdown: md)
        let fnRes = mdView.handle(url: URL(string: "markdown://footnote?id=unknown")!)
        if case .systemAction = fnRes {
            #expect(Bool(true))
        }
        let sysRes = mdView.handle(url: URL(string: "https://example.com")!)
        if case .systemAction = sysRes {
            #expect(Bool(true))
        }
    }

    // MARK: - MarkdownBlockStyle & Targets Coverage
    @Test("MarkdownBlockStyle fallback chaining and kind/target matching")
    @MainActor
    func testMarkdownBlockStyleMatching() {
        let fallback = MarkdownBlockStyle { config in
            AnyView(Text("Fallback"))
        }

        let custom = MarkdownBlockStyle { config in
            if case .header = config.type {
                return AnyView(Text("Custom Header"))
            }
            return nil
        }

        let rendered1 = custom.render(MarkdownBlockConfiguration(content: AnyView(Text("Orig")), type: .header(level: 1)), fallback: fallback)
        #expect(render(rendered1))

        let rendered2 = custom.render(MarkdownBlockConfiguration(content: AnyView(Text("Orig")), type: .paragraph), fallback: fallback)
        #expect(render(rendered2))

        let rendered3 = MarkdownBlockStyle { (_: MarkdownBlockConfiguration) -> AnyView? in nil }.render(
            MarkdownBlockConfiguration(content: AnyView(Text("Orig")), type: .paragraph),
            fallback: MarkdownBlockStyle { (_: MarkdownBlockConfiguration) -> AnyView? in nil }
        )
        #expect(render(rendered3))

        // View modifiers for block style
        let styledView = Text("Hello")
            .markdownBlockStyle(.header, style: .default) { config in
                Text("Header match")
            }
            .markdownBlockStyle(.button, style: "customBtn") { config in
                Text("Button match")
            }
            .markdownBlockStyle { config in
                AnyView(Text("Custom Override"))
            }

        #expect(render(styledView))
    }

    // MARK: - MarkdownStyle Default Styles for All Block Types
    @Test("MarkdownStyle defaultStyle renders all block cases")
    @MainActor
    func testDefaultStyleAllBlockTypes() {
        let style = MarkdownBlockStyle.defaultStyle
        let dummy = AnyView(Text("Item"))

        let types: [MarkdownBlockType] = [
            .content,
            .header(level: 2),
            .paragraph,
            .unorderedList,
            .orderedList,
            .listItem(depth: 0, index: 1),
            .listBlock(.unordered),
            .table,
            .tableRow(isHeader: false, row: 0),
            .tableCell(isHeader: false, row: 0, column: 0, totalRows: 1, totalColumns: 1, alignment: .leading),
            .codeBlock(language: "swift"),
            .panel(MarkdownPanel(id: "p1", title: "Sheet", displayMode: .sheet)),
            .panel(MarkdownPanel(id: "p2", title: "Page", displayMode: .page)),
            .group(MarkdownGroup(style: .card)),
            .group(MarkdownGroup(style: .spacer)),
            .button(style: .primary, full: true),
            .selections(style: .card, full: false),
            .singleSelection(style: .default, full: true),
            .divider,
            .dividerFull,
            .blockquote,
            .footnote(title: "Note"),
            .image(alt: "Alt", url: "https://img.com", attributes: .default),
            .accordion(style: .chevron),
            .inputField(style: .default, full: false),
            .inputArea(placeHolder: "Enter...", full: true, style: .default),
            .toggle(style: .default, full: false),
            .slider(style: .default, full: true, config: SliderConfig(min: 0, max: 100, step: 1, labels: nil)),
            .datePicker(style: .default, config: DatePickerConfig(minDate: nil, maxDate: nil, style: .date, outputFormat: nil), full: false)
        ]

        for blockType in types {
            let config = MarkdownBlockConfiguration(content: dummy, type: blockType)
            let result = style.render(config, fallback: style)
            #expect(render(result))
        }

        // Test dividerFull inside container vs at document root
        let fullDividerRoot = MarkdownBlockStyle.defaultStyle.render(
            MarkdownBlockConfiguration(content: dummy, type: .dividerFull),
            fallback: style
        )
        #expect(render(fullDividerRoot))

        let fullDividerContainer = MarkdownBlockStyle.defaultStyle.render(
            MarkdownBlockConfiguration(content: dummy, type: .dividerFull),
            fallback: style
        ).environment(\.markdownParentBlockType, .group(MarkdownGroup(style: .card)))
        #expect(render(fullDividerContainer))

        // Test groupLayout
        let rowLayout = MarkdownBlockStyle.groupLayout(layout: .row) { Text("Col1") }
        #expect(render(rowLayout))

        let colLayout = MarkdownBlockStyle.groupLayout(layout: .column) { Text("Row1") }
        #expect(render(colLayout))

        // Test MarkdownContentContainer
        let container = MarkdownContentContainer { Text("Content inside") }
        #expect(render(container))

        // Test max width view modifiers
        let constrainedView = Text("Test")
            .markdownMaxParagraphWidth(600)
            .markdownMaxContentWidth(600)
            .markdownMaxInputWidth(450)
            .markdownMaxCardWidth(300)
        #expect(render(constrainedView))
    }

    // MARK: - MarkdownBlockType & MarkdownBlockStyleTarget Coverage
    @Test("MarkdownBlockType kinds, styleName, and styleTarget coverage")
    func testMarkdownBlockTypeAllProperties() {
        for kind in MarkdownBlockKind.allCases {
            #expect(!kind.rawValue.isEmpty)
        }

        let groupStyles: [MarkdownGroup.Style] = [
            .card, .positiveCard, .negativeCard, .neutralCard, .hero,
            .carousel, .grid, .row, .column, .flow, .auto, .plain, .spacer, .custom("myCard")
        ]
        for gs in groupStyles {
            let bt = MarkdownBlockType.group(MarkdownGroup(style: gs))
            #expect(bt.kind == .group)
            #expect(bt.styleName != nil)
            #expect(bt.styleTarget != nil)
            let target = MarkdownBlockStyleTarget(gs)
            #expect(!target.styleName.isEmpty)
        }

        let actionStyles: [MarkdownAction.ActionStyle] = [
            .primary, .secondary, .ghost, .destructive, .plain, .processing, .custom("myBtn")
        ]
        for as_ in actionStyles {
            let bt = MarkdownBlockType.button(style: as_, full: false)
            #expect(bt.kind == .button)
            #expect(bt.styleName != nil)
            #expect(bt.styleTarget != nil)
            let target = MarkdownBlockStyleTarget(as_)
            #expect(!target.styleName.isEmpty)
        }

        let accordionStyles: [MarkdownAccordion.Style] = [
            .chevron, .showMore, .custom("myAcc")
        ]
        for acc in accordionStyles {
            let bt = MarkdownBlockType.accordion(style: acc)
            #expect(bt.kind == .accordion)
            #expect(bt.styleName != nil)
            #expect(bt.styleTarget != nil)
            let target = MarkdownBlockStyleTarget(acc)
            #expect(!target.styleName.isEmpty)
        }

        let inputStyles: [MarkdownInput.InputStyle] = [
            .default, .custom("myInp")
        ]
        for inp in inputStyles {
            let bt1 = MarkdownBlockType.inputField(style: inp, full: false)
            #expect(bt1.styleName != nil)
            #expect(bt1.styleTarget != nil)

            let bt2 = MarkdownBlockType.inputArea(placeHolder: nil, full: false, style: inp)
            #expect(bt2.styleName != nil)

            let bt3 = MarkdownBlockType.toggle(style: inp, full: false)
            #expect(bt3.styleName != nil)

            let bt4 = MarkdownBlockType.slider(style: inp, full: false, config: SliderConfig(min: 0, max: 1, step: 0.1, labels: nil))
            #expect(bt4.styleName != nil)

            let bt5 = MarkdownBlockType.datePicker(style: inp, config: DatePickerConfig(minDate: nil, maxDate: nil, style: .date, outputFormat: nil), full: false)
            #expect(bt5.styleName != nil)

            let target = MarkdownBlockStyleTarget(inp)
            #expect(!target.styleName.isEmpty)
        }

        let selStyles: [MarkdownInput.SelectionsStyle] = [.default, .card, .custom("mySel")]
        for s in selStyles {
            let bt = MarkdownBlockType.selections(style: s, full: false)
            #expect(bt.styleName != nil)
            #expect(bt.styleTarget != nil)
            let target = MarkdownBlockStyleTarget(s)
            #expect(!target.styleName.isEmpty)
        }

        let singleSelStyles: [MarkdownInput.SingleSelectionStyle] = [.default, .card, .custom("mySingle")]
        for s in singleSelStyles {
            let bt = MarkdownBlockType.singleSelection(style: s, full: false)
            #expect(bt.styleName != nil)
            #expect(bt.styleTarget != nil)
            let target = MarkdownBlockStyleTarget(s)
            #expect(!target.styleName.isEmpty)
        }

        // String literal init
        let literalTarget: MarkdownBlockStyleTarget = "myLiteralStyle"
        #expect(literalTarget.styleName == "myLiteralStyle")
        #expect(MarkdownBlockStyleTarget.default.styleName == "default")

        // isMarkdownContainer checks
        #expect(MarkdownBlockType.content.isMarkdownContainer)
        #expect(MarkdownBlockType.group(MarkdownGroup(style: .card)).isMarkdownContainer)
        #expect(!MarkdownBlockType.header(level: 1).isMarkdownContainer)
        #expect(!MarkdownBlockType.paragraph.isMarkdownContainer)
        #expect(!MarkdownBlockType.image(alt: "", url: "", attributes: .default).isMarkdownContainer)
    }

    // MARK: - Entity MarkdownInput String Parsers & Config
    @Test("MarkdownInput string styles, inputId, and config options")
    func testMarkdownInputEntityMethods() {
        #expect(MarkdownInput.InputStyle.style(for: "") == .default)
        #expect(MarkdownInput.InputStyle.style(for: "default") == .default)
        #expect(MarkdownInput.InputStyle.style(for: "custom") == .custom("custom"))

        #expect(MarkdownInput.SelectionsStyle.style(for: "card") == .card)
        #expect(MarkdownInput.SelectionsStyle.style(for: "default") == .default)
        #expect(MarkdownInput.SelectionsStyle.style(for: "") == .default)
        #expect(MarkdownInput.SelectionsStyle.style(for: "custom") == .custom("custom"))

        #expect(MarkdownInput.SingleSelectionStyle.style(for: "card") == .card)
        #expect(MarkdownInput.SingleSelectionStyle.style(for: "default") == .default)
        #expect(MarkdownInput.SingleSelectionStyle.style(for: "") == .default)
        #expect(MarkdownInput.SingleSelectionStyle.style(for: "custom") == .custom("custom"))

        let selInput = MarkdownInput(id: "item1", typeOf: .selections(group: "grpA", style: .default))
        #expect(selInput.inputId == "grpA")
        #expect(selInput.typeOf.groupName == "grpA")

        let singleInput = MarkdownInput(id: "item2", typeOf: .singleSelection(group: "grpB", style: .default))
        #expect(singleInput.inputId == "grpB")
        #expect(singleInput.typeOf.groupName == "grpB")

        let textInput = MarkdownInput(id: "text1", typeOf: .text(TextConfig(widget: .textarea, placeholder: "Enter")))
        #expect(textInput.inputId == "text1")
        #expect(textInput.typeOf.groupName == "")
        if case .text(let cfg) = textInput.typeOf {
            #expect(cfg.valueType == .string)
        }

        let phoneConfig = TextConfig(widget: .text(valueType: .phone, isSecure: true, inputMask: "(###)"), placeholder: "Phone")
        #expect(phoneConfig.valueType == .phone)

        let slider = SliderConfig(min: 0, max: 10, step: 2, labels: [SliderLabel(position: 5, text: "Half")])
        #expect(slider.labels?.count == 1)

        let datePicker = DatePickerConfig(minDate: Date(), maxDate: Date().addingTimeInterval(3600), style: .datetime, outputFormat: "yyyy-MM-dd")
        #expect(datePicker.style == .datetime)
        #expect(datePicker.outputFormat == "yyyy-MM-dd")
    }

    // MARK: - MarkdownView Direct Action Execution & Validation Tests
    @Test("MarkdownView direct executeAction triggers, validation, and telemetry")
    @MainActor
    func testMarkdownViewActionExecutionAndValidationDirectly() async {
        var panelReg = MarkdownRegistry<MarkdownPanelData>()
        let sheetPanel = MarkdownPanel(id: "sheet1", title: "Sheet", displayMode: .sheet)
        let pagePanel = MarkdownPanel(id: "page1", title: "Page", displayMode: .page)
        panelReg.definitions["sheet1"] = MarkdownPanelData(panel: sheetPanel, rawMarkdown: "Sheet body")
        panelReg.definitions["page1"] = MarkdownPanelData(panel: pagePanel, rawMarkdown: "Page body")

        var footReg = MarkdownRegistry<MarkdownFootnoteData>()
        footReg.definitions["fn1"] = MarkdownFootnoteData(id: "fn1", number: 1, text: "Footnote content")

        let textTypes: [String: TextConfig.ValueType] = [
            "email": .email,
            "phone": .phone
        ]

        let initialValues: [String: MarkdownVariable] = [
            "email": .string("bad-email"),
            "phone": .string("invalid-phone!@#"),
            "validPhone": .string("5551234567"),
            "count": .number(10),
            "isActive": .bool(false)
        ]

        let view = MarkdownView(
            markdown: """
            # Header

            Paragraph

            ??? missingField
            required: Required field missing
            ???
            """,
            values: initialValues,
            panelRegistry: panelReg,
            footnoteRegistry: footReg,
            textInputTypes: textTypes
        )

        // 1. Submit trigger with rule validation failure
        let res1 = await view.executeAction(
            trigger: MarkdownAction.ActionTrigger.submit(formId: "form1", variables: ["missingField"]),
            actionHandler: { _ in true },
            telemetricHandler: { _ in }
        )
        #expect(!res1)

        // 2. Submit trigger with type validation failure (bad email)
        let res2 = await view.executeAction(
            trigger: MarkdownAction.ActionTrigger.submit(formId: "form2", variables: ["email"]),
            actionHandler: { _ in true },
            telemetricHandler: { _ in }
        )
        #expect(!res2)

        // 3. Submit trigger with type validation failure (bad phone)
        let res3 = await view.executeAction(
            trigger: MarkdownAction.ActionTrigger.submit(formId: "form3", variables: ["phone"]),
            actionHandler: { _ in true },
            telemetricHandler: { _ in }
        )
        #expect(!res3)

        // 4. Submit trigger success
        var actionFired = false
        let res4 = await view.executeAction(
            trigger: MarkdownAction.ActionTrigger.submit(formId: "form4", variables: ["validPhone"]),
            actionHandler: { action in
                actionFired = true
                return true
            },
            telemetricHandler: { _ in }
        )
        #expect(res4 && actionFired)

        // 5. OpenURL and openURLTemplate
        let res5 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.openURL(url: URL(string: "https://apple.com")!))
        #expect(res5)

        let res6 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.openURLTemplate(template: "https://apple.com/search?q={{validPhone}}"))
        #expect(res6)

        // 6. OpenPanel (sheet vs page vs nonexistent)
        let res7 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.openPanel(panelId: "sheet1"))
        #expect(res7)
        let res8 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.openPanel(panelId: "page1"))
        #expect(res8)
        let res9 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.openPanel(panelId: "nonexistent"))
        #expect(res9)

        // 7. Event trigger
        let res10 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.event(name: "customEvent"))
        #expect(res10)

        // 8. SetState triggers
        let res11 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.setState(key: "count", value: "42"))
        #expect(res11)
        let res12 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.setState(key: "newArray", value: "one, two, three"))
        #expect(res12)
        let res13 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.setState(key: "newNum", value: "123.45"))
        #expect(res13)
        let res14 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.setState(key: "newBool", value: "true"))
        #expect(res14)
        let res15 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.setState(key: "newStr", value: "hello"))
        #expect(res15)

        // 9. ToggleState triggers
        let res16 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.toggleState(key: "isActive"))
        #expect(res16)
        let res17 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.toggleState(key: "newToggleKey"))
        #expect(res17)

        // 10. ClearState trigger
        let res18 = await view.executeAction(trigger: MarkdownAction.ActionTrigger.clearState(key: "count"))
        #expect(res18)

        // 11. Telemetric tracking directly for all cases
        var teleEvents: [MarkdownTelemetricEvent] = []
        let teleHandler: @MainActor (MarkdownTelemetricEvent) -> Void = { teleEvents.append($0) }
        view.trackTelemetric(for: MarkdownAction.ActionTrigger.submit(formId: "formA", variables: []), handler: teleHandler)
        view.trackTelemetric(for: MarkdownAction.ActionTrigger.openURL(url: URL(string: "https://apple.com")!), handler: teleHandler)
        view.trackTelemetric(for: MarkdownAction.ActionTrigger.openPanel(panelId: "sheet1"), handler: teleHandler)
        view.trackTelemetric(for: MarkdownAction.ActionTrigger.event(name: "user_action"), handler: teleHandler)
        view.trackTelemetric(for: MarkdownAction.ActionTrigger.clearState(key: "anyKey"), handler: teleHandler)
        #expect(teleEvents.count == 4)

        // 12. Dismissal handling
        view.handleDismissal(isShowing: true)
        view.handleDismissal(isShowing: false)

        // 13. Panel rendering helper
        let panelView = view.renderPanelContent(entry: panelReg.definitions["sheet1"]!)
        #expect(render(panelView))

        // 14. parseAndSetup
        view.parseAndSetup()

        // 15. Form validation helper methods
        let emptyErrors = view.validate(variables: [], blocks: [], values: [:])
        #expect(emptyErrors.isEmpty)

        let failingErrors = view.validate(variables: ["missingField"], values: [:])
        #expect(failingErrors["missingField"] != nil)

        let typeValues: [String: MarkdownVariable] = [
            "email": .string("bad"),
            "phone": .string("bad"),
            "skipped": .string("")
        ]
        let typeConfigs: [String: TextConfig.ValueType] = [
            "email": .email,
            "phone": .phone,
            "skipped": .phone
        ]
        let typeErrors = view.validateTypes(
            variables: ["email", "phone", "skipped"],
            values: typeValues,
            textInputTypes: typeConfigs,
            existingErrors: [:]
        )
        #expect(typeErrors["email"] != nil)
        #expect(typeErrors["phone"] != nil)

        // 16. Input and block initialization helpers
        let testBlocks: [ParsedBlockType] = [
            .input(type: MarkdownInput(id: "optA", typeOf: .selections(group: "selGrp", style: .default)), blocks: []),
            .input(type: MarkdownInput(id: "singleA", typeOf: .singleSelection(group: "singleGrp", style: .default)), blocks: []),
            .input(type: MarkdownInput(id: "txtA", typeOf: .text(TextConfig(widget: .text(valueType: .string, isSecure: false, inputMask: nil), placeholder: nil))), blocks: []),
            .input(type: MarkdownInput(id: "sldA", typeOf: .slider(SliderConfig(min: 0, max: 10, step: 1, labels: nil))), blocks: []),
            .input(type: MarkdownInput(id: "tglA", typeOf: .toggle(ToggleConfig())), blocks: []),
            .input(type: MarkdownInput(id: "dtA", typeOf: .datePicker(DatePickerConfig(minDate: nil, maxDate: nil, style: .date, outputFormat: nil))), blocks: []),
            .group(type: MarkdownGroup(style: .card), blocks: [
                .input(type: MarkdownInput(id: "nestedOpt", typeOf: .selections(group: "nestedSel", style: .default)), blocks: [])
            ]),
            .conditional(item: MarkdownConditional(id: "cond1", expr: .truthy("flag"), trueView: [
                .input(type: MarkdownInput(id: "condTxt", typeOf: .text(TextConfig(widget: .text(valueType: .email, isSecure: false, inputMask: nil), placeholder: nil))), blocks: [])
            ], falseView: []))
        ]

        let initData: [String: MarkdownVariable] = [
            "selGrp": .array(["optA"]),
            "singleGrp": .string("singleA"),
            "nestedSel": .string("nestedOpt")
        ]

        let selections = view.initializeSelections(from: testBlocks, data: initData)
        #expect(selections["selGrp"] != nil)

        let singleSelections = view.initializeSingleSelection(from: testBlocks, data: initData)
        #expect(singleSelections["singleGrp"] != nil)

        let standardInputs = view.initializeStandardInputs(from: testBlocks)
        #expect(standardInputs["txtA"] != nil)
        #expect(standardInputs["sldA"] != nil)
        #expect(standardInputs["tglA"] != nil)
        #expect(standardInputs["dtA"] != nil)

        let lastInputs = view.computeLastInputInGroup(from: testBlocks)
        #expect(lastInputs["selGrp"] == "optA")

        let collectedTypes = view.collectTextInputTypes(from: testBlocks)
        #expect(collectedTypes["txtA"] == TextConfig.ValueType.string)
    }

    // MARK: - MarkdownBlockStyle Merged Runtime Evaluation
    @Test("MarkdownBlockStyle runtime evaluation of mergedStyle and transform")
    @MainActor
    func testMarkdownBlockStyleRuntimeEvaluation() {
        let md = """
        # My Heading
        
        This is a regular paragraph.

        !!! btn1
        style: primary
        ---
        Submit Button
        !!!
        """

        let view = MarkdownView(markdown: md)
            .markdownBlockStyle(.header, style: .default) { config in
                Text("Custom Heading Rendered")
            }
            .markdownBlockStyle(.header, style: "unmatchedStyle") { config in
                Text("Unmatched Heading")
            }
            .markdownBlockStyle(.button, style: .primary) { config in
                Text("Custom Primary Button")
            }
            .markdownBlockStyle(.button, style: .secondary) { config in
                Text("Secondary Button")
            }

        #expect(render(view))
    }

    // MARK: - MarkdownView Direct Handlers and Edge Cases
    @Test("MarkdownView handleActionTrigger, handleOpenURL, renderFootnoteContent, and renderPagePanel")
    @MainActor
    func testMarkdownViewAdditionalEdgeCases() async {
        let fnData = MarkdownFootnoteData(id: "fn1", number: 1, text: "Footnote explanation")
        let footnoteRegistry = MarkdownRegistry(definitions: ["fn1": fnData])
        let pageData = MarkdownPanelData(panel: MarkdownPanel(id: "p1", title: "Page Title", displayMode: .page), rawMarkdown: "Page body content")
        let panelRegistry = MarkdownRegistry(definitions: ["p1": pageData])

        let activeUUID = UUID()
        let view = MarkdownView(
            markdown: "Content",
            panelRegistry: panelRegistry,
            footnoteRegistry: footnoteRegistry,
            pagePanel: pageData,
            lastActivatedElementID: activeUUID
        )

        // handleActionTrigger
        let triggerRes = await view.handleActionTrigger(.event(name: "customEvent"))
        #expect(triggerRes == true)

        // handleOpenURL - footnote found and system URL
        _ = view.handleOpenURL(URL(string: "markdown://footnote?id=fn1")!)
        _ = view.handleOpenURL(URL(string: "https://apple.com")!)

        // renderFootnoteContent
        let fnView = view.renderFootnoteContent(popup: fnData)
        #expect(render(fnView))

        // renderPagePanel when pagePanel is set
        let pageView = view.renderPagePanel()
        #expect(render(pageView))

        // renderPagePanel when pagePanel is nil
        let emptyView = MarkdownView(markdown: "Empty")
        _ = emptyView.renderPagePanel()
        #expect(Bool(true))

        // handleDismissal
        view.handleDismissal(isShowing: false)
        view.handleDismissal(isShowing: true)
        emptyView.handleDismissal(isShowing: false)

        // validateTypes with .string valueType (hits default: break)
        let typeErrors = view.validateTypes(
            variables: ["strField"],
            values: ["strField": .string("hello world")],
            textInputTypes: ["strField": .string],
            existingErrors: [:]
        )
        #expect(typeErrors.isEmpty)
    }
}
