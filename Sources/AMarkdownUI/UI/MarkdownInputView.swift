//
//  MarkdownInputView.swift
//  MarkdownUI
//
import SwiftUI

// MARK: - Input View (checkboxes and radio buttons)
struct MarkdownInputView<Label: View>: View {
    let input: MarkdownInput
    private let label: Label

    public init(
        input: MarkdownInput,
        @ViewBuilder label: () -> Label,
    ) {
        self.input = input
        self.label = label()
    }

    @Environment(\.markdownValueById) private var values
    @Environment(\.markdownTelemetricEventHandler) private var telemetricHandler
    @Environment(\.markdownInputErrors) private var inputErrors
    @Environment(\.markdownLastInputInGroup) private var lastInputInGroup
    @Environment(\.markdownIsDarkBackground) private var isDarkBackground
    @Environment(\.markdownCustomInputStyles) private var customInputStyles
    @State var error: String? = nil
    @State var isSelected: Bool = false

    // MARK: - Binding projection

    private var defaultVariable: MarkdownVariable {
        switch input.typeOf {
        case .slider(let c):       return .number(c.defaultValue ?? c.min)
        case .toggle(let c):       return .bool(c.defaultValue ?? false)
        case .datePicker(let c):   return c.outputFormat != nil ? .string("") : .date(Date())
        case .segmented(let c):    return .string(c.defaultValue ?? c.options.first ?? "")
        case .progress(let c):     return .number(c.value)
        default:                   return .string("")
        }
    }
    
    private var fieldBinding: Binding<MarkdownVariable> {
        Binding(
            get: {
                if input.id.contains("[") && input.id.contains("]"),
                   let resolved = MarkdownArrayActionEngine.resolvePath(key: input.id, state: self.values.wrappedValue) {
                    return resolved
                }
                return self.values.wrappedValue[self.input.id] ?? self.defaultVariable
            },
            set: {
                if input.id.contains("[") && input.id.contains("]") {
                    _ = MarkdownArrayActionEngine.updatePath(key: input.id, value: $0.stringValue, toggle: false, state: &self.values.wrappedValue)
                    self.inputErrors.wrappedValue[self.input.id] = nil
                    self.error = nil
                    return
                }
                self.values.wrappedValue[self.input.id] = $0
                self.inputErrors.wrappedValue[self.input.id] = nil
                self.error = nil
            }
        )
    }

    private var stringValueBinding: Binding<String> {
        Binding(
            get: {
                if input.id.contains("[") && input.id.contains("]"),
                   let resolved = MarkdownArrayActionEngine.resolvePath(key: input.id, state: self.values.wrappedValue) {
                    return resolved.stringValue
                }
                return self.values.wrappedValue[self.input.id]?.stringValue ?? ""
            },
            set: {
                if input.id.contains("[") && input.id.contains("]") {
                    _ = MarkdownArrayActionEngine.updatePath(key: input.id, value: $0, toggle: false, state: &self.values.wrappedValue)
                    self.inputErrors.wrappedValue[self.input.id] = nil
                    self.error = nil
                    return
                }
                self.values.wrappedValue[self.input.id] = .string($0)
                self.inputErrors.wrappedValue[self.input.id] = nil
                self.error = nil
            }
        )
    }

    func updateFieldBinding(with variable: MarkdownVariable) {
        fieldBinding.wrappedValue = variable
    }

    private var typeOfName: String {
        switch input.typeOf {
        case .selections: return "selections"
        case .singleSelection: return "singleselection"
        case .text(let c):
            if case .textarea = c.widget { return "textarea" }
            return "text"
        case .slider: return "slider"
        case .toggle: return "toggle"
        case .datePicker: return "datepicker"
        case .segmented: return "segmented"
        case .progress: return "progress"
        case .searchablePicker: return "searchablepicker"
        }
    }

    @ViewBuilder
    var body: some View {
        if let customView = resolveCustomInput() {
            customView
                .environment(\.markdownInputLabel, input.label)
                .environment(\.markdownInputError, error)
                .onChange(of: inputErrors.wrappedValue[input.inputId]) { value in
                    error = value
                }
        } else {
            contentView(for: input)
                .environment(\.markdownInputLabel, input.label)
                .environment(\.markdownInputError, error)
                .onChange(of: inputErrors.wrappedValue[input.inputId]) { value in
                    error = value
                }
        }
    }

    private func resolveCustomInput() -> AnyView? {
        guard case .custom(let name, let attrs) = input.style else {
            return nil
        }
        let styleId = MarkdownStyleIdentifier(name)
        guard let resolver = customInputStyles[styleId.rawValue] ?? customInputStyles[styleId.name] else {
            return nil
        }

        let currentError = error ?? inputErrors.wrappedValue[input.inputId]
        let config = MarkdownInputConfiguration(
            id: input.id,
            typeOf: typeOfName,
            style: styleId,
            label: input.label,
            attributes: attrs.isEmpty ? input.attributes : attrs,
            notes: (label is EmptyView) ? nil : AnyView(label),
            body: input.body,
            isDisabled: input.isDisabled,
            errorMessage: currentError,
            value: stringValueBinding
        )

        return resolver(config)
    }

    func handleSelectionTap(
        values: Binding<[String: MarkdownVariable]>,
        inputErrors: Binding<[String: String]>,
        telemetricHandler: ((MarkdownTelemetricEvent) -> Void)? = nil
    ) {
        if case .selections(let groupName, _) = input.typeOf {
            inputErrors.wrappedValue[groupName] = nil
            guard !input.isEffectivelyDisabled(state: values.wrappedValue) else { return }
            var setValue = values.wrappedValue[groupName] ?? .array([])
            if setValue.contains(input.id), setValue.remove(input.id) != nil {
                values.wrappedValue[groupName] = setValue
                telemetricHandler?(.inputChanged(id: input.id, type: input.typeOf, change: .deselected))
            } else {
                setValue.insert(input.id)
                values.wrappedValue[groupName] = setValue
                telemetricHandler?(.inputChanged(id: input.id, type: input.typeOf, change: .selected))
            }
        }
    }

    func handleSingleSelectionTap(
        values: Binding<[String: MarkdownVariable]>,
        inputErrors: Binding<[String: String]>,
        telemetricHandler: ((MarkdownTelemetricEvent) -> Void)? = nil
    ) {
        if case .singleSelection(let groupName, _) = input.typeOf {
            inputErrors.wrappedValue[groupName] = nil
            guard !input.isEffectivelyDisabled(state: values.wrappedValue),
                  values.wrappedValue[groupName] != .string(input.id) else { return }
            values.wrappedValue[groupName] = .string(input.id)
            telemetricHandler?(.inputChanged(id: input.id, type: input.typeOf, change: .selected))
        }
    }

    @ViewBuilder
    private func contentView(for input: MarkdownInput) -> some View {
        switch input.typeOf {
        case .selections(let groupName, _):
            Button(
                action: {
                    handleSelectionTap(values: values, inputErrors: inputErrors, telemetricHandler: telemetricHandler)
                },
                label: { label }
            )
            .environment(\.markdownIsLastElementInTheGroup,input.id == lastInputInGroup[groupName])
            .environment(\.markdownIsSelected, isSelected)
            .onChange(of: values.wrappedValue) { values in
                isSelected = values[groupName]?.contains(input.id) ?? false
            }
            .onAppear {
                isSelected = values.wrappedValue[groupName]?.contains(input.id) ?? false
            }

        case .singleSelection(let groupName, _):
            Button(
                action: {
                    handleSingleSelectionTap(values: values, inputErrors: inputErrors, telemetricHandler: telemetricHandler)
                },
                label: {
                    label
                }
            )
            .environment(\.markdownIsLastElementInTheGroup,input.id == lastInputInGroup[groupName])
            .environment(\.markdownIsSelected, isSelected)
            .onChange(of: values.wrappedValue) { values in
                isSelected = values[groupName] == .string(input.id)
            }
            .onAppear {
                isSelected = values.wrappedValue[groupName] == .string(input.id)
            }
        case .text(let config):
            textWidget(config: config)
        case .slider(let config):
            sliderWidget(config: config)
        case .datePicker(let config):
            datePickerWidget(config: config)
        case .toggle:
            Toggle("", isOn: fieldBinding.boolBinding())
                .labelsHidden()
        case .segmented(let config):
            MarkdownSegmentedInputView(config: config, style: input.style, selection: stringValueBinding)
        case .progress(let config):
            MarkdownProgressInputView(config: config)
        case .searchablePicker(let config):
            MarkdownSearchablePickerView(input: input, config: config)
        }
    }

    @ViewBuilder
    private func datePickerWidget(config: DatePickerConfig) -> some View {
        let bind = config.outputFormat.map { dateStringBinding(format: $0) } ?? fieldBinding.dateBinding()
        let components = datePickerComponents(for: config.style)
        if let minDate = config.minDate, let maxDate = config.maxDate {
            DatePicker("", selection: bind, in: minDate...maxDate, displayedComponents: components)
                .labelsHidden()
        } else if let minDate = config.minDate {
            DatePicker("", selection: bind, in: minDate..., displayedComponents: components)
                .labelsHidden()
        } else if let maxDate = config.maxDate {
            DatePicker("", selection: bind, in: ...maxDate, displayedComponents: components)
                .labelsHidden()
        } else {
            DatePicker("", selection: bind, displayedComponents: components)
                .labelsHidden()
        }
    }

    /// Binding for a date picker that stores a formatted string in MarkdownVariable
    /// rather than a raw Date value. Empty string falls back to today.
    private func dateStringBinding(format: String) -> Binding<Date> {
        let formatter = DateFormatter()
        formatter.dateFormat = format
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return Binding<Date>(
            get: {
                let str = fieldBinding.wrappedValue.stringValue
                return formatter.date(from: str) ?? Date()
            },
            set: { date in
                fieldBinding.wrappedValue = .string(formatter.string(from: date))
            }
        )
    }

    private func datePickerComponents(for style: DatePickerConfig.Style) -> DatePickerComponents {
        switch style {
        case .date:     return .date
        case .time:     return .hourAndMinute
        case .datetime: return [.date, .hourAndMinute]
        }
    }

    @ViewBuilder
    private func sliderWidget(config: SliderConfig) -> some View {
        Slider(
            value: fieldBinding.doubleBinding(defaultValue: config.min),
            in: config.min...config.max,
            step: config.step
        )
    }

    @ViewBuilder
    private func textWidget(config: TextConfig) -> some View {
        let bind = fieldBinding.stringBinding()
        // Textarea is always multi-line — secure: and format: do not apply.
        if case .textarea = config.widget {
            TextEditor(text: bind)
                .environment(\.markdownValue, fieldBinding)
        } else if case .text(
            let valueType,
            let isSecure,
            let inputMask) = config.widget {
            if isSecure {
                let promptText: Text? = config.placeholder.map {
                    Text($0).foregroundColor(isDarkBackground ? Color.white.opacity(0.65) : Color.secondary)
                }
                SecureField(config.placeholder ?? "", text: bind, prompt: promptText)
            } else if valueType == .phone || valueType == .date {
                maskedTextField(
                    bind: bind,
                    valueType: valueType,
                    placeholder: config.placeholder,
                    inputMask: inputMask,
                )
            } else {
                textFieldWidget(
                    bind: bind,
                    valueType: valueType,
                    placeholder: config.placeholder,
                )
            }
        }

    }

    /// Text field with a `#`-digit mask for phone and date value types.
    @ViewBuilder
    private func maskedTextField(
        bind: Binding<String>,
        valueType: TextConfig.ValueType,
        placeholder: String? = nil,
        inputMask: String? = nil,
    ) -> some View {
        MaskedTextField(
            placeholder: placeholder ?? "",
            mask: inputMask,
            valueType: valueType,
            rawValue: bind
        )
    }

    @ViewBuilder
    private func textFieldWidget(
        bind: Binding<String>,
        valueType: TextConfig.ValueType,
        placeholder: String? = nil,
    ) -> some View {
        let promptText: Text? = placeholder.map {
            Text($0).foregroundColor(isDarkBackground ? Color.white.opacity(0.65) : Color.secondary)
        }
        let field = TextField(placeholder ?? "", text: bind, prompt: promptText)
        AnyView(applyKeyboardType(field, valueType: valueType))
    }

    private func applyKeyboardType<V: View>(_ view: V, valueType: TextConfig.ValueType) -> AnyView {
        #if os(iOS)
        switch valueType {
        case .email:   return AnyView(view.keyboardType(.emailAddress))
        case .phone:   return AnyView(view.keyboardType(.phonePad))
        case .number:  return AnyView(view.keyboardType(.numberPad))
        case .decimal: return AnyView(view.keyboardType(.decimalPad))
        case .date:    return AnyView(view.keyboardType(.numberPad))
        case .string:  return AnyView(view)
        }
        #else
        return AnyView(view)
        #endif
    }
}

// MARK: - Live masked text field (phone, date text fields)

/// Text field that formats input live on every keystroke using a `#`-digit mask.
/// `rawValue` always holds the undecorated allowed characters (digits only, or digits/+/-
/// for phone without a mask). Using `@State` + `.onChange` ensures formatting is applied
/// immediately, unlike a custom `Binding` which only updates after the TextField commits.
struct MaskedTextField: View {
    let placeholder: String
    let mask: String?
    let valueType: TextConfig.ValueType
    @Binding var rawValue: String

    @State private var displayText: String = ""
    @Environment(\.markdownIsDarkBackground) private var isDarkBackground

    init(
        placeholder: String = "",
        mask: String? = nil,
        valueType: TextConfig.ValueType = .phone,
        rawValue: Binding<String>
    ) {
        self.placeholder = placeholder
        self.mask = mask
        self.valueType = valueType
        self._rawValue = rawValue
    }

    var body: some View {
        let promptText: Text? = placeholder.isEmpty ? nil : Text(placeholder).foregroundColor(isDarkBackground ? Color.white.opacity(0.65) : Color.secondary)
        applyKeyboard(
            TextField(placeholder, text: $displayText, prompt: promptText)
                .onChange(of: displayText) { newText in
                    let raw = extractRaw(from: newText)
                    if raw != rawValue { rawValue = raw }
                    let formatted = format(raw)
                    if displayText != formatted { displayText = formatted }
                }
                .onChange(of: rawValue) { newRaw in
                    let formatted = format(newRaw)
                    if displayText != formatted { displayText = formatted }
                }
                .onAppear {
                    displayText = format(rawValue)
                }
        )
    }

    func extractRaw(from text: String) -> String {
        if mask != nil {
            return text.filter(\.isNumber)
        } else if valueType == .phone {
            return text.filter { $0.isNumber || $0 == "+" || $0 == "-" }
        } else {
            return text.filter(\.isNumber)
        }
    }

    func format(_ raw: String) -> String {
        guard let mask else { return raw }
        return PhoneFormatter.apply(digits: raw, format: mask)
    }

    func applyKeyboard<V: View>(_ view: V) -> AnyView {
        #if os(iOS)
        AnyView(view.keyboardType(valueType == .phone ? .phonePad : .numberPad))
        #else
        AnyView(view)
        #endif
    }
}

// MARK: - Digit mask formatter (phone, date text fields)

/// Applies a `#`-based digit mask to a string of digits.
/// `#` in the format is a digit placeholder; all other characters are literals.
/// Stops emitting once digits are exhausted — trailing literals are never appended.
enum PhoneFormatter {
    static func apply(digits: String, format: String) -> String {
        var result = ""
        var digitIndex = digits.startIndex
        var pendingLiterals = ""

        for char in format {
            if char == "#" {
                guard digitIndex < digits.endIndex else { break }
                result += pendingLiterals
                pendingLiterals = ""
                result.append(digits[digitIndex])
                digitIndex = digits.index(after: digitIndex)
            } else {
                pendingLiterals.append(char)
            }
        }
        return result
    }
}

// Injects markdownInputLable and markdownInputError from a position ABOVE the
// element style's output (which may include MarkdownTextAreaChrome / MarkdownTextFieldChrome
// as parent-level ViewModifiers). Environment flows downward, so these values must
// be set outside the chrome, not inside MarkdownInputView.
@MainActor
struct MarkdownInputStyleBridge: View {
    let inputId: String
    let label: String?
    let isDisabled: Bool
    var disabledCondition: MarkdownRuleExpr? = nil
    let content: AnyView
    @Environment(\.markdownInputErrors) private var inputErrors
    @Environment(\.markdownValueById) private var values

    private var isEffectivelyDisabled: Bool {
        if isDisabled { return true }
        if let disabledCondition, disabledCondition.evaluate(state: values.wrappedValue) { return true }
        return false
    }

    var body: some View {
        let error = inputErrors.wrappedValue[inputId].flatMap { $0.isEmpty ? nil : $0 }
        let valueBinding = Binding<MarkdownVariable>(
            get: { values.wrappedValue[inputId] ?? .string("") },
            set: { values.wrappedValue[inputId] = $0 }
        )
        content
            .disabled(isEffectivelyDisabled)
            .environment(\.markdownInputLabel, label)
            .environment(\.markdownInputError, error)
            .environment(\.markdownValue, valueBinding)
    }
}


struct MarkdownLastInputInGroupKey: EnvironmentKey {
    static let defaultValue: [String: String] = [:]
}

extension EnvironmentValues {
    var markdownLastInputInGroup: [String: String] {
        get { self[MarkdownLastInputInGroupKey.self] }
        set { self[MarkdownLastInputInGroupKey.self] = newValue }
    }
}

// MARK: - DateFormatter Cache

enum MarkdownDateFormatters {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var formatters: [String: DateFormatter] = [:]

    static func formatter(for format: String) -> DateFormatter {
        lock.lock()
        defer { lock.unlock() }
        if let cached = formatters[format] { return cached }
        let formatter = DateFormatter()
        formatter.dateFormat = format
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatters[format] = formatter
        return formatter
    }

    static func formatted(date: Date, format: String) -> String {
        formatter(for: format).string(from: date)
    }
}
