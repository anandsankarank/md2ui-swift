//
//  MarkdownFormValidator.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import Foundation

@MainActor
enum MarkdownFormValidator {

    // MARK: - Initializers

    static func initializeSelections(
        from blocks: [ParsedBlockType],
        data: [String: MarkdownVariable]
    ) -> [String: MarkdownVariable] {
        var selections = [String: MarkdownVariable]()
        for block in blocks {
            if case .input(let input, _) = block,
               case .selections(let groupName, _) = input.typeOf {
                var isSelected: Bool = false
                switch data[groupName] {
                case .array(let ids): isSelected = ids.contains { $0.stringValue == input.id }
                case .string(let id): isSelected = id == input.id
                default:              break
                }
                if isSelected {
                    var existing = selections[groupName] ?? .array([])
                    existing.insert(input.id)
                    selections[groupName] = existing
                }
            } else if case .group(_, let children) = block {
                let nested = initializeSelections(from: children, data: data)
                selections.merge(nested) { existing, _ in existing }
            } else if case .conditional(let item) = block {
                selections.merge(initializeSelections(from: item.trueView, data: data)) { existing, _ in existing }
                selections.merge(initializeSelections(from: item.falseView, data: data)) { existing, _ in existing }
                for branch in item.branches {
                    selections.merge(initializeSelections(from: branch.blocks, data: data)) { existing, _ in existing }
                }
            } else if case .accordion(_, let item) = block {
                selections.merge(initializeSelections(from: item.defaultView, data: data)) { existing, _ in existing }
                selections.merge(initializeSelections(from: item.expandedView, data: data)) { existing, _ in existing }
            } else if case .blockquote(_, let children) = block {
                selections.merge(initializeSelections(from: children, data: data)) { existing, _ in existing }
            } else if case .action(_, let children) = block {
                selections.merge(initializeSelections(from: children, data: data)) { existing, _ in existing }
            }
        }
        return selections
    }

    static func initializeSingleSelection(
        from blocks: [ParsedBlockType],
        data: [String: MarkdownVariable]
    ) -> [String: MarkdownVariable] {
        var selections = [String: MarkdownVariable]()
        for block in blocks {
            if case .input(let input, _) = block,
               case .singleSelection(let groupName, _) = input.typeOf,
               selections[groupName] == nil {
                let isSelected: Bool
                if case .string(let selectedId) = data[groupName] {
                    isSelected = selectedId == input.id
                    if isSelected {
                        selections[groupName] = .string(input.id)
                    }
                }
            } else if case .group(_, let children) = block {
                let nested = initializeSingleSelection(from: children, data: data)
                selections.merge(nested) { existing, _ in existing }
            } else if case .conditional(let item) = block {
                selections.merge(initializeSingleSelection(from: item.trueView, data: data)) { existing, _ in existing }
                selections.merge(initializeSingleSelection(from: item.falseView, data: data)) { existing, _ in existing }
                for branch in item.branches {
                    selections.merge(initializeSingleSelection(from: branch.blocks, data: data)) { existing, _ in existing }
                }
            } else if case .accordion(_, let item) = block {
                selections.merge(initializeSingleSelection(from: item.defaultView, data: data)) { existing, _ in existing }
                selections.merge(initializeSingleSelection(from: item.expandedView, data: data)) { existing, _ in existing }
            } else if case .blockquote(_, let children) = block {
                selections.merge(initializeSingleSelection(from: children, data: data)) { existing, _ in existing }
            } else if case .action(_, let children) = block {
                selections.merge(initializeSingleSelection(from: children, data: data)) { existing, _ in existing }
            }
        }
        return selections
    }

    static func initializeStandardInputs(from blocks: [ParsedBlockType]) -> [String: MarkdownVariable] {
        var result = [String: MarkdownVariable]()
        for block in blocks {
            switch block {
            case .input(let input, _):
                switch input.typeOf {
                case .text(let c):
                    if let rawDef = input.attributes["default"], !rawDef.isEmpty {
                        let defStr: String
                        if (rawDef.hasPrefix("\"") && rawDef.hasSuffix("\"") && rawDef.count >= 2) ||
                           (rawDef.hasPrefix("'") && rawDef.hasSuffix("'") && rawDef.count >= 2) {
                            defStr = String(rawDef.dropFirst().dropLast())
                        } else {
                            defStr = rawDef
                        }
                        if (c.valueType == .number || c.valueType == .decimal), let num = Double(defStr) {
                            result[input.id] = .number(num)
                        } else {
                            result[input.id] = .string(defStr)
                        }
                    } else {
                        result[input.id] = .string("")
                    }
                case .slider(let c): result[input.id] = .number(c.defaultValue ?? c.min)
                case .toggle(let c): result[input.id] = .bool(c.defaultValue ?? false)
                case .datePicker:    result[input.id] = .date(Date())
                case .segmented(let c):
                    let initial = c.defaultValue ?? c.options.first ?? ""
                    result[input.id] = .string(initial)
                case .progress(let c):
                    result[input.id] = .number(c.value)
                case .searchablePicker:
                    result[input.id] = .string(input.attributes["default"] ?? "")
                default: break
                }
            case .group(_, let children):
                result.merge(initializeStandardInputs(from: children)) { existing, _ in existing }
            case .conditional(let item):
                result.merge(initializeStandardInputs(from: item.trueView)) { existing, _ in existing }
                result.merge(initializeStandardInputs(from: item.falseView)) { existing, _ in existing }
                for branch in item.branches {
                    result.merge(initializeStandardInputs(from: branch.blocks)) { existing, _ in existing }
                }
            case .accordion(_, let item):
                result.merge(initializeStandardInputs(from: item.defaultView)) { existing, _ in existing }
                result.merge(initializeStandardInputs(from: item.expandedView)) { existing, _ in existing }
            case .blockquote(_, let children), .action(_, let children):
                result.merge(initializeStandardInputs(from: children)) { existing, _ in existing }
            default:
                break
            }
        }
        return result
    }

    // MARK: - Collectors

    static func collectInputs(from blocks: [ParsedBlockType]) -> [MarkdownInput] {
        var result: [MarkdownInput] = []
        for block in blocks {
            switch block {
            case .input(let input, _):
                result.append(input)
            case .group(_, let children):
                result.append(contentsOf: collectInputs(from: children))
            case .conditional(let item):
                result.append(contentsOf: collectInputs(from: item.trueView))
                result.append(contentsOf: collectInputs(from: item.falseView))
                for branch in item.branches {
                    result.append(contentsOf: collectInputs(from: branch.blocks))
                }
            case .accordion(_, let item):
                result.append(contentsOf: collectInputs(from: item.defaultView))
                result.append(contentsOf: collectInputs(from: item.expandedView))
            case .blockquote(_, let children), .action(_, let children):
                result.append(contentsOf: collectInputs(from: children))
            default:
                break
            }
        }
        return result
    }

    /// Collects only inputs in active/visible branches according to RFC §7.2.
    static func collectActiveInputs(
        from blocks: [ParsedBlockType],
        values: [String: MarkdownVariable]
    ) -> [MarkdownInput] {
        var result: [MarkdownInput] = []
        for block in blocks {
            switch block {
            case .input(let input, _):
                result.append(input)
            case .group(let group, let children):
                if let ifStr = group.attributes["if"], !ifStr.isEmpty {
                    if let expr = MarkdownRuleExprParser.parse(ifStr), !expr.evaluate(state: values) {
                        continue
                    }
                }
                if let unlessStr = group.attributes["unless"], !unlessStr.isEmpty {
                    if let expr = MarkdownRuleExprParser.parse(unlessStr), expr.evaluate(state: values) {
                        continue
                    }
                }
                result.append(contentsOf: collectActiveInputs(from: children, values: values))
            case .conditional(let item):
                switch item.kind {
                case .ifElse(let expr):
                    let activeBlocks = expr.evaluate(state: values) ? item.trueView : item.falseView
                    result.append(contentsOf: collectActiveInputs(from: activeBlocks, values: values))
                case .switchCase(let variable):
                    let cleanVar = variable.hasPrefix("@") ? String(variable.dropFirst()) : variable
                    let rawVal = values[cleanVar]?.stringValue ?? values[variable]?.stringValue ?? item.branches.first?.caseValue ?? ""
                    if let matched = item.branches.first(where: { $0.caseValue.lowercased() == rawVal.lowercased() }) {
                        result.append(contentsOf: collectActiveInputs(from: matched.blocks, values: values))
                    } else {
                        result.append(contentsOf: collectActiveInputs(from: item.falseView, values: values))
                    }
                }
            case .accordion(_, let item):
                result.append(contentsOf: collectActiveInputs(from: item.defaultView, values: values))
                result.append(contentsOf: collectActiveInputs(from: item.expandedView, values: values))
            case .blockquote(_, let children), .action(_, let children):
                result.append(contentsOf: collectActiveInputs(from: children, values: values))
            default:
                break
            }
        }
        return result
    }

    static func collectTextInputTypes(from blocks: [ParsedBlockType]) -> [String: TextConfig.ValueType] {
        var result = [String: TextConfig.ValueType]()
        for block in blocks {
            switch block {
            case .input(let input, _):
                if case .text(let config) = input.typeOf {
                    result[input.id] = config.valueType
                }
            case .group(_, let children):
                result.merge(collectTextInputTypes(from: children)) { existing, _ in existing }
            case .conditional(let item):
                result.merge(collectTextInputTypes(from: item.trueView)) { existing, _ in existing }
                result.merge(collectTextInputTypes(from: item.falseView)) { existing, _ in existing }
                for branch in item.branches {
                    result.merge(collectTextInputTypes(from: branch.blocks)) { existing, _ in existing }
                }
            case .accordion(_, let item):
                result.merge(collectTextInputTypes(from: item.defaultView)) { existing, _ in existing }
                result.merge(collectTextInputTypes(from: item.expandedView)) { existing, _ in existing }
            case .blockquote(_, let children), .action(_, let children):
                result.merge(collectTextInputTypes(from: children)) { existing, _ in existing }
            default:
                break
            }
        }
        return result
    }

    static func computeLastInputInGroup(from blocks: [ParsedBlockType]) -> [String: String] {
        var result: [String: String] = [:]
        for block in blocks {
            switch block {
            case .input(let input, _):
                result[input.inputId] = input.id
            case .group(_, let children):
                result.merge(computeLastInputInGroup(from: children)) { _, new in new }
            case .conditional(let item):
                result.merge(computeLastInputInGroup(from: item.trueView)) { _, new in new }
                result.merge(computeLastInputInGroup(from: item.falseView)) { _, new in new }
                for branch in item.branches {
                    result.merge(computeLastInputInGroup(from: branch.blocks)) { _, new in new }
                }
            case .accordion(_, let item):
                result.merge(computeLastInputInGroup(from: item.defaultView)) { _, new in new }
                result.merge(computeLastInputInGroup(from: item.expandedView)) { _, new in new }
            case .blockquote(_, let children), .action(_, let children):
                result.merge(computeLastInputInGroup(from: children)) { _, new in new }
            default:
                break
            }
        }
        return result
    }

    // MARK: - Validation

    static func validate(
        variables: [String],
        blocks: [ParsedBlockType]? = nil,
        values: [String: MarkdownVariable],
        documentRules: [String: [MarkdownInputValidationRule]] = [:],
        fallbackMarkdown: String = ""
    ) -> [String: String] {
        let activeBlocks: [ParsedBlockType]
        var effectiveDocRules = documentRules
        if let blocks {
            activeBlocks = blocks
            if effectiveDocRules.isEmpty && !fallbackMarkdown.isEmpty {
                let parser = MarkdownSAXParser(markdown: fallbackMarkdown)
                let accumulator = MarkdownUIAccumulator()
                parser.delegate = accumulator
                parser.parse()
                effectiveDocRules = parser.parsedRules
            }
        } else {
            let parser = MarkdownSAXParser(markdown: fallbackMarkdown)
            let accumulator = MarkdownUIAccumulator()
            parser.delegate = accumulator
            parser.parse()
            activeBlocks = accumulator.UIBlocks
            if effectiveDocRules.isEmpty {
                effectiveDocRules = parser.parsedRules
            }
        }
        let allKnownInputs = collectInputs(from: activeBlocks)
        let activeInputs = collectActiveInputs(from: activeBlocks, values: values)
        let activeIds = Set(activeInputs.flatMap { [$0.id, $0.inputId] })
        let inactiveIds = Set(allKnownInputs.flatMap { [$0.id, $0.inputId] }).subtracting(activeIds)

        let targetInputs: [MarkdownInput]
        if variables.isEmpty {
            targetInputs = activeInputs
        } else {
            let varSet = Set(variables)
            targetInputs = activeInputs.filter { varSet.contains($0.id) || varSet.contains($0.inputId) }
        }

        var errors: [String: String] = [:]
        for input in targetInputs {
            let errKey = input.inputId
            guard errors[errKey] == nil else { continue }
            for rule in input.validationRules {
                if rule.failsIf.evaluate(state: values) {
                    errors[errKey] = rule.errorMessage
                    break
                }
            }
            if errors[errKey] == nil {
                var fieldRules: [MarkdownInputValidationRule] = []
                if let r1 = effectiveDocRules[input.id] {
                    fieldRules.append(contentsOf: r1)
                }
                if input.inputId != input.id, let r2 = effectiveDocRules[input.inputId] {
                    fieldRules.append(contentsOf: r2)
                }
                for rule in fieldRules {
                    if rule.failsIf.evaluate(state: values) {
                        errors[errKey] = rule.errorMessage
                        break
                    }
                }
            }
        }

        for (field, rules) in effectiveDocRules {
            guard errors[field] == nil else { continue }
            if inactiveIds.contains(field) { continue }
            // If the document has active rendered inputs, only validate rules for fields that are actually rendered/active
            if !activeIds.isEmpty && !activeIds.contains(field) { continue }
            if !variables.isEmpty && !variables.contains(field) { continue }
            for rule in rules {
                if rule.failsIf.evaluate(state: values) {
                    errors[field] = rule.errorMessage
                    break
                }
            }
        }

        var activeTextTypes: [String: TextConfig.ValueType] = [:]
        for input in targetInputs {
            if case .text(let cfg) = input.typeOf,
               case .text(let vt, _, _) = cfg.widget,
               vt != .string {
                activeTextTypes[input.inputId] = vt
            }
        }
        let typeErrors = validateTypes(
            variables: variables,
            values: values,
            textInputTypes: activeTextTypes,
            existingErrors: errors
        )
        errors.merge(typeErrors) { existing, _ in existing }

        return errors
    }

    static func validateTypes(
        variables: [String],
        values: [String: MarkdownVariable],
        textInputTypes: [String: TextConfig.ValueType],
        existingErrors: [String: String]
    ) -> [String: String] {
        let phonePattern = #"^\+?[\d\s\-\.\(\)]{7,20}$"#
        let emailPattern = #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        var errors: [String: String] = [:]
        let fields = variables.isEmpty ? Array(textInputTypes.keys) : variables
        for field in fields {
            guard existingErrors[field] == nil, errors[field] == nil,
                  let valueType = textInputTypes[field],
                  case .string(let s) = values[field], !s.isEmpty else { continue }
            switch valueType {
            case .phone:
                if (try? NSRegularExpression(pattern: phonePattern))
                    .flatMap({ $0.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) }) == nil {
                    errors[field] = "Please enter a valid phone number"
                }
            case .email:
                if (try? NSRegularExpression(pattern: emailPattern))
                    .flatMap({ $0.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) }) == nil {
                    errors[field] = "Please enter a valid email address"
                }
            default:
                break
            }
        }
        return errors
    }
}
