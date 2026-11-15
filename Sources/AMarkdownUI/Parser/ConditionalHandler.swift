//
//  ConditionalHandler.swift
//  MarkdownUI
//
import Foundation

private enum ConditionalPhase: Equatable {
    case trueView
    case falseView
    case caseHeader(value: String, delay: Double?, target: String?, announcement: String?)
    case caseBody(value: String, delay: Double?, target: String?, announcement: String?)
    case defaultBody
}

private struct ActiveConditional {
    let id: String
    let exprString: String
    let isSwitch: Bool
    var phase: ConditionalPhase
    var binaryAnnouncement: String? = nil
}


// Line handler for ||| conditional and switch fences.
//
// 1. Binary Conditional:
// ||| condition-expression   — opens a conditional block
//   [content when true]      — shown when condition evaluates to true
//   else:                    — separates true/false zones (optional)
//   [content when false]     — shown when condition evaluates to false
// |||                        — closes the conditional block
//
// 2. Multi-state Switch:
// ||| switch variableName
// case idle:
//   [content for idle]
// case connecting:
//   after: 2s -> waiting
//   [content for connecting]
// case waiting:
//   after: 3s -> connected
//   [content for waiting]
// case connected:
//   [content for connected]
// default:
//   [fallback content]
// |||
final class ConditionalHandler: MarkdownLineHandler, MarkdownFinalizableHandler, MarkdownResettableHandler {
    unowned let parser: any MarkdownParserContext
    private var condStack: [ActiveConditional] = []
    private var nextCondId: Int = 0

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() {
        condStack = []
        nextCondId = 0
    }

    func finalize() {
        while !condStack.isEmpty {
            closeCurrentItem(condStack.removeLast())
        }
    }

    func handle(line: String, trimmed: String) -> Bool {
        if trimmed == "|||" {
            guard !condStack.isEmpty else { return false }
            closeCurrentItem(condStack.removeLast())
            return true
        }

        if trimmed.hasPrefix("|||"), trimmed.count > 3 {
            let expr = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            guard !expr.isEmpty else { return false }
            let lowerExpr = expr.lowercased()

            // Support `||| else` or `||| else:` as the false branch of the active conditional
            if (lowerExpr == "else" || lowerExpr == "else:"),
               let last = condStack.last, !last.isSwitch, last.phase == .trueView {
                parser.closeImplicitBlocks()
                let id = last.id
                parser.emitEnd(.conditionalTrue(id: id))
                parser.emitStart(.conditionalFalse(id: id))
                condStack[condStack.count - 1].phase = .falseView
                return true
            }

            // Support `||| else if <expr>` or `||| elif <expr>` by closing the previous branch
            if lowerExpr.hasPrefix("else if ") || lowerExpr.hasPrefix("elif ") {
                let prefixLen = lowerExpr.hasPrefix("else if ") ? 8 : 5
                let stripped = String(expr.dropFirst(prefixLen)).trimmingCharacters(in: .whitespaces)
                if !condStack.isEmpty, !condStack[condStack.count - 1].isSwitch {
                    closeCurrentItem(condStack.removeLast())
                }
                guard !stripped.isEmpty else { return false }
                return handleOpen(exprString: stripped)
            }

            // Support chained mutually-exclusive `||| @var == "a"` ... `||| @var == "b"` ... `|||`
            if let last = condStack.last, !last.isSwitch, last.phase == .trueView,
               Self.isSameVariableEqualityChain(last.exprString, expr) {
                closeCurrentItem(condStack.removeLast())
            }

            return handleOpen(exprString: expr)
        }

        if !condStack.isEmpty { return handleInFence(trimmed: trimmed) }
        return false
    }

    private func handleOpen(exprString: String) -> Bool {
        parser.closeImplicitBlocks()
        nextCondId += 1
        let id = "cond-\(nextCondId)"
        let isSwitch = exprString.lowercased().hasPrefix("switch ")

        var cleanExpr = exprString
        var inlineAnnounce: String? = nil
        if let bracketOpen = exprString.firstIndex(of: "["), let bracketClose = exprString.lastIndex(of: "]"), bracketOpen < bracketClose {
            let attrContent = String(exprString[exprString.index(after: bracketOpen)..<bracketClose]).trimmingCharacters(in: .whitespaces)
            let lowerAttr = attrContent.lowercased()
            if lowerAttr.hasPrefix("announce:") || lowerAttr.hasPrefix("accessibility:") {
                let colon = attrContent.firstIndex(of: ":")!
                inlineAnnounce = String(attrContent[attrContent.index(after: colon)...]).trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                cleanExpr = String(exprString[..<bracketOpen]).trimmingCharacters(in: .whitespaces)
            }
        }

        parser.emitStart(.conditional(id: id, exprString: cleanExpr, announcement: inlineAnnounce))

        if isSwitch {
            condStack.append(ActiveConditional(
                id: id,
                exprString: cleanExpr,
                isSwitch: true,
                phase: .caseHeader(value: "", delay: nil, target: nil, announcement: nil),
                binaryAnnouncement: inlineAnnounce
            ))
        } else {
            parser.emitStart(.conditionalTrue(id: id))
            condStack.append(ActiveConditional(
                id: id,
                exprString: cleanExpr,
                isSwitch: false,
                phase: .trueView,
                binaryAnnouncement: inlineAnnounce
            ))
        }
        return true
    }

    private func handleInFence(trimmed: String) -> Bool {
        guard !condStack.isEmpty else { return false }
        let index = condStack.count - 1
        let item = condStack[index]

        if item.isSwitch {
            return handleSwitchInFence(trimmed: trimmed, index: index)
        } else {
            let lower = trimmed.lowercased()
            if lower.hasPrefix("announce:") || lower.hasPrefix("accessibility:") {
                let colon = trimmed.firstIndex(of: ":")!
                let text = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                condStack[index].binaryAnnouncement = text
                return true
            }
            if item.phase == .trueView, (trimmed == "else:" || trimmed == "else") {
                parser.closeImplicitBlocks()
                let id = item.id
                parser.emitEnd(.conditionalTrue(id: id))
                parser.emitStart(.conditionalFalse(id: id))
                condStack[index].phase = .falseView
                return true
            }
            return false
        }
    }

    private static func isSameVariableEqualityChain(_ prevExpr: String, _ nextExpr: String) -> Bool {
        guard !prevExpr.contains("{{"), !nextExpr.contains("{{") else { return false }
        guard let v1 = extractEqualityVariable(prevExpr),
              let v2 = extractEqualityVariable(nextExpr) else { return false }
        return v1 == v2
    }

    private static func extractEqualityVariable(_ expr: String) -> String? {
        guard let eqIdx = expr.range(of: "==") else { return nil }
        var lhs = String(expr[..<eqIdx.lowerBound]).trimmingCharacters(in: .whitespaces)
        if lhs.hasPrefix("@") { lhs = String(lhs.dropFirst()).trimmingCharacters(in: .whitespaces) }
        guard !lhs.isEmpty, lhs.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." }) else {
            return nil
        }
        return lhs
    }

    private func handleSwitchInFence(trimmed: String, index: Int) -> Bool {
        let item = condStack[index]

        // Check for `case <value>:`
        if trimmed.lowercased().hasPrefix("case ") {
            closeActiveSwitchBranch(item)

            var raw = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            if raw.hasSuffix(":") { raw = String(raw.dropLast()).trimmingCharacters(in: .whitespaces) }

            var caseVal = raw
            var inlineDelay: Double? = nil
            var inlineTarget: String? = nil
            var inlineAnnounce: String? = nil

            if let bracketOpen = raw.firstIndex(of: "["), let bracketClose = raw.firstIndex(of: "]"), bracketOpen < bracketClose {
                caseVal = String(raw[..<bracketOpen]).trimmingCharacters(in: .whitespaces)
                let inside = String(raw[raw.index(after: bracketOpen)..<bracketClose]).trimmingCharacters(in: .whitespaces)
                let trans = Self.extractTransition(from: inside)
                inlineDelay = trans.delay
                inlineTarget = trans.target
                inlineAnnounce = trans.announcement
            }

            condStack[index].phase = .caseHeader(value: caseVal, delay: inlineDelay, target: inlineTarget, announcement: inlineAnnounce)
            return true
        }

        // Check for `default:`
        if trimmed == "default:" || trimmed == "default" {
            closeActiveSwitchBranch(item)
            parser.closeImplicitBlocks()
            parser.emitStart(.conditionalDefault(id: item.id))
            condStack[index].phase = .defaultBody
            return true
        }

        // Check for attributes in caseHeader: `after: ...`, `transition: ...`, `announce: ...`, `accessibility: ...`
        if case .caseHeader(let val, let curDelay, let curTarget, let curAnnounce) = item.phase {
            let lower = trimmed.lowercased()
            if lower.hasPrefix("after:") || lower.hasPrefix("transition:") {
                let trans = Self.extractTransition(from: trimmed)
                let delay = trans.delay ?? curDelay
                let target = trans.target ?? curTarget
                let announce = trans.announcement ?? curAnnounce
                condStack[index].phase = .caseHeader(value: val, delay: delay, target: target, announcement: announce)
                return true
            }

            if lower.hasPrefix("announce:") || lower.hasPrefix("accessibility:") {
                let colonIdx = trimmed.firstIndex(of: ":")!
                let text = String(trimmed[trimmed.index(after: colonIdx)...])
                    .trimmingCharacters(in: .whitespaces)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
                condStack[index].phase = .caseHeader(value: val, delay: curDelay, target: curTarget, announcement: text)
                return true
            }

            if trimmed == "---" {
                // Separator ends header phase
                parser.closeImplicitBlocks()
                parser.emitStart(.conditionalCase(value: val, transitionDelay: curDelay, transitionTarget: curTarget, announcement: curAnnounce))
                condStack[index].phase = .caseBody(value: val, delay: curDelay, target: curTarget, announcement: curAnnounce)
                return true
            }

            // First non-attribute line implicitly opens caseBody
            if !val.isEmpty {
                parser.closeImplicitBlocks()
                parser.emitStart(.conditionalCase(value: val, transitionDelay: curDelay, transitionTarget: curTarget, announcement: curAnnounce))
                condStack[index].phase = .caseBody(value: val, delay: curDelay, target: curTarget, announcement: curAnnounce)
                return false // Line must be parsed as block content!
            }
        }

        return false
    }

    private func closeActiveSwitchBranch(_ item: ActiveConditional) {
        switch item.phase {
        case .caseBody(let val, let d, let t, let a):
            parser.closeImplicitBlocks()
            parser.emitEnd(.conditionalCase(value: val, transitionDelay: d, transitionTarget: t, announcement: a))
        case .caseHeader(let val, let d, let t, let a):
            if !val.isEmpty {
                parser.closeImplicitBlocks()
                parser.emitStart(.conditionalCase(value: val, transitionDelay: d, transitionTarget: t, announcement: a))
                parser.emitEnd(.conditionalCase(value: val, transitionDelay: d, transitionTarget: t, announcement: a))
            }
        case .defaultBody:
            parser.closeImplicitBlocks()
            parser.emitEnd(.conditionalDefault(id: item.id))
        default:
            break
        }
    }

    private func closeCurrentItem(_ item: ActiveConditional) {
        if item.isSwitch {
            closeActiveSwitchBranch(item)
        } else {
            switch item.phase {
            case .trueView:
                parser.closeImplicitBlocks()
                parser.emitEnd(.conditionalTrue(id: item.id))
                // Always emit an empty false zone so the accumulator logic stays uniform.
                parser.emitStart(.conditionalFalse(id: item.id))
                parser.emitEnd(.conditionalFalse(id: item.id))
            case .falseView:
                parser.closeImplicitBlocks()
                parser.emitEnd(.conditionalFalse(id: item.id))
            default:
                break
            }
        }
        parser.emitEnd(.conditional(id: item.id, exprString: item.exprString))
    }

    private static func extractTransition(from text: String) -> (delay: Double?, target: String?, announcement: String?) {
        var delay: Double? = nil
        var target: String? = nil
        var announcement: String? = nil

        let items = text.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
        for item in items {
            let lower = item.lowercased()
            if lower.hasPrefix("announce:") || lower.hasPrefix("accessibility:") {
                let colonIdx = item.firstIndex(of: ":")!
                announcement = String(item[item.index(after: colonIdx)...])
                    .trimmingCharacters(in: .whitespaces)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            } else {
                var cleaned = item
                if let colonIdx = cleaned.firstIndex(of: ":") {
                    cleaned = String(cleaned[cleaned.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                }
                let parts = cleaned.split(separator: "->", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                if parts.count == 2 {
                    delay = parseDelay(parts[0])
                    let t = parts[1]
                    target = t.isEmpty ? nil : t
                }
            }
        }
        return (delay, target, announcement)
    }

    private static func parseDelay(_ string: String) -> Double? {
        let lower = string.lowercased().trimmingCharacters(in: .whitespaces)
        if lower.hasSuffix("ms") {
            let numStr = String(lower.dropLast(2)).trimmingCharacters(in: .whitespaces)
            return Double(numStr).map { $0 / 1000.0 }
        } else if lower.hasSuffix("s") {
            let numStr = String(lower.dropLast(1)).trimmingCharacters(in: .whitespaces)
            return Double(numStr)
        } else {
            return Double(lower)
        }
    }
}
