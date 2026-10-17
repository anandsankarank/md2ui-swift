//
//  MarkdownArithmeticEvaluator.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/17/26.
//

import Foundation

/// A high-performance, zero-dependency recursive descent evaluator for arithmetic, conditional,
/// and case expressions used in inline data interpolation `{{ expr | format }}` and `@key(...)` bindings.
///
/// Supports:
/// - Addition (`+`)
/// - Subtraction (`-`, and unary negation `-x`)
/// - Multiplication (`*`)
/// - Division (`/`, safe against division-by-zero)
/// - Modulo (`%` infix and `mod` keyword, e.g. `count % 5`, `step mod 3`)
/// - Percentage (postfix `%`, e.g. `subtotal * 8.25%`, `price * 15%`, `100 * 50%`)
/// - Comparison operators (`==`, `!=`, `<`, `<=`, `>`, `>=`)
/// - Ternary conditional expressions (`condition ? trueVal : falseVal`)
/// - Case / switch functions:
///     - `case(subject, match1: val1, match2: val2, ..., defaultVal)`
///     - `case(subject, match1, val1, match2, val2, ..., defaultVal)`
///     - `case(cond1, val1, cond2, val2, ..., defaultVal)`
/// - Grouping parentheses (`(`, `)`)
/// - String literals (`'...'`, `"..."`) and bare identifiers
/// - Dynamic state variable resolution (including recursive resolution of expression variables)
public enum MarkdownArithmeticEvaluator: Sendable {

    /// Evaluates an arithmetic or case expression string against the provided Markdown variable state dictionary.
    /// Returns `nil` if the expression is not a valid expression or cannot be parsed as a numeric value.
    public static func evaluate(_ expr: String, state: [String: MarkdownVariable]) -> Double? {
        let trimmed = expr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // If it's a state variable whose value is itself an expression, evaluate that variable's value!
        if let variable = state[trimmed] ?? state.first(where: { $0.key.caseInsensitiveCompare(trimmed) == .orderedSame })?.value {
            let str = variable.stringValue
            if hasArithmeticOperators(str) {
                return evaluate(str, state: state)
            } else if let d = variable.doubleValue {
                return d
            }
        }

        // If it does not contain arithmetic or conditional operators, only parse if it is a pure numeric literal.
        if !hasArithmeticOperators(trimmed) {
            return Double(trimmed)
        }

        let tokens = tokenize(trimmed)
        guard !tokens.isEmpty else { return nil }

        var pos = 0
        guard let result = parseExpression(tokens, pos: &pos, state: state) else {
            return nil
        }
        guard pos == tokens.count else { return nil }
        return result.numericValue
    }

    /// Evaluates an expression string against state and returns the resulting string value.
    public static func evaluateString(_ expr: String, state: [String: MarkdownVariable]) -> String? {
        let trimmed = expr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let variable = state[trimmed] ?? state.first(where: { $0.key.caseInsensitiveCompare(trimmed) == .orderedSame })?.value {
            let str = variable.stringValue
            if hasArithmeticOperators(str) {
                return evaluateString(str, state: state)
            } else {
                return nil
            }
        }

        if !hasArithmeticOperators(trimmed) {
            return nil
        }

        let tokens = tokenize(trimmed)
        guard !tokens.isEmpty else { return nil }

        var pos = 0
        guard let result = parseExpression(tokens, pos: &pos, state: state) else {
            return nil
        }
        guard pos == tokens.count else { return nil }
        return result.stringValue
    }

    /// Checks whether an expression string contains arithmetic, conditional, or case operators/keywords.
    public static func hasArithmeticOperators(_ expr: String) -> Bool {
        let lower = expr.lowercased()
        if lower.contains("+") || lower.contains("-") || lower.contains("*") || lower.contains("/") || lower.contains("%") {
            return true
        }
        if lower.contains(" mod ") || lower.hasPrefix("mod ") || lower.hasSuffix(" mod") {
            return true
        }
        if lower.contains("case(") || lower.contains("switch(") || lower.contains("round(") || lower.contains("floor(") || lower.contains("ceil(") || lower.contains("abs(") {
            return true
        }
        if lower.contains("?") && lower.contains(":") {
            return true
        }
        if lower.contains("==") || lower.contains("!=") || lower.contains("<=") || lower.contains(">=") {
            return true
        }
        if lower.contains("(") && lower.contains(")") {
            return true
        }
        if lower.contains(".count") || lower.contains(".length") || lower.contains(".completedcount") || lower.contains(".pendingcount") {
            return true
        }
        return false
    }

    // MARK: - Token Types

    private enum Token: Equatable {
        case number(Double)
        case string(String)
        case identifier(String)
        case plus
        case minus
        case multiply
        case divide
        case modulo
        case percent // Postfix %
        case openParen
        case closeParen
        case questionMark
        case colon
        case comma
        case equals
        case notEquals
        case lessThan
        case lessThanOrEqual
        case greaterThan
        case greaterThanOrEqual
    }

    // MARK: - Internal Evaluated Value

    private enum EvalValue: Equatable {
        case number(Double)
        case string(String)
        case bool(Bool)

        var doubleValue: Double {
            switch self {
            case .number(let d): return d
            case .string(let s): return Double(s) ?? 0.0
            case .bool(let b): return b ? 1.0 : 0.0
            }
        }

        var numericValue: Double? {
            switch self {
            case .number(let d): return d
            case .string(let s): return Double(s)
            case .bool: return nil
            }
        }

        var stringValue: String {
            switch self {
            case .number(let d):
                if d.truncatingRemainder(dividingBy: 1) == 0 {
                    return String(Int(d))
                }
                return String(d)
            case .string(let s): return s
            case .bool(let b): return b ? "true" : "false"
            }
        }

        var isTruthy: Bool {
            switch self {
            case .number(let d): return d != 0.0
            case .string(let s): return !s.isEmpty && s != "false" && s != "0"
            case .bool(let b): return b
            }
        }
    }

    private static func valuesEqual(_ a: EvalValue, _ b: EvalValue) -> Bool {
        switch (a, b) {
        case (.number(let n1), .number(let n2)):
            return abs(n1 - n2) < 1e-9
        case (.bool(let b1), .bool(let b2)):
            return b1 == b2
        default:
            let s1 = a.stringValue.trimmingCharacters(in: .whitespaces)
            let s2 = b.stringValue.trimmingCharacters(in: .whitespaces)
            if let d1 = Double(s1), let d2 = Double(s2) {
                return abs(d1 - d2) < 1e-9
            }
            return s1.caseInsensitiveCompare(s2) == .orderedSame
        }
    }

    // MARK: - Tokenizer

    private static func tokenize(_ input: String) -> [Token] {
        var tokens: [Token] = []
        let chars = Array(input)
        var i = 0

        while i < chars.count {
            let c = chars[i]

            if c.isWhitespace {
                i += 1
                continue
            }

            if c == "(" {
                tokens.append(.openParen)
                i += 1
                continue
            }

            if c == ")" {
                tokens.append(.closeParen)
                i += 1
                continue
            }

            if c == "?" {
                tokens.append(.questionMark)
                i += 1
                continue
            }

            if c == ":" {
                tokens.append(.colon)
                i += 1
                continue
            }

            if c == "," {
                tokens.append(.comma)
                i += 1
                continue
            }

            if c == "+" {
                tokens.append(.plus)
                i += 1
                continue
            }

            if c == "-" {
                tokens.append(.minus)
                i += 1
                continue
            }

            if c == "*" {
                tokens.append(.multiply)
                i += 1
                continue
            }

            if c == "/" {
                tokens.append(.divide)
                i += 1
                continue
            }

            if c == "=" {
                if i + 1 < chars.count && chars[i + 1] == "=" {
                    tokens.append(.equals)
                    i += 2
                } else {
                    tokens.append(.equals)
                    i += 1
                }
                continue
            }

            if c == "!" {
                if i + 1 < chars.count && chars[i + 1] == "=" {
                    tokens.append(.notEquals)
                    i += 2
                    continue
                }
            }

            if c == "<" {
                if i + 1 < chars.count && chars[i + 1] == "=" {
                    tokens.append(.lessThanOrEqual)
                    i += 2
                } else {
                    tokens.append(.lessThan)
                    i += 1
                }
                continue
            }

            if c == ">" {
                if i + 1 < chars.count && chars[i + 1] == "=" {
                    tokens.append(.greaterThanOrEqual)
                    i += 2
                } else {
                    tokens.append(.greaterThan)
                    i += 1
                }
                continue
            }

            if c == "%" {
                var nextNonWs = i + 1
                while nextNonWs < chars.count && chars[nextNonWs].isWhitespace {
                    nextNonWs += 1
                }

                let isAtEnd = (nextNonWs >= chars.count)
                let isFollowedByOperator = !isAtEnd && (
                    chars[nextNonWs] == "+" || chars[nextNonWs] == "-" ||
                    chars[nextNonWs] == "*" || chars[nextNonWs] == "/" ||
                    chars[nextNonWs] == ")" || chars[nextNonWs] == "|" ||
                    chars[nextNonWs] == "%" || chars[nextNonWs] == "," ||
                    chars[nextNonWs] == "?" || chars[nextNonWs] == ":"
                )

                if isAtEnd || isFollowedByOperator {
                    tokens.append(.percent)
                } else {
                    tokens.append(.modulo)
                }
                i += 1
                continue
            }

            // String literals: '...' or "..."
            if c == "'" || c == "\"" {
                let quote = c
                i += 1
                var str = ""
                while i < chars.count && chars[i] != quote {
                    if chars[i] == "\\" && i + 1 < chars.count {
                        i += 1
                        str.append(chars[i])
                    } else {
                        str.append(chars[i])
                    }
                    i += 1
                }
                if i < chars.count && chars[i] == quote {
                    i += 1
                }
                tokens.append(.string(str))
                continue
            }

            // Numeric literal
            if c.isNumber || (c == "." && i + 1 < chars.count && chars[i + 1].isNumber) {
                var numStr = ""
                var hasDot = false
                while i < chars.count && (chars[i].isNumber || (chars[i] == "." && !hasDot)) {
                    if chars[i] == "." { hasDot = true }
                    numStr.append(chars[i])
                    i += 1
                }
                if let val = Double(numStr) {
                    tokens.append(.number(val))
                }
                continue
            }

            // Identifier or keyword
            if c.isLetter || c == "_" || c == "$" {
                var ident = ""
                while i < chars.count && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "." || chars[i] == "$" || chars[i] == "[" || chars[i] == "]" || (ident.contains("[") && chars[i] == "-")) {
                    ident.append(chars[i])
                    i += 1
                }
                if ident.lowercased() == "mod" {
                    tokens.append(.modulo)
                } else {
                    tokens.append(.identifier(ident))
                }
                continue
            }

            // Unknown character, advance
            i += 1
        }

        return tokens
    }

    // MARK: - Recursive Descent Parser & Evaluator

    // expr := ternary
    private static func parseExpression(_ tokens: [Token], pos: inout Int, state: [String: MarkdownVariable]) -> EvalValue? {
        parseTernary(tokens, pos: &pos, state: state)
    }

    // ternary := comparison ( '?' expression ':' ternary )?
    private static func parseTernary(_ tokens: [Token], pos: inout Int, state: [String: MarkdownVariable]) -> EvalValue? {
        guard let condition = parseComparison(tokens, pos: &pos, state: state) else { return nil }

        if pos < tokens.count && tokens[pos] == .questionMark {
            pos += 1
            guard let trueVal = parseExpression(tokens, pos: &pos, state: state) else { return nil }
            guard pos < tokens.count && tokens[pos] == .colon else { return nil }
            pos += 1
            guard let falseVal = parseTernary(tokens, pos: &pos, state: state) else { return nil }
            return condition.isTruthy ? trueVal : falseVal
        }

        return condition
    }

    // comparison := additive ( ( '==' | '!=' | '<' | '<=' | '>' | '>=' ) additive )*
    private static func parseComparison(_ tokens: [Token], pos: inout Int, state: [String: MarkdownVariable]) -> EvalValue? {
        guard var left = parseAdditive(tokens, pos: &pos, state: state) else { return nil }

        while pos < tokens.count {
            let op = tokens[pos]
            switch op {
            case .equals:
                pos += 1
                guard let right = parseAdditive(tokens, pos: &pos, state: state) else { return nil }
                left = .bool(valuesEqual(left, right))
            case .notEquals:
                pos += 1
                guard let right = parseAdditive(tokens, pos: &pos, state: state) else { return nil }
                left = .bool(!valuesEqual(left, right))
            case .lessThan:
                pos += 1
                guard let right = parseAdditive(tokens, pos: &pos, state: state) else { return nil }
                left = .bool(left.doubleValue < right.doubleValue)
            case .lessThanOrEqual:
                pos += 1
                guard let right = parseAdditive(tokens, pos: &pos, state: state) else { return nil }
                left = .bool(left.doubleValue <= right.doubleValue)
            case .greaterThan:
                pos += 1
                guard let right = parseAdditive(tokens, pos: &pos, state: state) else { return nil }
                left = .bool(left.doubleValue > right.doubleValue)
            case .greaterThanOrEqual:
                pos += 1
                guard let right = parseAdditive(tokens, pos: &pos, state: state) else { return nil }
                left = .bool(left.doubleValue >= right.doubleValue)
            default:
                return left
            }
        }

        return left
    }

    // additive := multiplicative ( ('+' | '-') multiplicative )*
    private static func parseAdditive(_ tokens: [Token], pos: inout Int, state: [String: MarkdownVariable]) -> EvalValue? {
        guard var left = parseMultiplicative(tokens, pos: &pos, state: state) else { return nil }

        while pos < tokens.count {
            if tokens[pos] == .plus {
                pos += 1
                guard let right = parseMultiplicative(tokens, pos: &pos, state: state) else { return nil }
                guard let l = left.numericValue, let r = right.numericValue else { return nil }
                left = .number(l + r)
            } else if tokens[pos] == .minus {
                pos += 1
                guard let right = parseMultiplicative(tokens, pos: &pos, state: state) else { return nil }
                guard let l = left.numericValue, let r = right.numericValue else { return nil }
                left = .number(l - r)
            } else {
                break
            }
        }

        return left
    }

    // multiplicative := unary ( ('*' | '/' | '%' | 'mod') unary )*
    private static func parseMultiplicative(_ tokens: [Token], pos: inout Int, state: [String: MarkdownVariable]) -> EvalValue? {
        guard var left = parseUnary(tokens, pos: &pos, state: state) else { return nil }

        while pos < tokens.count {
            if tokens[pos] == .multiply {
                pos += 1
                guard let right = parseUnary(tokens, pos: &pos, state: state) else { return nil }
                guard let l = left.numericValue, let r = right.numericValue else { return nil }
                left = .number(l * r)
            } else if tokens[pos] == .divide {
                pos += 1
                guard let right = parseUnary(tokens, pos: &pos, state: state) else { return nil }
                guard let l = left.numericValue, let r = right.numericValue else { return nil }
                left = .number(r == 0 ? 0.0 : l / r)
            } else if tokens[pos] == .modulo {
                pos += 1
                guard let right = parseUnary(tokens, pos: &pos, state: state) else { return nil }
                guard let l = left.numericValue, let r = right.numericValue else { return nil }
                left = .number(r == 0 ? 0.0 : l.truncatingRemainder(dividingBy: r))
            } else {
                break
            }
        }

        return left
    }

    // unary := ( '+' | '-' ) unary | primary
    private static func parseUnary(_ tokens: [Token], pos: inout Int, state: [String: MarkdownVariable]) -> EvalValue? {
        guard pos < tokens.count else { return nil }

        if tokens[pos] == .plus {
            pos += 1
            guard let val = parseUnary(tokens, pos: &pos, state: state), let n = val.numericValue else { return nil }
            return .number(n)
        } else if tokens[pos] == .minus {
            pos += 1
            guard let val = parseUnary(tokens, pos: &pos, state: state), let n = val.numericValue else { return nil }
            return .number(-n)
        }

        return parsePrimary(tokens, pos: &pos, state: state)
    }

    // primary := ( NUMBER | STRING | CASE_CALL | IDENTIFIER ) ('%')? | '(' expression ')' ('%')?
    private static func parsePrimary(_ tokens: [Token], pos: inout Int, state: [String: MarkdownVariable]) -> EvalValue? {
        guard pos < tokens.count else { return nil }

        var result: EvalValue? = nil

        switch tokens[pos] {
        case .number(let n):
            result = .number(n)
            pos += 1

        case .string(let s):
            result = .string(s)
            pos += 1

        case .identifier(let name):
            let lower = name.lowercased()
            // Check for case(...) or switch(...) function call
            if (lower == "case" || lower == "switch") && pos + 1 < tokens.count && tokens[pos + 1] == .openParen {
                result = parseCaseCall(tokens, pos: &pos, state: state)
            } else if (lower == "round" || lower == "floor" || lower == "ceil" || lower == "abs") && pos + 1 < tokens.count && tokens[pos + 1] == .openParen {
                pos += 2 // consume name and (
                if let inner = parseExpression(tokens, pos: &pos, state: state) {
                    if pos < tokens.count && tokens[pos] == .closeParen {
                        pos += 1
                        let d = inner.doubleValue
                        switch lower {
                        case "round": result = .number(round(d))
                        case "floor": result = .number(floor(d))
                        case "ceil": result = .number(ceil(d))
                        case "abs": result = .number(abs(d))
                        default: result = .number(d)
                        }
                    }
                }
            } else if (lower == "count" || lower == "length") && pos + 1 < tokens.count && tokens[pos + 1] == .openParen {
                pos += 2 // consume name and (
                if pos < tokens.count, case .identifier(let targetName) = tokens[pos] {
                    pos += 1
                    if pos < tokens.count && tokens[pos] == .closeParen {
                        pos += 1
                        if let variable = state[targetName] ?? state.first(where: { $0.key.caseInsensitiveCompare(targetName) == .orderedSame })?.value {
                            switch variable {
                            case .array(let a): result = .number(Double(a.count))
                            case .string(let s): result = .number(Double(s.count))
                            case .object(let o): result = .number(Double(o.count))
                            default: result = .number(0)
                            }
                        } else {
                            result = .number(0)
                        }
                    }
                }
            } else if lower.hasSuffix(".count") || lower.hasSuffix(".length") {
                let suffixLen = lower.hasSuffix(".count") ? 6 : 7
                let arrKey = String(name.dropLast(suffixLen))
                if let variable = state[arrKey] ?? state.first(where: { $0.key.caseInsensitiveCompare(arrKey) == .orderedSame })?.value {
                    switch variable {
                    case .array(let a): result = .number(Double(a.count))
                    case .string(let s): result = .number(Double(s.count))
                    case .object(let o): result = .number(Double(o.count))
                    default: result = .number(0)
                    }
                } else {
                    result = .number(0)
                }
                pos += 1
            } else if lower.hasSuffix(".completedcount") {
                let arrKey = String(name.dropLast(15))
                if let variable = state[arrKey] ?? state.first(where: { $0.key.caseInsensitiveCompare(arrKey) == .orderedSame })?.value,
                   case .array(let items) = variable {
                    let c = items.filter { item in
                        if case .object(let dict) = item {
                            if let v = dict["isCompleted"] ?? dict["completed"] ?? dict["done"] ?? dict["isDone"] {
                                return v.boolValue == true
                            }
                        }
                        return false
                    }.count
                    result = .number(Double(c))
                } else {
                    result = .number(0)
                }
                pos += 1
            } else if lower.hasSuffix(".pendingcount") {
                let arrKey = String(name.dropLast(13))
                if let variable = state[arrKey] ?? state.first(where: { $0.key.caseInsensitiveCompare(arrKey) == .orderedSame })?.value,
                   case .array(let items) = variable {
                    let c = items.filter { item in
                        if case .object(let dict) = item {
                            if let v = dict["isCompleted"] ?? dict["completed"] ?? dict["done"] ?? dict["isDone"] {
                                return v.boolValue == false
                            }
                            return true
                        }
                        return false
                    }.count
                    result = .number(Double(c))
                } else {
                    result = .number(0)
                }
                pos += 1
            } else if name.contains("[") && name.contains("]"),
                      let pathVal = MarkdownArrayActionEngine.resolvePath(key: name, state: state) {
                if let d = pathVal.doubleValue {
                    result = .number(d)
                } else if case .bool(let b) = pathVal {
                    result = .bool(b)
                } else {
                    result = .string(pathVal.stringValue)
                }
                pos += 1
            } else if let variable = state[name] ?? state.first(where: { $0.key.caseInsensitiveCompare(name) == .orderedSame })?.value {
                let str = variable.stringValue
                // If the state variable's string value is itself an expression, evaluate it dynamically!
                if hasArithmeticOperators(str) || str.lowercased().contains("case(") {
                    let innerTokens = tokenize(str)
                    var innerPos = 0
                    if !innerTokens.isEmpty, let innerResult = parseExpression(innerTokens, pos: &innerPos, state: state) {
                        result = innerResult
                    } else if let d = variable.doubleValue {
                        result = .number(d)
                    } else {
                        result = .string(str)
                    }
                } else if case .number(let d) = variable {
                    result = .number(d)
                } else if case .bool(let b) = variable {
                    result = .bool(b)
                } else if let d = variable.doubleValue {
                    result = .number(d)
                } else {
                    result = .string(str)
                }
                pos += 1
            } else if let d = Double(name) {
                result = .number(d)
                pos += 1
            } else {
                // Unquoted string identifier (e.g. shipExpress, shipSameDay)
                result = .string(name)
                pos += 1
            }

        case .openParen:
            pos += 1
            guard let inner = parseExpression(tokens, pos: &pos, state: state) else { return nil }
            guard pos < tokens.count && tokens[pos] == .closeParen else { return nil }
            pos += 1
            result = inner

        default:
            return nil
        }

        guard var value = result else { return nil }

        // Check for postfix percentage operator (e.g. 15%, (a+b)%)
        while pos < tokens.count && tokens[pos] == .percent {
            value = .number(value.doubleValue * 0.01)
            pos += 1
        }

        return value
    }

    // MARK: - Case Function Parser
    // Supports:
    // 1. case(subject, match1: val1, match2: val2, ..., defaultVal)
    // 2. case(subject, match1, val1, match2, val2, ..., defaultVal)
    // 3. case(cond1, val1, cond2, val2, ..., defaultVal)
    private static func parseCaseCall(_ tokens: [Token], pos: inout Int, state: [String: MarkdownVariable]) -> EvalValue? {
        pos += 2 // Consume "case" and "("
        var args: [EvalValue] = []

        while pos < tokens.count && tokens[pos] != .closeParen {
            // Skip optional "default:" prefix
            if case .identifier(let id) = tokens[pos], id.lowercased() == "default",
               pos + 1 < tokens.count && tokens[pos + 1] == .colon {
                pos += 2
            }

            guard let arg = parseTernary(tokens, pos: &pos, state: state) else { return nil }
            args.append(arg)

            // Optional colon after match label, e.g. case(shippingOption, shipExpress: 15.00, ...)
            if pos < tokens.count && tokens[pos] == .colon {
                pos += 1
                guard let valArg = parseTernary(tokens, pos: &pos, state: state) else { return nil }
                args.append(valArg)
            }

            if pos < tokens.count && tokens[pos] == .comma {
                pos += 1
            } else {
                break
            }
        }

        guard pos < tokens.count && tokens[pos] == .closeParen else { return nil }
        pos += 1

        guard !args.isEmpty else { return nil }

        // Determine if condition-based or subject-based:
        // If args[0] is .bool, evaluate as condition-based: case(cond1, val1, cond2, val2, default)
        if case .bool = args[0] {
            var i = 0
            while i + 1 < args.count {
                if args[i].isTruthy {
                    return args[i + 1]
                }
                i += 2
            }
            if i < args.count {
                return args[i]
            }
            return .number(0.0)
        }

        // Subject-based: args[0] is subject, then pairs of (match, val), with optional trailing default
        let subject = args[0]
        var i = 1
        while i + 1 < args.count {
            if valuesEqual(subject, args[i]) {
                return args[i + 1]
            }
            i += 2
        }
        if i < args.count {
            return args[i]
        }
        return .number(0.0)
    }
}
