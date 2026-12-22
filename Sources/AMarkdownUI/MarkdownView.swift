//
//  MarkdownView.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//
import SwiftUI

public struct MarkdownView: View {
    public let markdown: String
    @State var blocks: [ParsedBlockType] = []
    @State private var panelRegistry = MarkdownRegistry<MarkdownPanelData>()
    @State private var footnoteRegistry = MarkdownRegistry<MarkdownFootnoteData>()
    @State private var activeFootnote: MarkdownFootnoteData? = nil
    @State private var sheetPanel: MarkdownPanelData? = nil
    @State private var pagePanel: MarkdownPanelData? = nil
    @State private var showPage: Bool = false
    @State private var activeNativeAlert: MarkdownPanelData? = nil
    @State private var activeNativeActionSheet: MarkdownPanelData? = nil
    @State private var activeRichDialog: MarkdownPanelData? = nil
    @State private var lastActivatedElementID: UUID? = nil
    @State private var focusRestore = MarkdownFocusRestore()
    private var externalValues: Binding<[String: MarkdownVariable]>?
    @State private var internalValues: [String: MarkdownVariable] = [:]
    @Environment(\.markdownHostValuesBinding) private var envValues

    private var effectiveValues: Binding<[String: MarkdownVariable]> {
        if let external = externalValues {
            return external
        }
        if let env = envValues {
            return env
        }
        return $internalValues
    }

    private var values: [String: MarkdownVariable] {
        get { effectiveValues.wrappedValue }
        nonmutating set { effectiveValues.wrappedValue = newValue }
    }

    private var arrayValuesSignature: [String: MarkdownVariable] {
        values.filter { _, v in
            if case .array = v { return true }
            return false
        }
    }
    @State private var lastParsedArraySignature: [String: MarkdownVariable]? = nil
    @State private var inputErrors: [String: String] = [:]
    @State private var lastInputInGroup: [String: String] = [:]
    @State private var textInputTypes: [String: TextConfig.ValueType] = [:]
    @State private var parsedRules: [String: [MarkdownValidationRule]] = [:]
    // Internal-only hook: notified whenever any trigger fires from within this instance,
    // regardless of trigger type. Used by `RichAlertOverlay` to detect "a button was tapped
    // inside this dialog" so it can dismiss itself — the nested MarkdownView it hosts is
    let onAnyTriggerFired: (@MainActor (MarkdownAction.ActionTrigger) -> Void)?
    @Environment(\.markdownAction) private var parentAction
    @Environment(\.openURL) private var openURL
    @Environment(\.markdownBlockStyle) private var blockStyle
    @Environment(\.markdownTelemetricEventHandler) private var telemetricHandler
    @Environment(\.markdownActionEventHandler) private var actionHandler
    @Environment(\.markdownActionEventHandlerWithState) private var actionHandlerWithState
    @Environment(\.colorScheme) private var colorScheme

    public init(markdown: String, values: Binding<[String: MarkdownVariable]>? = nil) {
        self.markdown = markdown
        self.externalValues = values
        self.onAnyTriggerFired = nil
    }

    init(document: MarkdownParsedDocument) {
        self.markdown = ""
        self.externalValues = nil
        self.onAnyTriggerFired = nil
        self._blocks = State(initialValue: document.blocks)
        self._panelRegistry = State(initialValue: document.panelRegistry)
        self._footnoteRegistry = State(initialValue: document.footnoteRegistry)
        self._internalValues = State(initialValue: document.parsedVariables)
        self._parsedRules = State(initialValue: document.parsedRules)
    }

    init(
        markdown: String = "",
        values: [String: MarkdownVariable] = [:],
        panelRegistry: MarkdownRegistry<MarkdownPanelData> = MarkdownRegistry(),
        footnoteRegistry: MarkdownRegistry<MarkdownFootnoteData> = MarkdownRegistry(),
        textInputTypes: [String: TextConfig.ValueType] = [:],
        pagePanel: MarkdownPanelData? = nil,
        sheetPanel: MarkdownPanelData? = nil,
        lastActivatedElementID: UUID? = nil,
        onAnyTriggerFired: (@MainActor (MarkdownAction.ActionTrigger) -> Void)? = nil
    ) {
        self.markdown = markdown
        self.externalValues = nil
        self._internalValues = State(initialValue: values)
        self._panelRegistry = State(initialValue: panelRegistry)
        self._footnoteRegistry = State(initialValue: footnoteRegistry)
        self._textInputTypes = State(initialValue: textInputTypes)
        self._pagePanel = State(initialValue: pagePanel)
        self._sheetPanel = State(initialValue: sheetPanel)
        self._lastActivatedElementID = State(initialValue: lastActivatedElementID)
        self.onAnyTriggerFired = onAnyTriggerFired
    }

    public var body: some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                MarkdownBlockView(block: blocks)
                    // Strict modal gating: while a rich alert/action-sheet overlay is active,
                    // the underlying document content cannot be tapped or focused. The overlay
                    // itself is attached separately below, so it is unaffected by this.
                    .disabled(activeRichDialog != nil)
                    .textSelection(.enabled)
            ),
            type: .content,
        )
        blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
            .textSelection(.enabled)
            .environment(\.markdownIsDarkBackground, colorScheme == .dark)
            .onAppear {
                parseAndSetup(markdownSource: markdown)
            }
            .onChange(of: markdown) { newMarkdown in
                parseAndSetup(markdownSource: newMarkdown)
            }
            .onChange(of: arrayValuesSignature) { newSig in
                if newSig != lastParsedArraySignature {
                    lastParsedArraySignature = newSig
                    parseAndSetup(markdownSource: markdown)
                }
            }
        .environment(\.markdownAction) { trigger in
            await handleActionTrigger(trigger)
        }
        .environment(\.openURL, OpenURLAction { url in
            handleOpenURL(url)
        })
        .sheet(item: $activeFootnote) { popup in
            renderFootnoteContent(popup: popup)
        }
        .sheet(item: $sheetPanel) { entry in
            renderPanelContent(entry: entry)
        }
        .navigationDestination(isPresented: $showPage) {
            renderPagePanel()
        }
        .alert(
            activeNativeAlert?.panel.title ?? "",
            isPresented: Binding(
                get: { activeNativeAlert != nil },
                set: { if !$0 { activeNativeAlert = nil } }
            ),
            presenting: activeNativeAlert
        ) { entry in
            alertButtons(for: entry)
        } message: { entry in
            let messageText = entry.plainTextMessage
            if !messageText.isEmpty {
                Text(messageText)
            }
        }
        .confirmationDialog(
            activeNativeActionSheet?.panel.title ?? "",
            isPresented: Binding(
                get: { activeNativeActionSheet != nil },
                set: { if !$0 { activeNativeActionSheet = nil } }
            ),
            titleVisibility: (activeNativeActionSheet?.panel.title?.isEmpty == false) ? .visible : .automatic,
            presenting: activeNativeActionSheet
        ) { entry in
            alertButtons(for: entry)
        } message: { entry in
            if !entry.plainTextMessage.isEmpty {
                Text(entry.plainTextMessage)
            }
        }
        // `.fullScreenCover` (not `.overlay`) — this MarkdownView may itself be embedded inside
        // a ScrollView with content taller than one screen; `.overlay` would propose that full
        // content height to the dialog, centering it far outside the visible viewport. A cover
        // presentation is unaffected by the presenting view's size/scroll position, and — as a
        // bonus — has no built-in dismiss gesture, reinforcing the strict-modal requirement.
        #if os(macOS)
        .sheet(item: $activeRichDialog) { entry in
            RichAlertOverlay(
                entry: entry,
                onAnyButtonTapped: { activeRichDialog = nil },
                onDismissViaEscape: { dismissRichDialogViaEscape(entry: entry) }
            )
        }
        #else
        .fullScreenCover(item: $activeRichDialog) { entry in
            RichAlertOverlay(
                entry: entry,
                onAnyButtonTapped: { activeRichDialog = nil },
                onDismissViaEscape: { dismissRichDialogViaEscape(entry: entry) }
            )
        }
        #endif
        .onChange(of: sheetPanel != nil) { isShowing in
            handleDismissal(isShowing: isShowing)
        }
        .onChange(of: showPage) { isShowing in
            handleDismissal(isShowing: isShowing)
        }
        .onChange(of: activeRichDialog != nil) { isShowing in
            handleDismissal(isShowing: isShowing)
        }
        .environment(\.markdownBlockActivation) { id in lastActivatedElementID = id }
        .environment(\.markdownFocusRestore, focusRestore)
        .environment(\.markdownValueById, effectiveValues)
        .environment(\.markdownVariableState, values)
        .environment(\.markdownInputErrors, $inputErrors)
        .environment(\.markdownLastInputInGroup, lastInputInGroup)
        .environment(\.markdownPanelRegistry, panelRegistry)
    }

    @ViewBuilder
    func alertButtons(for entry: MarkdownPanelData) -> some View {
        ForEach(entry.actions, id: \.action.id) { button in
            Button(button.label, role: button.action.style.swiftUIRole) {
                for trigger in button.action.triggers {
                    Task { await executeAction(trigger: trigger) }
                }
            }
        }
    }

    // Escape-key fallback for the strictly-modal rich dialog: fires the ghost/secondary
    // (cancel-role) action if one exists, then dismisses; otherwise consumes and does nothing,
    // since the dialog cannot be dismissed without an explicit choice.
    func dismissRichDialogViaEscape(entry: MarkdownPanelData) {
        MarkdownPresentationCoordinator.dismissRichDialogViaEscape(
            entry: entry,
            executeAction: { trigger in await executeAction(trigger: trigger) },
            onDismiss: { activeRichDialog = nil }
        )
    }

    @discardableResult
    func parseAndSetup(markdownSource: String? = nil) -> [ParsedBlockType] {
        let parser = MarkdownSAXParser(markdown: markdownSource ?? markdown)
        for (key, variable) in values {
            parser.parsedVariables[key] = variable
            switch variable {
            case .object:
                let flattened = variable.flatten(prefix: key)
                for (fullKey, v) in flattened where fullKey != key {
                    parser.parsedVariables[fullKey] = v
                }
                parser.parsedRecords[key] = [variable.flatten()]
            case .array(let items):
                var records: [[String: MarkdownVariable]] = []
                for item in items {
                    if case .object = item {
                        records.append(item.flatten())
                    } else {
                        records.append(["": item, "value": item])
                    }
                }
                parser.parsedRecords[key] = records
            default:
                break
            }
        }
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        self.blocks = accumulator.UIBlocks
        self.parsedRules = parser.parsedRules
        var pRegistry = MarkdownRegistry<MarkdownPanelData>()
        var fRegistry = MarkdownRegistry<MarkdownFootnoteData>()
        for block in accumulator.UIBlocks {
            if case .panel(let type, let rawMarkdown) = block {
                pRegistry.definitions[type.id] = makePanelData(panel: type, rawMarkdown: rawMarkdown)
            } else if case .footnoteDefinition(let defId, let number, let text) = block {
                fRegistry.definitions[defId] = MarkdownFootnoteData(id: defId, number: number, text: text)
            }
        }
        self.panelRegistry = pRegistry
        self.footnoteRegistry = fRegistry
        let parsedData = accumulator.parsedVariables
        let initialSingle = MarkdownFormValidator.initializeSingleSelection(from: accumulator.UIBlocks, data: parsedData)
        let initialMulti = MarkdownFormValidator.initializeSelections(from: accumulator.UIBlocks, data: parsedData)
        var newValues = initialSingle.merging(initialMulti) { existing, _ in existing }
        newValues = newValues.merging(parsedData) { existing, _ in existing }
        let initialStandard = MarkdownFormValidator.initializeStandardInputs(from: accumulator.UIBlocks)
        newValues = initialStandard.merging(newValues) { _, existing in existing }
        let currentValues = self.values
        newValues = newValues.merging(currentValues) { _, existing in existing }
        if self.values != newValues {
            self.values = newValues
        }
        self.lastParsedArraySignature = self.arrayValuesSignature
        self.lastInputInGroup = MarkdownFormValidator.computeLastInputInGroup(from: accumulator.UIBlocks)
        self.textInputTypes = MarkdownFormValidator.collectTextInputTypes(from: accumulator.UIBlocks)
        return accumulator.UIBlocks
    }

    // MARK: - Alert / Action Sheet Classification

    // Builds the registry entry for a `>>>` panel. For `.alert`/`.actionSheet` panels, the raw
    // body is parsed once up front (independent of the deferred render-time nested MarkdownView
    // parse) purely to classify it as native-presentable or requiring the rich fallback overlay.
    func makePanelData(panel: MarkdownPanel, rawMarkdown: String) -> MarkdownPanelData {
        MarkdownPresentationCoordinator.makePanelData(panel: panel, rawMarkdown: rawMarkdown)
    }

    func plainText(from blocks: [ParsedBlockType]) -> String {
        MarkdownPresentationCoordinator.plainText(from: blocks)
    }

    func renderPanelContent(entry: MarkdownPanelData) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(MarkdownView(markdown: entry.rawMarkdown)),
            type: .panel(entry.panel)
        )
        return blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
    }

    func handleDismissal(isShowing: Bool) {
        guard !isShowing, let target = lastActivatedElementID else { return }
        focusRestore = MarkdownFocusRestore(count: focusRestore.count + 1, target: target)
    }

    func handleActionTrigger(_ trigger: MarkdownAction.ActionTrigger) async -> Bool {
        let handled = await executeAction(trigger: trigger)
        if !handled, let parentAction {
            return await parentAction(trigger)
        }
        return handled
    }

    @discardableResult
    func handleOpenURL(_ url: URL) -> OpenURLAction.Result {
        let result = handle(url: url)
        switch result {
        case .systemAction:
            return .systemAction
        case .footer(let footnotePopupData):
            activeFootnote = footnotePopupData
            return .handled
        case .actionTrigger(let trigger):
            Task { @MainActor in
                await executeAction(trigger: trigger)
            }
            return .handled
        case .actionTriggers(let triggers):
            Task { @MainActor in
                // Execute state mutations (setState, toggleState, etc.) before submit/event triggers
                // so that the dispatched action event snapshot receives the updated state!
                let stateTriggers = triggers.filter {
                    switch $0 {
                    case .setState, .toggleState, .clearState, .insertItem, .removeItem: return true
                    default: return false
                    }
                }
                let dispatchTriggers = triggers.filter {
                    switch $0 {
                    case .setState, .toggleState, .clearState, .insertItem, .removeItem: return false
                    default: return true
                    }
                }
                for trigger in stateTriggers {
                    _ = await executeAction(trigger: trigger)
                }
                for trigger in dispatchTriggers {
                    let handled = await executeAction(trigger: trigger)
                    if !handled { break }
                }
            }
            return .handled
        }
    }

    func renderFootnoteContent(popup: MarkdownFootnoteData) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                blockStyle.render(
                    MarkdownBlockConfiguration(
                        content: AnyView(Text(popup.text)),
                        type: .paragraph,
                    ),
                    fallback: MarkdownBlockStyleKey.defaultValue
                )
            ),
            type: .footnote(title: popup.id),
        )
        return blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
    }

    @ViewBuilder
    func renderPagePanel() -> some View {
        if let entry = pagePanel {
            renderPanelContent(entry: entry)
        }
    }

    @discardableResult
    func executeAction(
        trigger: MarkdownAction.ActionTrigger,
        actionHandler: (@MainActor (MarkdownActionEvent) async -> Bool)? = nil,
        telemetricHandler: (@MainActor (MarkdownTelemetricEvent) -> Void)? = nil
    ) async -> Bool {
        let effectiveActionHandler = actionHandler ?? self.actionHandler
        let effectiveTeleHandler = telemetricHandler ?? self.telemetricHandler

        if panelRegistry.definitions.isEmpty && blocks.isEmpty {
            parseAndSetup()
        }
        // Build setData upfront so submit and event handlers get write-back capability.
        let valuesBinding = effectiveValues
        let setData: MarkdownSetData = { key, inputData in
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.25)) {
                    for (flatKey, flatVal) in inputData.flatten(prefix: key) {
                        valuesBinding.wrappedValue[flatKey] = flatVal
                    }
                }
            }
        }
        if case .submit(_, let variables) = trigger {
            var errors = validate(variables: variables, values: values)
            // RFC §7.2: Exclude inputs in inactive conditional branches from built-in email/phone type validation
            let validationBlocks: [ParsedBlockType]
            if !self.blocks.isEmpty {
                validationBlocks = self.blocks
            } else {
                let parser = MarkdownSAXParser(markdown: markdown)
                let acc = MarkdownUIAccumulator()
                parser.delegate = acc
                parser.parse()
                validationBlocks = acc.UIBlocks
            }
            let allInputs = MarkdownFormValidator.collectInputs(from: validationBlocks)
            let activeInputs = MarkdownFormValidator.collectActiveInputs(from: validationBlocks, values: values)
            let activeIds = Set(activeInputs.flatMap { [$0.id, $0.inputId] })
            let inactiveIds = Set(allInputs.flatMap { [$0.id, $0.inputId] }).subtracting(activeIds)
            var activeTextInputTypes = textInputTypes.filter { !inactiveIds.contains($0.key) }
            for inp in activeInputs {
                if case .text(let cfg) = inp.typeOf {
                    activeTextInputTypes[inp.id] = cfg.valueType
                }
            }
            let typeErrors = validateTypes(variables: variables, values: values,
                                           textInputTypes: activeTextInputTypes, existingErrors: errors)
            errors.merge(typeErrors) { existing, _ in existing }
            if !errors.isEmpty {
                inputErrors = errors
                return false
            }
            inputErrors = [:]
        }
        trackTelemetric(for: trigger, handler: effectiveTeleHandler)
        onAnyTriggerFired?(trigger)
        switch trigger {
        case .submit(let id, _):
            if let withStateHandler = actionHandlerWithState ?? effectiveActionHandler.map({ h in
                { event, _ in await h(event) }
            }) {
                return await withStateHandler(.submit(id: id, values), setData)
            }
        case .openURL(let url):
            openURL(url)
        case .openURLTemplate(let template):
            let resolved = template.resolvingInterpolations(state: values)
            if let url = URL(string: resolved) { openURL(url) }
        case .openPanel(let panelId):
            if let entry = panelRegistry.definition(for: panelId) {
                switch entry.panel.displayMode {
                case .page:
                    pagePanel = entry
                    showPage = true
                case .sheet:
                    sheetPanel = entry
                case .alert:
                    if entry.requiresRichPresentation {
                        activeRichDialog = entry
                    } else {
                        activeNativeAlert = entry
                    }
                case .actionSheet:
                    if entry.requiresRichPresentation {
                        activeRichDialog = entry
                    } else {
                        activeNativeActionSheet = entry
                    }
                }
            } else if let parentAction {
                return await parentAction(trigger)
            }
        case .event(let name):
            // Prefer the setData-aware handler; fall back to the simple handler.
            // `setData` is captured from the closure built at the top of this function.

            if let withStateHandler = actionHandlerWithState ?? effectiveActionHandler.map({ h in
                { event, _ in await h(event) }
            }) {
                return await withStateHandler(.event(name: name, values), setData)
            }
        case .setState(let key, let value):
            func assignSingle(_ k: String, _ v: String) {
                var cleanV = v.trimmingCharacters(in: .whitespaces)
                if (cleanV.hasPrefix("\"") && cleanV.hasSuffix("\"") && cleanV.count >= 2) ||
                   (cleanV.hasPrefix("'") && cleanV.hasSuffix("'") && cleanV.count >= 2) {
                    cleanV = String(cleanV.dropFirst().dropLast())
                }
                if cleanV.contains("{{") {
                    cleanV = cleanV.resolvingInterpolations(state: values)
                }
                if MarkdownArrayActionEngine.updatePath(key: k, value: cleanV, toggle: false, state: &values) {
                    return
                }
                if MarkdownArithmeticEvaluator.hasArithmeticOperators(cleanV),
                   let evalResult = MarkdownArithmeticEvaluator.evaluate(cleanV, state: values) {
                    values[k] = .number(evalResult)
                } else if values[k] != nil {
                    values[k]?.assign(cleanV)
                } else {
                    let arrayOfValues = cleanV.split(separator: ",").map {
                        $0.trimmingCharacters(in: .whitespaces)
                    }
                    if arrayOfValues.count > 1 {
                        values[k] = .array(arrayOfValues.map { .string($0) })
                    } else if let double = Double(cleanV) {
                        values[k] = .number(double)
                    } else if let bool = Bool(cleanV) {
                        values[k] = .bool(bool)
                    } else {
                        values[k] = .string(cleanV)
                    }
                }
            }

            let full = "\(key)=\(value)"
            if full.contains(",") && value.contains("=") {
                let pairs = full.split(separator: ",")
                for pair in pairs {
                    let parts = pair.split(separator: "=", maxSplits: 1)
                    if parts.count == 2 {
                        let k = String(parts[0]).trimmingCharacters(in: .whitespaces)
                        let v = String(parts[1]).trimmingCharacters(in: .whitespaces)
                        assignSingle(k, v)
                    }
                }
            } else {
                assignSingle(key, value)
            }
            let lowerK = key.lowercased()
            if lowerK == "submit" || lowerK == "continue" || lowerK == "next" || lowerK == "step" || lowerK == "submitted" {
                if let withStateHandler = actionHandlerWithState ?? effectiveActionHandler.map({ h in
                    { event, _ in await h(event) }
                }) {
                    _ = await withStateHandler(.event(name: "\(key)=\(value)", values), setData)
                }
            }
        case .toggleState(let key):
            withAnimation(.easeInOut(duration: 0.2)) {
                if MarkdownArrayActionEngine.updatePath(key: key, value: nil, toggle: true, state: &values) {
                    return
                }
                if values[key] != nil {
                    values[key]?.toggle()
                } else {
                    values[key] = .number(1)
                }
            }
        case .clearState(let key):
            values.removeValue(forKey: key)
        case .insertItem(let arrayKey, let payload):
            withAnimation(.easeInOut(duration: 0.2)) {
                MarkdownArrayActionEngine.insertItem(into: arrayKey, payload: payload, state: &values)
            }
        case .removeItem(let arrayKey, let match):
            withAnimation(.easeInOut(duration: 0.2)) {
                MarkdownArrayActionEngine.removeItem(from: arrayKey, match: match, state: &values)
            }
        }
        return true
    }

    func initializeSelections(from blocks: [ParsedBlockType], data: [String: MarkdownVariable]) -> [String: MarkdownVariable] {
        MarkdownFormValidator.initializeSelections(from: blocks, data: data)
    }

    func initializeSingleSelection(from blocks: [ParsedBlockType], data: [String: MarkdownVariable]) -> [String: MarkdownVariable] {
        MarkdownFormValidator.initializeSingleSelection(from: blocks, data: data)
    }

    func initializeStandardInputs(from blocks: [ParsedBlockType]) -> [String: MarkdownVariable] {
        MarkdownFormValidator.initializeStandardInputs(from: blocks)
    }

    func handle(url: URL) -> URLHandlingResult {
        MarkdownURLRouter.handle(url: url, footnoteRegistry: footnoteRegistry)
    }

    func trackTelemetric(
        for action: MarkdownAction.ActionTrigger,
        handler: (@MainActor (MarkdownTelemetricEvent) -> Void)? = nil
    ) {
        let activeHandler = handler ?? telemetricHandler
        guard let activeHandler else { return }
        switch action {
        case .submit(let formId, _):
            activeHandler(.actionTriggered(action: .submit(formId: formId)))
        case .openURL(let url):
            activeHandler(.actionTriggered(action: .openURL(url: url)))
        case .openPanel(let panelId):
            activeHandler(.actionTriggered(action: .openPanel(panelId: panelId)))
        case .event(let name):
            activeHandler(.actionTriggered(action: .event(name: name)))
        case .setState, .toggleState, .clearState, .openURLTemplate, .insertItem, .removeItem:
            break
        }
    }

    // MARK: - Form Validation

    func collectInputs(from blocks: [ParsedBlockType]) -> [MarkdownInput] {
        MarkdownFormValidator.collectInputs(from: blocks)
    }

    func computeLastInputInGroup(from blocks: [ParsedBlockType]) -> [String: String] {
        MarkdownFormValidator.computeLastInputInGroup(from: blocks)
    }

    func validate(
        variables: [String],
        blocks: [ParsedBlockType]? = nil,
        values: [String: MarkdownVariable],
        documentRules: [String: [MarkdownValidationRule]]? = nil
    ) -> [String: String] {
        MarkdownFormValidator.validate(
            variables: variables,
            blocks: blocks ?? (self.blocks.isEmpty ? nil : self.blocks),
            values: values,
            documentRules: documentRules ?? parsedRules,
            fallbackMarkdown: markdown
        )
    }

    func validateTypes(
        variables: [String],
        values: [String: MarkdownVariable],
        textInputTypes: [String: TextConfig.ValueType],
        existingErrors: [String: String]
    ) -> [String: String] {
        MarkdownFormValidator.validateTypes(
            variables: variables,
            values: values,
            textInputTypes: textInputTypes,
            existingErrors: existingErrors
        )
    }

    func collectTextInputTypes(from blocks: [ParsedBlockType]) -> [String: TextConfig.ValueType] {
        MarkdownFormValidator.collectTextInputTypes(from: blocks)
    }
}

#if DEBUG && !SWIFT_PACKAGE
#Preview {
    ScrollView {
        MarkdownView(markdown: """
        ??? siPhone
        type: phone
        label: Phone Number
        format: (###) ###-####
        placeholder: (555) 000-0000
        required: Phone number is required.
        ???

        ??? dob
        typeOf: text
        type: date
        label: Date of Birth
        format: ####-##-##
        placeholder: YYYY-MM-DD
        required: DOB is required.
        rule: !matches("^((?!0000)[0-9]{4}((0[13578]|1[02])(0[1-9]|[12][0-9]|3[01])|(0[469]|11)(0[1-9]|[12][0-9]|30)|02(0[1-9]|1[0-9]|2[0-8]))|([0-9]{2}(0[48]|[2468][048]|[13579][26])|(0[48]|[2468][048]|[13579][26])00)0229)$") -> "Please enter a valid calendar date."
        rule: dob >= todayNumeric -> "Date of birth cannot be in the future."
        ---
        Format: YYYY-MM-DD
        ???

        !!! submitBtn
        trigger: submit: dobForm
        variables: dob, siPhone
        style: primary
        full: true
        ---
        Continue
        !!!

        @todayNumeric(20260905)

        """)
        .markdownPadding()
    }
}
#endif
