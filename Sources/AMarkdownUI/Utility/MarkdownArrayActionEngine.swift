//
//  MarkdownArrayActionEngine.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/18/26.
//

import Foundation

public enum MarkdownArrayActionEngine: Sendable {

    // MARK: - Dynamic Payload Evaluation

    /// Evaluates a raw payload string against the current state, resolving dynamic functions
    /// (e.g. `UUID()`, `now()`), state variable references (e.g. `newTaskTitle`), literals,
    /// and structured object / array syntax.
    public static func evaluatePayload(_ rawPayload: String, state: [String: MarkdownVariable]) -> MarkdownVariable {
        let trimmed = rawPayload.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .string("") }

        // Object syntax: { key: val, ... }
        if trimmed.hasPrefix("{") && trimmed.hasSuffix("}") {
            let inner = String(trimmed.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            if inner.isEmpty { return .object([:]) }

            let pairs = splitTopLevel(inner, separator: ",")
            var dict: [String: MarkdownVariable] = [:]

            for pair in pairs {
                let trimmedPair = pair.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmedPair.isEmpty else { continue }

                // Split at the first unquoted ':'
                if let colonIdx = firstUnquotedColon(in: trimmedPair) {
                    let key = String(trimmedPair[..<colonIdx])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                    let valStr = String(trimmedPair[trimmedPair.index(after: colonIdx)...])
                        .trimmingCharacters(in: .whitespacesAndNewlines)

                    guard !key.isEmpty else { continue }
                    dict[key] = evaluateSingleValue(valStr, state: state)
                }
            }
            if dict.isEmpty {
                return .string(trimmed)
            }
            return .object(dict)
        }

        // Array syntax: [ val1, val2, ... ]
        if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
            let inner = String(trimmed.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            if inner.isEmpty { return .array([]) }

            let items = splitTopLevel(inner, separator: ",")
            let parsed = items
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .map { evaluatePayload($0, state: state) }
            return .array(parsed)
        }

        return evaluateSingleValue(trimmed, state: state)
    }

    /// Evaluates a single value token (identifier, function, literal, or variable reference).
    private static func evaluateSingleValue(_ token: String, state: [String: MarkdownVariable]) -> MarkdownVariable {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .string("") }

        // Dynamic Functions
        if trimmed.caseInsensitiveCompare("UUID()") == .orderedSame {
            return .string(UUID().uuidString)
        }
        if trimmed.caseInsensitiveCompare("now()") == .orderedSame {
            return .string(ISO8601DateFormatter().string(from: Date()))
        }

        // Booleans
        if trimmed.caseInsensitiveCompare("true") == .orderedSame {
            return .bool(true)
        }
        if trimmed.caseInsensitiveCompare("false") == .orderedSame {
            return .bool(false)
        }

        // Quoted String Literals
        if (trimmed.hasPrefix("\"") && trimmed.hasSuffix("\"") && trimmed.count >= 2) ||
           (trimmed.hasPrefix("'") && trimmed.hasSuffix("'") && trimmed.count >= 2) {
            let rawString = String(trimmed.dropFirst().dropLast())
            let resolved = interpolateVariables(in: rawString, state: state)
            return .string(resolved)
        }

        // Numbers
        if let num = Double(trimmed) {
            return .number(num)
        }

        // Recursive Objects or Arrays
        if (trimmed.hasPrefix("{") && trimmed.hasSuffix("}")) ||
           (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")) {
            return evaluatePayload(trimmed, state: state)
        }

        // State Variable References (e.g. newTaskTitle or $newTaskTitle)
        let stateKey = trimmed.hasPrefix("$") ? String(trimmed.dropFirst()) : trimmed
        if let variable = state[stateKey] ?? state.first(where: { $0.key.caseInsensitiveCompare(stateKey) == .orderedSame })?.value {
            return variable
        }

        // Fallback: literal string
        return .string(trimmed)
    }

    // MARK: - Mutation Operations

    /// Appends an item into the target array, initializing the array if it does not exist.
    public static func insertItem(
        into arrayKey: String,
        payload: String,
        state: inout [String: MarkdownVariable]
    ) {
        let newItem = evaluatePayload(payload, state: state)

        // Validation: Do not allow adding empty strings or objects with empty title/name
        switch newItem {
        case .string(let s):
            if s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return
            }
        case .object(let dict):
            if let title = dict["title"], title.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return
            }
            if let name = dict["name"], name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return
            }
        default:
            break
        }

        if case .array(var arr) = state[arrayKey] {
            arr.append(newItem)
            state[arrayKey] = .array(arr)
        } else if let existing = state[arrayKey] {
            state[arrayKey] = .array([existing, newItem])
        } else {
            state[arrayKey] = .array([newItem])
        }
    }

    /// Removes an item from the target array matching by integer index or item identifier/string value.
    public static func removeItem(
        from arrayKey: String,
        match: String,
        state: inout [String: MarkdownVariable]
    ) {
        let trimmedMatch = match.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        guard !trimmedMatch.isEmpty else { return }

        // Resolve match string if it references a state variable
        let stateKey = trimmedMatch.hasPrefix("$") ? String(trimmedMatch.dropFirst()) : trimmedMatch
        let matchTarget = state[stateKey]?.stringValue ?? trimmedMatch

        guard case .array(var arr) = state[arrayKey] else { return }

        // 1. Numeric index
        if let index = Int(matchTarget), arr.indices.contains(index) {
            arr.remove(at: index)
            state[arrayKey] = .array(arr)
            return
        }

        // 2. Object property or primitive value match
        if let foundIndex = arr.firstIndex(where: { item in
            if case .object(let dict) = item {
                if let id = dict["id"]?.stringValue, id == matchTarget || id == trimmedMatch { return true }
                if let taskId = dict["taskId"]?.stringValue, taskId == matchTarget || taskId == trimmedMatch { return true }
                if let key = dict["key"]?.stringValue, key == matchTarget || key == trimmedMatch { return true }
                return dict.values.contains { $0.stringValue == matchTarget || $0.stringValue == trimmedMatch }
            } else {
                return item.stringValue == matchTarget || item.stringValue == trimmedMatch
            }
        }) {
            arr.remove(at: foundIndex)
            state[arrayKey] = .array(arr)
        }
    }

    /// Updates or toggles an element property in an array via subscript syntax
    /// (e.g. `tasks[task1].isCompleted` or `tasks[0].title` or `tasks[0]`).
    /// Returns `true` if the key was parsed and handled as an array path.
    public static func updatePath(
        key: String,
        value: String?,
        toggle: Bool,
        state: inout [String: MarkdownVariable]
    ) -> Bool {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let bracketOpen = trimmedKey.firstIndex(of: "["),
              let bracketClose = trimmedKey.firstIndex(of: "]"),
              bracketClose > bracketOpen else {
            return false
        }

        let arrayKey = String(trimmedKey[..<bracketOpen]).trimmingCharacters(in: .whitespaces)
        let selector = String(trimmedKey[trimmedKey.index(after: bracketOpen)..<bracketClose]).trimmingCharacters(in: .whitespaces)
        let afterBracket = trimmedKey.index(after: bracketClose)
        let rawSubpath = afterBracket < trimmedKey.endIndex
            ? String(trimmedKey[afterBracket...]).trimmingCharacters(in: CharacterSet(charactersIn: ". "))
            : ""

        guard !arrayKey.isEmpty, case .array(var arr) = state[arrayKey] else {
            return false
        }

        // Resolve selector if it is a state variable reference
        let selectorStateKey = selector.hasPrefix("$") ? String(selector.dropFirst()) : selector
        let resolvedSelector = state[selectorStateKey]?.stringValue ?? selector

        // Locate target index
        var targetIndex: Int?
        if let idx = Int(resolvedSelector), arr.indices.contains(idx) {
            targetIndex = idx
        } else {
            targetIndex = arr.firstIndex(where: { item in
                if case .object(let dict) = item {
                    if let id = dict["id"]?.stringValue, id == resolvedSelector || id == selector { return true }
                    if let taskId = dict["taskId"]?.stringValue, taskId == resolvedSelector || taskId == selector { return true }
                    if let k = dict["key"]?.stringValue, k == resolvedSelector || k == selector { return true }
                    return dict.values.contains { $0.stringValue == resolvedSelector || $0.stringValue == selector }
                } else {
                    return item.stringValue == resolvedSelector || item.stringValue == selector
                }
            })
        }

        guard let idx = targetIndex, arr.indices.contains(idx) else {
            return false
        }

        if toggle {
            if rawSubpath.isEmpty {
                arr[idx].toggle()
            } else if case .object(var dict) = arr[idx] {
                if dict[rawSubpath] != nil {
                    dict[rawSubpath]?.toggle()
                } else {
                    dict[rawSubpath] = .bool(true)
                }
                arr[idx] = .object(dict)
            }
        } else if let value {
            let newVal: MarkdownVariable
            if MarkdownArithmeticEvaluator.hasArithmeticOperators(value),
               let evalResult = MarkdownArithmeticEvaluator.evaluate(value, state: state) {
                newVal = .number(evalResult)
            } else if value.lowercased() == "true" {
                newVal = .bool(true)
            } else if value.lowercased() == "false" {
                newVal = .bool(false)
            } else if let d = Double(value) {
                newVal = .number(d)
            } else if let v = state[value.hasPrefix("$") ? String(value.dropFirst()) : value] {
                newVal = v
            } else {
                newVal = .string(value.trimmingCharacters(in: CharacterSet(charactersIn: "\"'")))
            }

            if rawSubpath.isEmpty {
                arr[idx] = newVal
            } else if case .object(var dict) = arr[idx] {
                dict[rawSubpath] = newVal
                arr[idx] = .object(dict)
            }
        }

        state[arrayKey] = .array(arr)
        return true
    }

    /// Resolves a path expression like `tasks[task1].isCompleted`, `tasks[0].title`, or `user.profile.name` from state.
    public static func resolvePath(key: String, in state: [String: MarkdownVariable]) -> MarkdownVariable? {
        resolvePath(key: key, state: state)
    }

    /// Resolves a path expression like `tasks[task1].isCompleted`, `tasks[0].title`, or `user.profile.name` from state.
    public static func resolvePath(key: String, state: [String: MarkdownVariable]) -> MarkdownVariable? {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let bracketOpen = trimmedKey.firstIndex(of: "["),
              let bracketClose = trimmedKey.firstIndex(of: "]"),
              bracketClose > bracketOpen else {
            // Support dotted object paths without brackets (e.g. `user.profile.name`)
            guard trimmedKey.contains(".") else { return nil }
            let parts = trimmedKey.split(separator: ".").map(String.init)
            guard let first = parts.first,
                  var current = state[first] ?? state.first(where: { $0.key.caseInsensitiveCompare(first) == .orderedSame })?.value else {
                return nil
            }
            for segment in parts.dropFirst() {
                if case .object(let dict) = current,
                   let next = dict[segment] ?? dict.first(where: { $0.key.caseInsensitiveCompare(segment) == .orderedSame })?.value {
                    current = next
                } else {
                    return nil
                }
            }
            return current
        }

        let arrayKey = String(trimmedKey[..<bracketOpen]).trimmingCharacters(in: .whitespaces)
        let selector = String(trimmedKey[trimmedKey.index(after: bracketOpen)..<bracketClose]).trimmingCharacters(in: .whitespaces)
        let afterBracket = trimmedKey.index(after: bracketClose)
        let rawSubpath = afterBracket < trimmedKey.endIndex
            ? String(trimmedKey[afterBracket...]).trimmingCharacters(in: CharacterSet(charactersIn: ". "))
            : ""

        guard !arrayKey.isEmpty, case .array(let arr) = state[arrayKey] ?? state.first(where: { $0.key.caseInsensitiveCompare(arrayKey) == .orderedSame })?.value else {
            return nil
        }

        let selectorStateKey = selector.hasPrefix("$") ? String(selector.dropFirst()) : selector
        let resolvedSelector = state[selectorStateKey]?.stringValue ?? selector

        var targetItem: MarkdownVariable?
        if let idx = Int(resolvedSelector), arr.indices.contains(idx) {
            targetItem = arr[idx]
        } else {
            targetItem = arr.first(where: { item in
                if case .object(let dict) = item {
                    if let id = dict["id"]?.stringValue, id == resolvedSelector || id == selector { return true }
                    if let taskId = dict["taskId"]?.stringValue, taskId == resolvedSelector || taskId == selector { return true }
                    if let k = dict["key"]?.stringValue, k == resolvedSelector || k == selector { return true }
                    return dict.values.contains { $0.stringValue == resolvedSelector || $0.stringValue == selector }
                } else {
                    return item.stringValue == resolvedSelector || item.stringValue == selector
                }
            })
        }

        guard var current = targetItem else { return nil }

        if rawSubpath.isEmpty {
            return current
        }

        let segments = rawSubpath.split(separator: ".").map(String.init)
        for segment in segments {
            if case .object(let dict) = current,
               let next = dict[segment] ?? dict.first(where: { $0.key.caseInsensitiveCompare(segment) == .orderedSame })?.value {
                current = next
            } else {
                return nil
            }
        }
        return current
    }

    // MARK: - Parsing Helpers

    /// Splits a string by a separator character at top-level depth only (ignoring quotes and nested brackets).
    public static func splitTopLevel(_ input: String, separator: Character) -> [String] {
        var results: [String] = []
        var current = ""
        var inSingleQuote = false
        var inDoubleQuote = false
        var braceDepth = 0
        var bracketDepth = 0
        var parenDepth = 0

        for char in input {
            if char == "'" && !inDoubleQuote {
                inSingleQuote.toggle()
                current.append(char)
            } else if char == "\"" && !inSingleQuote {
                inDoubleQuote.toggle()
                current.append(char)
            } else if !inSingleQuote && !inDoubleQuote {
                switch char {
                case "{": braceDepth += 1; current.append(char)
                case "}": braceDepth = max(0, braceDepth - 1); current.append(char)
                case "[": bracketDepth += 1; current.append(char)
                case "]": bracketDepth = max(0, bracketDepth - 1); current.append(char)
                case "(": parenDepth += 1; current.append(char)
                case ")": parenDepth = max(0, parenDepth - 1); current.append(char)
                case separator:
                    if braceDepth == 0 && bracketDepth == 0 && parenDepth == 0 {
                        results.append(current)
                        current = ""
                    } else {
                        current.append(char)
                    }
                default:
                    current.append(char)
                }
            } else {
                current.append(char)
            }
        }

        if !current.isEmpty {
            results.append(current)
        }
        return results
    }

    /// Finds the index of the first unquoted colon `:` at top-level depth.
    private static func firstUnquotedColon(in input: String) -> String.Index? {
        var inSingleQuote = false
        var inDoubleQuote = false
        var braceDepth = 0
        var bracketDepth = 0
        var parenDepth = 0

        for idx in input.indices {
            let char = input[idx]
            if char == "'" && !inDoubleQuote {
                inSingleQuote.toggle()
            } else if char == "\"" && !inSingleQuote {
                inDoubleQuote.toggle()
            } else if !inSingleQuote && !inDoubleQuote {
                switch char {
                case "{": braceDepth += 1
                case "}": braceDepth = max(0, braceDepth - 1)
                case "[": bracketDepth += 1
                case "]": bracketDepth = max(0, bracketDepth - 1)
                case "(": parenDepth += 1
                case ")": parenDepth = max(0, parenDepth - 1)
                case ":":
                    if braceDepth == 0 && bracketDepth == 0 && parenDepth == 0 {
                        return idx
                    }
                default:
                    break
                }
            }
        }
        return nil
    }

    /// Interpolates `${var}` and `{var}` tokens in string literals using current state.
    private static func interpolateVariables(in input: String, state: [String: MarkdownVariable]) -> String {
        var result = input
        for (k, v) in state {
            result = result.replacingOccurrences(of: "${\(k)}", with: v.stringValue)
            result = result.replacingOccurrences(of: "{\(k)}", with: v.stringValue)
        }
        return result
    }
}
