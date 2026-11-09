//
//  ActionHandler.swift
//  MarkdownUI
//
import Foundation

// Tracks a !!! button element while it's being parsed.
struct MActionFrame {
    var id: String
    var triggers: [MarkdownAction.ActionTrigger] = []
    var style: MarkdownAction.ActionStyle = .secondary
    var rawStyle: String = ""
    var full: Bool = false
    var isDisabled: Bool = false
    var disabledCondition: MarkdownRuleExpr? = nil
    var submitVariables: [String] = []
    var attributes: [String: String] = [:]
    var bodyLines: [String] = []
    /// true after a `---` separator — subsequent lines are child content, not attributes.
    var inContent: Bool = false
}

// MARK: - Action Handler (!!!)

final class ActionHandler: MarkdownLineHandler, MarkdownFinalizableHandler, MarkdownResettableHandler {
    unowned let parser: any MarkdownParserContext
    private var stack: [MActionFrame] = []

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() { stack = [] }

    func finalize() {
        while !stack.isEmpty {
            let frame = stack.removeLast()
            if frame.inContent { emitContainerEnd(frame) } else { emitAction(frame) }
        }
    }

    func handle(line: String, trimmed: String) -> Bool {
        if trimmed == "!!!", !stack.isEmpty {
            let frame = stack.removeLast()
            if frame.inContent { emitContainerEnd(frame) } else { emitAction(frame) }
            return true
        }
        if trimmed.hasPrefix("!!!"), trimmed.count > 3 { return handleOpen(trimmed: trimmed) }
        // Only consume attribute lines when still in the header phase (before ---)
        if !stack.isEmpty {
            if !stack[stack.count - 1].inContent {
                return handleAttribute(trimmed: trimmed)
            } else {
                stack[stack.count - 1].bodyLines.append(line)
            }
        }
        return false
    }

    private func handleOpen(trimmed: String) -> Bool {
        parser.closeImplicitBlocks()
        let id = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        guard !id.isEmpty else { return false }
        stack.append(MActionFrame(id: id))
        return true
    }

    private func handleAttribute(trimmed: String) -> Bool {
        let lower = trimmed.lowercased()
        if lower.hasPrefix("trigger:") {
            let v = String(trimmed.dropFirst(8)).trimmingCharacters(in: .whitespaces)
            let parsed = Self.parseTriggers(v)
            stack[stack.count - 1].triggers.append(contentsOf: parsed)
        } else if lower.hasPrefix("style:") {
            let v = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            stack[stack.count - 1].rawStyle = v
            stack[stack.count - 1].style = MarkdownAction.ActionStyle.style(for: v)
            stack[stack.count - 1].attributes["style"] = v
        } else if lower.hasPrefix("full:") {
            let v = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            stack[stack.count - 1].full = v.lowercased() == "true"
            stack[stack.count - 1].attributes["full"] = v
        } else if lower.hasPrefix("disabled:") {
            let v = String(trimmed.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            stack[stack.count - 1].isDisabled = v.lowercased() == "true"
            if v.lowercased() != "true" && v.lowercased() != "false" {
                stack[stack.count - 1].disabledCondition = MarkdownRuleExprParser.parse(v)
            }
            stack[stack.count - 1].attributes["disabled"] = v
        } else if lower == "disabled" {
            stack[stack.count - 1].isDisabled = true
            stack[stack.count - 1].attributes["disabled"] = "true"
        } else if lower.hasPrefix("variables:") {
            let v = String(trimmed.dropFirst(10)).trimmingCharacters(in: .whitespaces)
            stack[stack.count - 1].submitVariables = v.split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            stack[stack.count - 1].attributes["variables"] = v
        } else if trimmed == "---" {
            // Switch to inline content mode — emit start so the accumulator opens a child scope.
            stack[stack.count - 1].inContent = true
            let frame = stack[stack.count - 1]
            let action = createAction(for: frame)
            parser.emitStart(.action(type: action))
        } else if let colonIdx = trimmed.firstIndex(of: ":") {
            let key = String(trimmed[..<colonIdx]).trimmingCharacters(in: .whitespaces)
            let val = String(trimmed[trimmed.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
            if !key.isEmpty {
                stack[stack.count - 1].attributes[key] = val
            }
        }
        return true // consume all attribute lines (including unknown ones) silently
    }

    private func createAction(for frame: MActionFrame) -> MarkdownAction {
        let actionStyle = MarkdownAction.ActionStyle.style(
            for: frame.rawStyle.isEmpty ? frame.style.rawValue : frame.rawStyle,
            attributes: frame.attributes
        )
        let styleId = MarkdownStyleIdentifier(frame.rawStyle.isEmpty ? actionStyle.rawValue : frame.rawStyle)
        return MarkdownAction(
            id: frame.id,
            triggers: resolvedTriggers(for: frame),
            style: actionStyle,
            full: frame.full,
            isDisabled: frame.isDisabled,
            disabledCondition: frame.disabledCondition,
            attributes: frame.attributes,
            rawBody: frame.bodyLines.joined(separator: "\n"),
            styleIdentifier: styleId
        )
    }

    private func emitAction(_ frame: MActionFrame) {
        let action = createAction(for: frame)
        parser.emitStart(.action(type: action))
        parser.emitEnd(.action(type: action))
    }

    private func emitContainerEnd(_ frame: MActionFrame) {
        parser.closeImplicitBlocks()
        let action = createAction(for: frame)
        parser.emitEnd(.action(type: action))
    }

    // Injects submitVariables into any submit trigger at emit time.
    private func resolvedTriggers(for frame: MActionFrame) -> [MarkdownAction.ActionTrigger] {
        let base = frame.triggers.isEmpty
            ? [MarkdownAction.ActionTrigger.event(name: "\(frame.id)Tapped")]
            : frame.triggers
        return base.map { trigger in
            if case .submit(let formId, let vars) = trigger {
                let mergedVars = vars.isEmpty ? frame.submitVariables : vars
                return .submit(formId: formId, variables: mergedVars)
            }
            return trigger
        }
    }

    static func parseTriggers(
        _ value: String,
        allowBareEvent: Bool = true,
        allowBareURL: Bool = true
    ) -> [MarkdownAction.ActionTrigger] {
        var trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // Strip surrounding angle brackets <...> if present (CommonMark link destination wrapper)
        if trimmed.hasPrefix("<") && trimmed.hasSuffix(">") && trimmed.count >= 2 {
            trimmed = String(trimmed.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Semicolon-separated multi-trigger sequence (e.g., "set: a=1; panel: myPanel")
        if trimmed.contains(";") {
            let parts = trimmed.split(separator: ";")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            var result: [MarkdownAction.ActionTrigger] = []
            for part in parts {
                result.append(contentsOf: parseTriggers(part, allowBareEvent: allowBareEvent, allowBareURL: allowBareURL))
            }
            return result
        }

        // Multiple assignments under set: (e.g. "set: a=1, b=2")
        let lower = trimmed.lowercased()
        if lower.hasPrefix("set:") {
            let rem = String(trimmed.dropFirst(4)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            let pairs = rem.split(separator: ",")
            if pairs.count > 1 && pairs.allSatisfy({ $0.contains("=") }) {
                let triggers: [MarkdownAction.ActionTrigger] = pairs.compactMap { pair in
                    let parts = pair.split(separator: "=", maxSplits: 1)
                    guard parts.count == 2 else { return nil }
                    let k = parts[0].trimmingCharacters(in: .whitespaces)
                    let v = parts[1].trimmingCharacters(in: .whitespaces)
                    guard !k.isEmpty else { return nil }
                    return .setState(key: k, value: v)
                }
                if !triggers.isEmpty { return triggers }
            }
        }

        if let single = parseTrigger(trimmed, allowBareEvent: allowBareEvent, allowBareURL: allowBareURL) {
            return [single]
        }
        return []
    }

    static func parseTrigger(
        _ value: String,
        allowBareEvent: Bool = true,
        allowBareURL: Bool = true
    ) -> MarkdownAction.ActionTrigger? {
        var trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Strip surrounding angle brackets <...> if present (CommonMark link destination wrapper)
        if trimmed.hasPrefix("<") && trimmed.hasSuffix(">") && trimmed.count >= 2 {
            trimmed = String(trimmed.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Panel shorthand: >>>panelId
        if trimmed.hasPrefix(">>>") {
            let panelId = String(trimmed.dropFirst(3)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            return .openPanel(panelId: panelId)
        }

        let lower = trimmed.lowercased()

        // 1. Submit & Primary Continuation
        if lower == "submit" || lower == "#submit" || lower == "#" {
            return .submit(formId: "", variables: [])
        }
        if lower == "continue" || lower == "#continue" || lower == "next" {
            return .submit(formId: lower, variables: [])
        }
        if lower.hasPrefix("continue(") && lower.hasSuffix(")") {
            let inside = String(trimmed.dropFirst(9).dropLast())
            let vars = inside.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            return .submit(formId: "continue", variables: vars)
        }
        if lower.hasPrefix("submit(") && lower.hasSuffix(")") {
            let inside = String(trimmed.dropFirst(7).dropLast())
            let vars = inside.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            return .submit(formId: "", variables: vars)
        }
        if lower.hasPrefix("submit:") {
            let rem = String(trimmed.dropFirst(7)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            if let parenOpen = rem.firstIndex(of: "("), rem.hasSuffix(")") {
                let formId = String(rem[rem.startIndex..<parenOpen]).trimmingCharacters(in: .whitespaces)
                let inside = String(rem[rem.index(after: parenOpen)..<rem.index(before: rem.endIndex)])
                let vars = inside.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                return .submit(formId: formId, variables: vars)
            }
            return .submit(formId: rem, variables: [])
        }

        // 2. Open Panel / Panel (supports panel:, open-panel:, panel://, etc.)
        if lower.hasPrefix("open-panel:") {
            let rawId = String(trimmed.dropFirst(11)).trimmingCharacters(in: CharacterSet(charactersIn: "/ >"))
            return .openPanel(panelId: rawId)
        }
        if lower.hasPrefix("panel:") {
            let rawId = String(trimmed.dropFirst(6)).trimmingCharacters(in: CharacterSet(charactersIn: "/ >"))
            return .openPanel(panelId: rawId)
        }

        // 3. Open URL / URL (supports open-url:, url:, or direct http(s) URLs)
        if lower.hasPrefix("open-url:") {
            let urlString = String(trimmed.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            return makeURLTrigger(from: urlString)
        }
        if lower.hasPrefix("url:") {
            let urlString = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            return makeURLTrigger(from: urlString)
        }
        if allowBareURL && (lower.hasPrefix("http://") || lower.hasPrefix("https://")) {
            return makeURLTrigger(from: trimmed)
        }

        // 4. Action wrapper (action:...)
        if lower.hasPrefix("action:") {
            let inner = String(trimmed.dropFirst(7)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            if let parsed = parseTrigger(inner, allowBareEvent: false, allowBareURL: true) {
                return parsed
            }
            return .event(name: inner)
        }

        // 5. Event
        if lower.hasPrefix("event:") {
            let name = String(trimmed.dropFirst(6)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            return .event(name: name)
        }

        // 6. Set State
        if lower.hasPrefix("set:") {
            let pair = String(trimmed.dropFirst(4)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            if let eq = pair.firstIndex(of: "=") {
                let key = String(pair[pair.startIndex..<eq]).trimmingCharacters(in: .whitespaces)
                let val = String(pair[pair.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                if !key.isEmpty {
                    if val.contains("=") {
                        let pairs = pair.split(separator: ",")
                        if let first = pairs.first {
                            let parts = first.split(separator: "=", maxSplits: 1)
                            if parts.count == 2 {
                                return .setState(
                                    key: String(parts[0]).trimmingCharacters(in: .whitespaces),
                                    value: String(parts[1]).trimmingCharacters(in: .whitespaces)
                                )
                            }
                        }
                    }
                    return .setState(key: key, value: val)
                }
            }
        }

        // 7. Toggle State
        if lower.hasPrefix("toggle:") {
            let key = String(trimmed.dropFirst(7)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            if !key.isEmpty { return .toggleState(key: key) }
        }

        // 8. Clear State
        if lower.hasPrefix("clear:") {
            let key = String(trimmed.dropFirst(6)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            if !key.isEmpty { return .clearState(key: key) }
        }

        // 9. Insert / Push Item into Array (e.g. insert: tasks = { id: UUID(), title: newTaskTitle, isCompleted: false })
        if lower.hasPrefix("insert:") || lower.hasPrefix("push:") {
            let prefixLen = lower.hasPrefix("insert:") ? 7 : 5
            let pair = String(trimmed.dropFirst(prefixLen)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            if let eq = pair.firstIndex(of: "=") {
                let arrayKey = String(pair[pair.startIndex..<eq]).trimmingCharacters(in: .whitespaces)
                let payload = String(pair[pair.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                if !arrayKey.isEmpty && !payload.isEmpty {
                    return .insertItem(arrayKey: arrayKey, payload: payload)
                }
            }
        }

        // 10. Remove / Delete Item from Array (e.g. remove: tasks[task.id], delete: tasks[0], remove: tags = "Swift")
        if lower.hasPrefix("remove:") || lower.hasPrefix("delete:") {
            let prefixLen = lower.hasPrefix("remove:") ? 7 : 7
            let rem = String(trimmed.dropFirst(prefixLen)).trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            if let bracketOpen = rem.firstIndex(of: "["), let bracketClose = rem.lastIndex(of: "]"), bracketClose > bracketOpen {
                let arrayKey = String(rem[rem.startIndex..<bracketOpen]).trimmingCharacters(in: .whitespaces)
                let match = String(rem[rem.index(after: bracketOpen)..<bracketClose]).trimmingCharacters(in: .whitespaces)
                if !arrayKey.isEmpty && !match.isEmpty {
                    return .removeItem(arrayKey: arrayKey, match: match)
                }
            } else if let eq = rem.firstIndex(of: "=") {
                let arrayKey = String(rem[rem.startIndex..<eq]).trimmingCharacters(in: .whitespaces)
                let match = String(rem[rem.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                if !arrayKey.isEmpty && !match.isEmpty {
                    return .removeItem(arrayKey: arrayKey, match: match)
                }
            } else if let parenOpen = rem.firstIndex(of: "("), let parenClose = rem.lastIndex(of: ")"), parenClose > parenOpen {
                let arrayKey = String(rem[rem.startIndex..<parenOpen]).trimmingCharacters(in: .whitespaces)
                let match = String(rem[rem.index(after: parenOpen)..<parenClose]).trimmingCharacters(in: .whitespaces)
                if !arrayKey.isEmpty && !match.isEmpty {
                    return .removeItem(arrayKey: arrayKey, match: match)
                }
            }
        }

        // 11. Bare event fallback if permitted
        if allowBareEvent {
            return .event(name: trimmed)
        }

        return nil
    }

    private static func makeURLTrigger(from urlString: String) -> MarkdownAction.ActionTrigger? {
        if urlString.contains("{{") {
            return .openURLTemplate(template: urlString)
        }
        guard let url = URL(string: urlString) else { return nil }
        return .openURL(url: url)
    }
}
