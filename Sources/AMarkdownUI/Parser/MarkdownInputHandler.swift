//
//  MarkdownInputHandler.swift
//  MarkdownUI
//
import Foundation

// Tracks a ??? input element while it's being parsed.
struct MInputFrame {
    var id: String
    var typeOf: String = ""      // widget: "text"/"textarea"/"slider"/"toggle"/"datepicker"
                                  //         OR "selections"/"singleselection" (legacy)
    var valueType: String = ""   // data kind: "string"/"email"/"phone"/"number"/"decimal"/"date"/"boolean"
    var style: String = ""
    var group: String? = nil
    var isDisabled: Bool = false
    var disabledCondition: MarkdownRuleExpr? = nil
    var validationRules: [MarkdownInputValidationRule] = []
    var inContent: Bool = false
    // Standard field attributes
    var label: String? = nil
    var placeholder: String? = nil
    var isSecure: Bool = false
    var minRaw: String = ""
    var maxRaw: String = ""
    var step: Double? = nil
    var labelsRaw: String? = nil
    var dateStyle: String = ""
    var formatRaw: String? = nil
    var options: [String] = []
    var optionsKey: String = ""
    var defaultValue: String? = nil
    var progressValue: Double = 0.0
    var progressTotal: Double = 100.0
    var unit: String? = nil
    var valueExpr: String? = nil
    var totalExpr: String? = nil
    var attributes: [String: String] = [:]
    var bodyLines: [String] = []
}

// MARK: - Input Handler (???)

final class MarkdownInputHandler: MarkdownLineHandler, MarkdownFinalizableHandler, MarkdownResettableHandler {
    unowned let parser: any MarkdownParserContext
    private var stack: [MInputFrame] = []

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() { stack = [] }

    func finalize() {
        while !stack.isEmpty {
            let frame = stack.removeLast()
            if frame.inContent { emitContainerEnd(frame) } else { emitInput(frame) }
        }
    }

    func handle(line: String, trimmed: String) -> Bool {
        if trimmed == "???", !stack.isEmpty {
            let frame = stack.removeLast()
            if frame.inContent { emitContainerEnd(frame) } else { emitInput(frame) }
            return true
        }
        if trimmed.hasPrefix("???"), trimmed.count > 3 {
            if !stack.isEmpty, !stack[stack.count - 1].inContent {
                let unclosed = stack.removeLast()
                emitInput(unclosed)
            }
            let remainder = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            if let singleLineFrame = Self.parseSingleLine(remainder: remainder) {
                parser.closeImplicitBlocks()
                emitInput(singleLineFrame)
                return true
            }
            return handleOpen(trimmed: trimmed)
        }
        if !stack.isEmpty {
            if !stack[stack.count - 1].inContent {
                if trimmed.hasPrefix(":::") || trimmed.hasPrefix("|||") || trimmed.hasPrefix("#") || trimmed.hasPrefix("~~~") {
                    let unclosed = stack.removeLast()
                    emitInput(unclosed)
                    return false
                }
                return handleAttribute(trimmed: trimmed)
            } else {
                stack[stack.count - 1].bodyLines.append(line)
            }
        }
        return false
    }

    static func parseSingleLine(remainder: String) -> MInputFrame? {
        guard !remainder.isEmpty else { return nil }

        // Tokenize respecting quotes and square brackets
        var tokens: [String] = []
        var current = ""
        var inQuotes = false
        var bracketDepth = 0
        for char in remainder {
            if char == "\"" {
                inQuotes.toggle()
                current.append(char)
            } else if char == "[" && !inQuotes {
                bracketDepth += 1
                current.append(char)
            } else if char == "]" && !inQuotes {
                if bracketDepth > 0 { bracketDepth -= 1 }
                current.append(char)
            } else if char == " " && !inQuotes && bracketDepth == 0 {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
            } else {
                current.append(char)
            }
        }
        if !current.isEmpty { tokens.append(current) }

        // If it's a single token without key-value delimiters or quotes, it's a standard multi-line opener (e.g. `??? username`)
        if tokens.count == 1 && !tokens[0].contains(":") && !tokens[0].contains("=") && !tokens[0].contains("\"") {
            return nil
        }

        var id = ""
        var typeOf = ""
        var valueType = ""
        var label: String? = nil
        var placeholder: String? = nil
        var isSecure = false
        var isDisabled = false
        var disabledCondition: MarkdownRuleExpr? = nil
        var minRaw = ""
        var maxRaw = ""
        var step: Double? = nil
        var labelsRaw: String? = nil
        var dateStyle = ""
        var formatRaw: String? = nil
        var options: [String] = []
        var optionsKey = ""
        var defaultValue: String? = nil
        var progressValue: Double = 0.0
        var progressTotal: Double = 100.0
        var unit: String? = nil
        var valueExpr: String? = nil
        var totalExpr: String? = nil
        var style = ""
        var group: String? = nil
        var attributes: [String: String] = [:]
        var validationRules: [MarkdownInputValidationRule] = []
        var pendingRuleStrings: [String] = []
        var requiredMessage: String? = nil
        var hasBareRequired = false

        let knownWidgets: Set<String> = [
            "text", "textarea", "slider", "toggle", "datepicker", "selections", "singleselection", "segmented", "progress", "meter", "searchablepicker", "searchable-picker", "searchable"
        ]
        let knownValueTypes: Set<String> = [
            "string", "email", "phone", "number", "decimal", "date", "boolean"
        ]

        var tokenIndex = 0
        while tokenIndex < tokens.count {
            let token = tokens[tokenIndex]
            let lower = token.lowercased()

            var key: String? = nil
            var val: String? = nil
            if !token.hasPrefix("\"") && !token.hasPrefix("'") {
                let colonIdx = token.firstIndex(of: ":")
                let eqIdx = token.firstIndex(of: "=")
                let delimIdx: String.Index? = {
                    switch (colonIdx, eqIdx) {
                    case (let c?, let e?): return min(c, e)
                    case (let c?, nil): return c
                    case (nil, let e?): return e
                    case (nil, nil): return nil
                    }
                }()
                if let col = delimIdx {
                    let prefix = String(token[token.startIndex..<col])
                    let suffix = String(token[token.index(after: col)...])
                    if suffix.isEmpty && token[col] == ":" {
                        if id.isEmpty {
                            id = prefix
                        }
                        tokenIndex += 1
                        continue
                    } else if !prefix.isEmpty && !suffix.isEmpty {
                        key = prefix.lowercased()
                        val = suffix
                    }
                }
            }

            if let k = key, let v = val {
                var cleanVal = v
                if ((cleanVal.hasPrefix("\"") && cleanVal.hasSuffix("\"")) ||
                    (cleanVal.hasPrefix("'") && cleanVal.hasSuffix("'"))) && cleanVal.count >= 2 {
                    cleanVal = String(cleanVal.dropFirst().dropLast())
                }
                switch k {
                case "id": id = cleanVal
                case "typeof", "input": typeOf = cleanVal.lowercased()
                case "type":
                    let lowerVal = cleanVal.lowercased()
                    valueType = lowerVal
                    let inferred = inferWidget(from: lowerVal)
                    if !inferred.isEmpty {
                        typeOf = inferred
                    }
                case "label": label = cleanVal
                case "placeholder": placeholder = cleanVal
                case "secure": isSecure = cleanVal.lowercased() == "true"
                case "disabled":
                    if cleanVal.lowercased() == "true" {
                        isDisabled = true
                    } else if cleanVal.lowercased() == "false" {
                        isDisabled = false
                    } else {
                        disabledCondition = MarkdownRuleExprParser.parse(cleanVal)
                    }
                case "required":
                    requiredMessage = cleanVal
                case "rule":
                    pendingRuleStrings.append(cleanVal)
                case "full": break // Ignored: layout governed by container/modifiers
                case "lines": break // Ignored: textarea height is a style/palette concern, not authored in markdown
                case "min":
                    minRaw = cleanVal
                    attributes["min"] = cleanVal
                case "max":
                    maxRaw = cleanVal
                    attributes["max"] = cleanVal
                case "step":
                    step = Double(cleanVal)
                    attributes["step"] = cleanVal
                case "labels":
                    labelsRaw = cleanVal
                    attributes["labels"] = cleanVal
                case "datestyle":
                    dateStyle = cleanVal.lowercased()
                    attributes["datestyle"] = cleanVal.lowercased()
                case "format":
                    formatRaw = cleanVal.isEmpty ? nil : cleanVal
                    attributes["format"] = cleanVal
                case "options":
                    options = parseOptions(cleanVal)
                    optionsKey = cleanVal
                    attributes["options"] = cleanVal
                case "default":
                    defaultValue = cleanVal
                    attributes["default"] = cleanVal
                case "value":
                    valueExpr = cleanVal
                    if let d = Double(cleanVal) {
                        progressValue = d
                    }
                    attributes["value"] = cleanVal
                case "total":
                    totalExpr = cleanVal
                    if let d = Double(cleanVal) {
                        progressTotal = d
                    }
                    attributes["total"] = cleanVal
                case "unit":
                    unit = cleanVal
                    attributes["unit"] = cleanVal
                case "style": style = cleanVal
                case "group": group = cleanVal
                case "notes": attributes["notes"] = cleanVal
                default: attributes[k] = cleanVal
                }
            } else if token.hasPrefix("\"") && token.hasSuffix("\"") && token.count >= 2 {
                label = String(token.dropFirst().dropLast())
            } else if lower == "required" {
                hasBareRequired = true
            } else if lower == "full" {
                // Layout governed by container/view modifiers.
            } else if lower == "secure" || lower == "password" {
                isSecure = true
                if typeOf.isEmpty { typeOf = "text" }
            } else if lower == "disabled" {
                isDisabled = true
            } else if knownWidgets.contains(lower) {
                if typeOf.isEmpty { typeOf = lower }
            } else if knownValueTypes.contains(lower) {
                if valueType.isEmpty {
                    valueType = lower
                    if typeOf.isEmpty { typeOf = inferWidget(from: lower) }
                }
            } else if id.isEmpty {
                id = token
            }
            tokenIndex += 1
        }

        if id.isEmpty {
            if let l = label, !l.isEmpty {
                id = l.lowercased().replacingOccurrences(of: " ", with: "_")
            } else {
                id = "input_\(abs(remainder.hashValue))"
            }
        }
        if typeOf.isEmpty {
            typeOf = valueType.isEmpty ? "text" : inferWidget(from: valueType)
        }

        if let msg = requiredMessage {
            let message = msg.isEmpty ? "\(label ?? id) is required" : msg
            validationRules.append(MarkdownInputValidationRule(failsIf: .not(.truthy(id)), errorMessage: message))
        } else if hasBareRequired {
            validationRules.append(MarkdownInputValidationRule(failsIf: .not(.truthy(id)), errorMessage: "\(label ?? id) is required"))
        }
        for rStr in pendingRuleStrings {
            if let rule = parseRuleLine(rStr, contextField: id) {
                validationRules.append(rule)
            }
        }

        return MInputFrame(
            id: id,
            typeOf: typeOf,
            valueType: valueType,
            style: style,
            group: group,
            isDisabled: isDisabled,
            disabledCondition: disabledCondition,
            validationRules: validationRules,
            inContent: false,
            label: label,
            placeholder: placeholder,
            isSecure: isSecure,
            minRaw: minRaw,
            maxRaw: maxRaw,
            step: step,
            labelsRaw: labelsRaw,
            dateStyle: dateStyle,
            formatRaw: formatRaw,
            options: options,
            optionsKey: optionsKey,
            defaultValue: defaultValue,
            progressValue: progressValue,
            progressTotal: progressTotal,
            unit: unit,
            valueExpr: valueExpr,
            totalExpr: totalExpr,
            attributes: attributes
        )
    }

    private func handleOpen(trimmed: String) -> Bool {
        parser.closeImplicitBlocks()
        let id = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        guard !id.isEmpty else { return false }
        stack.append(MInputFrame(id: id))
        return true
    }

    private func handleAttribute(trimmed: String) -> Bool {
        let lower = trimmed.lowercased()
        let last = stack.count - 1
        if lower.hasPrefix("typeof:") {
            let v = String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespaces).lowercased()
            let inferred = Self.inferWidget(from: v)
            if inferred == "text" && v != "text" {
                stack[last].valueType = v
                stack[last].typeOf = "text"
            } else {
                stack[last].typeOf = v
            }
            stack[last].attributes["typeof"] = v
        } else if lower.hasPrefix("input:") {
            let v = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces).lowercased()
            stack[last].typeOf = v
            stack[last].attributes["input"] = v
        } else if lower.hasPrefix("type:") {
            let v = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces).lowercased()
            stack[last].valueType = v
            stack[last].attributes["type"] = v
            let inferred = Self.inferWidget(from: v)
            if !inferred.isEmpty {
                stack[last].typeOf = inferred
            }
        } else if lower.hasPrefix("style:") {
            let v = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            stack[last].style = v
            stack[last].attributes["style"] = v
        } else if lower.hasPrefix("group:") {
            let v = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            stack[last].group = v.isEmpty ? nil : v
            stack[last].attributes["group"] = v
        } else if lower.hasPrefix("disabled:") {
            let v = String(trimmed.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            if v.lowercased() == "true" {
                stack[last].isDisabled = true
            } else if v.lowercased() == "false" {
                stack[last].isDisabled = false
            } else {
                stack[last].disabledCondition = MarkdownRuleExprParser.parse(v)
            }
            stack[last].attributes["disabled"] = v
        } else if lower.hasPrefix("rule:") {
            let ruleContent = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            if let rule = Self.parseRuleLine(ruleContent, contextField: stack[last].id) {
                stack[last].validationRules.append(rule)
            }
        } else if lower.hasPrefix("required:") {
            let msgRaw = String(trimmed.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            let msg = Self.cleanQuotedString(msgRaw)
            let field = stack[last].id
            let expr = MarkdownRuleExpr.not(.truthy(field))
            stack[last].validationRules.append(MarkdownInputValidationRule(failsIf: expr, errorMessage: msg.isEmpty ? "\(stack[last].label ?? field) is required" : msg))
        } else if lower == "required" {
            let field = stack[last].id
            let expr = MarkdownRuleExpr.not(.truthy(field))
            let msg = "\(stack[last].label ?? field) is required"
            stack[last].validationRules.append(MarkdownInputValidationRule(failsIf: expr, errorMessage: msg))
        } else if lower.hasPrefix("full:") {
            // Ignored: container layout governs width, not input definition
        } else if lower.hasPrefix("label:") {
            let v = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            stack[last].label = v
            stack[last].attributes["label"] = v
        } else if lower.hasPrefix("placeholder:") {
            let v = String(trimmed.dropFirst(12)).trimmingCharacters(in: .whitespaces)
            stack[last].placeholder = v
            stack[last].attributes["placeholder"] = v
        } else if lower.hasPrefix("secure:") {
            let v = String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespaces)
            stack[last].isSecure = v.lowercased() == "true"
            stack[last].attributes["secure"] = v
        } else if lower.hasPrefix("lines:") {
            // Ignored: textarea height is a style/palette concern, not authored in markdown.
        } else if lower.hasPrefix("min:") {
            let v = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            stack[last].minRaw = v
            stack[last].attributes["min"] = v
        } else if lower.hasPrefix("max:") {
            let v = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            stack[last].maxRaw = v
            stack[last].attributes["max"] = v
        } else if lower.hasPrefix("step:") {
            let v = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            stack[last].step = Double(v)
            stack[last].attributes["step"] = v
        } else if lower.hasPrefix("labels:") {
            let v = String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespaces)
            stack[last].labelsRaw = v
            stack[last].attributes["labels"] = v
        } else if lower.hasPrefix("datestyle:") {
            let v = String(trimmed.dropFirst(10)).trimmingCharacters(in: .whitespaces).lowercased()
            stack[last].dateStyle = v
            stack[last].attributes["datestyle"] = v
        } else if lower.hasPrefix("format:") {
            let v = String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespaces)
            stack[last].formatRaw = v.isEmpty ? nil : v
            stack[last].attributes["format"] = v
        } else if lower.hasPrefix("options:") {
            let v = String(trimmed.dropFirst(8)).trimmingCharacters(in: .whitespaces)
            stack[last].options = Self.parseOptions(v)
            stack[last].optionsKey = Self.cleanQuotedString(v)
            stack[last].attributes["options"] = v
        } else if lower.hasPrefix("default:") {
            let v = Self.cleanQuotedString(String(trimmed.dropFirst(8)).trimmingCharacters(in: .whitespaces))
            stack[last].defaultValue = v
            stack[last].attributes["default"] = v
        } else if lower.hasPrefix("value:") {
            let v = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            stack[last].valueExpr = v
            if let d = Double(v) {
                stack[last].progressValue = d
            }
            stack[last].attributes["value"] = v
        } else if lower.hasPrefix("total:") {
            let v = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            stack[last].totalExpr = v
            if let d = Double(v) {
                stack[last].progressTotal = d
            }
            stack[last].attributes["total"] = v
        } else if lower.hasPrefix("unit:") {
            let v = Self.cleanQuotedString(String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces))
            stack[last].unit = v
            stack[last].attributes["unit"] = v
        } else if trimmed == "---" {
            let frame = stack[last]
            guard let input = createInput(for: frame) else { return true }
            stack[last].inContent = true
            parser.emitStart(.input(type: input))
        } else if let colonIdx = trimmed.firstIndex(of: ":") {
            let key = String(trimmed[..<colonIdx]).trimmingCharacters(in: .whitespaces)
            let val = String(trimmed[trimmed.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
            if !key.isEmpty {
                stack[last].attributes[key] = val
            }
        }
        return true
    }

    static func parseOptions(_ raw: String) -> [String] {
        var str = raw.trimmingCharacters(in: .whitespaces)
        if str.hasPrefix("[") && str.hasSuffix("]") && str.count >= 2 {
            str = String(str.dropFirst().dropLast())
        }
        var result: [String] = []
        var current = ""
        var inQuotes = false
        for char in str {
            if char == "\"" || char == "'" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                let trimmed = current.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty {
                    result.append(cleanQuotedString(trimmed))
                }
                current = ""
            } else {
                current.append(char)
            }
        }
        let last = current.trimmingCharacters(in: .whitespaces)
        if !last.isEmpty {
            result.append(cleanQuotedString(last))
        }
        return result
    }

    private static func cleanQuotedString(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespaces)
        if ((t.hasPrefix("\"") && t.hasSuffix("\"")) || (t.hasPrefix("'") && t.hasSuffix("'"))) && t.count >= 2 {
            t = String(t.dropFirst().dropLast())
        }
        return t
    }

    private static func parseRuleLine(_ content: String, contextField: String) -> MarkdownInputValidationRule? {
        let parts = content.components(separatedBy: "->")
        if parts.count >= 2 {
            let exprStr = parts[0].trimmingCharacters(in: .whitespaces)
            let msgRaw = parts.dropFirst().joined(separator: "->").trimmingCharacters(in: .whitespaces)
            let msg = cleanQuotedString(msgRaw)
            guard let expr = MarkdownRuleExprParser.parse(exprStr, contextField: contextField) else { return nil }
            return MarkdownInputValidationRule(failsIf: expr, errorMessage: msg)
        } else {
            let exprStr = content.trimmingCharacters(in: .whitespaces)
            guard let expr = MarkdownRuleExprParser.parse(exprStr, contextField: contextField) else { return nil }
            return MarkdownInputValidationRule(failsIf: expr, errorMessage: "Invalid input")
        }
    }

    private func createInput(for frame: MInputFrame) -> MarkdownInput? {
        guard let typeOf = makeInputType(frame: frame) else { return nil }
        let style = resolveInputStyle(for: frame)
        let styleId = MarkdownStyleIdentifier(frame.style.isEmpty ? style.rawValue : frame.style)
        return MarkdownInput(
            id: frame.id,
            typeOf: typeOf,
            label: frame.label,
            isDisabled: frame.isDisabled,
            disabledCondition: frame.disabledCondition,
            validationRules: frame.validationRules,
            style: style,
            attributes: frame.attributes,
            rawBody: frame.bodyLines.joined(separator: "\n"),
            styleIdentifier: styleId
        )
    }

    private func emitInput(_ frame: MInputFrame) {
        guard let input = createInput(for: frame) else { return }
        parser.emitStart(.input(type: input))
        parser.emitEnd(.input(type: input))
    }

    private func emitContainerEnd(_ frame: MInputFrame) {
        guard let input = createInput(for: frame) else { return }
        parser.closeImplicitBlocks()
        parser.emitEnd(.input(type: input))
    }

    private func resolveInputStyle(for frame: MInputFrame) -> MarkdownInput.InputStyle {
        let trimmed = frame.style.trimmingCharacters(in: .whitespaces)
        // If datepicker used legacy style: date|time|datetime without dateStyle:
        if frame.typeOf == "datepicker" || Self.inferWidget(from: frame.valueType) == "datepicker" {
            let lower = trimmed.lowercased()
            if lower == "date" || lower == "time" || lower == "datetime" {
                return .default
            }
        }
        return MarkdownInput.InputStyle.style(for: trimmed, attributes: frame.attributes)
    }

    // MARK: - Type resolution

    private func makeInputType(frame: MInputFrame) -> MarkdownInput.InputType? {
        // Resolve widget: explicit typeOf wins; otherwise infer from valueType, default to text
        let inferred = Self.inferWidget(from: frame.valueType)
        let widget = !frame.typeOf.isEmpty ? frame.typeOf : (!inferred.isEmpty ? inferred : "text")

        switch widget {
        case "segmented":
            return .segmented(SegmentedConfig(
                options: frame.options,
                defaultValue: frame.defaultValue
            ))

        case "searchablepicker", "searchable-picker", "searchable":
            let optKey = !frame.optionsKey.isEmpty ? frame.optionsKey : (frame.options.first ?? "")
            return .searchablePicker(SearchablePickerConfig(
                optionsKey: optKey,
                placeholder: frame.placeholder ?? "Search..."
            ))

        case "progress", "meter":
            return .progress(ProgressConfig(
                value: frame.progressValue,
                total: frame.progressTotal,
                unit: frame.unit,
                valueExpr: frame.valueExpr,
                totalExpr: frame.totalExpr
            ))

        case "selections":
            guard let g = frame.group, !g.isEmpty else { return nil }
            return .selections(group: g, style: MarkdownInput.SelectionsStyle.style(for: frame.style))

        case "singleselection":
            if !frame.options.isEmpty {
                return .segmented(SegmentedConfig(
                    options: frame.options,
                    defaultValue: frame.defaultValue
                ))
            }
            guard let g = frame.group, !g.isEmpty else { return nil }
            return .singleSelection(group: g, style: MarkdownInput.SingleSelectionStyle.style(for: frame.style))

        case "slider":
            let defaultStep = (frame.valueType == "decimal") ? 0.1 : 1.0
            return .slider(SliderConfig(
                min:    Double(frame.minRaw) ?? 0,
                max:    Double(frame.maxRaw) ?? 100,
                step:   frame.step ?? defaultStep,
                labels: parseLabels(frame.labelsRaw),
                defaultValue: frame.defaultValue.flatMap(Double.init)
            ))

        case "toggle":
            return .toggle(ToggleConfig(defaultValue: frame.defaultValue.map { $0.lowercased() == "true" }))

        case "datepicker":
            let mode = DatePickerConfig.Style(rawValue: frame.dateStyle)
                ?? DatePickerConfig.Style(rawValue: frame.style)
                ?? .date
            return .datePicker(DatePickerConfig(
                minDate: parseDateAttribute(frame.minRaw),
                maxDate: parseDateAttribute(frame.maxRaw),
                style:   mode,
                outputFormat: frame.formatRaw
            ))

        case "textarea":
            return .text(
                TextConfig(
                    widget: .textarea,
                    placeholder: frame.placeholder,
                )
            )

        case "text":
            let vt = TextConfig.ValueType(rawValue: frame.valueType) ?? .string
            let usesMask = vt == .phone || vt == .date
            return .text(
                TextConfig(
                    widget: .text(
                        valueType: vt,
                        isSecure: frame.isSecure,
                        inputMask: usesMask ? frame.formatRaw : nil
                    ),
                    placeholder: frame.placeholder
                )
            )

        default:
            if !frame.style.isEmpty {
                return .text(
                    TextConfig(
                        widget: .text(
                            valueType: .string,
                            isSecure: frame.isSecure,
                            inputMask: frame.formatRaw
                        ),
                        placeholder: frame.placeholder
                    )
                )
            }
            return nil
        }
    }

    private static func inferWidget(from valueType: String) -> String {
        switch valueType {
        case "date", "datepicker":
            return "datepicker"
        case "boolean", "bool", "toggle", "switch":
            return "toggle"
        case "slider", "range":
            return "slider"
        case "segmented":
            return "segmented"
        case "progress", "meter", "progressbar":
            return "progress"
        case "selections", "multiselect":
            return "selections"
        case "singleselection", "select", "radio":
            return "singleselection"
        case "textarea", "multiline":
            return "textarea"
        case "string", "email", "phone", "number", "decimal", "text":
            return "text"
        default:
            return ""
        }
    }

    private func parseLabels(_ raw: String?) -> [SliderLabel]? {
        guard let raw, !raw.isEmpty else { return nil }
        let tokens = raw.split(separator: "|", omittingEmptySubsequences: false)
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return nil }
        return tokens.map { token in
            if let colonIdx = token.firstIndex(of: ":") {
                let posStr = String(token[token.startIndex..<colonIdx])
                let text   = String(token[token.index(after: colonIdx)...])
                return SliderLabel(position: Double(posStr), text: text)
            }
            return SliderLabel(position: nil, text: token)
        }
    }

    private func parseDateAttribute(_ raw: String) -> Date? {
        guard !raw.isEmpty else { return nil }
        if raw.lowercased() == "today" { return Date() }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        return fmt.date(from: raw)
    }
}
