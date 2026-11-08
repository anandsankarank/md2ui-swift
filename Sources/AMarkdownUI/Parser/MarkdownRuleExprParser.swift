//
//  MarkdownRuleExprParser.swift
//  MarkdownUI
//
import Foundation

// Parses `fails-if:` expression strings into MarkdownRuleExpr ASTs.
//
// Grammar (lowest to highest precedence):
//   expr     := or_expr
//   or_expr  := and_expr ( '||' and_expr )*
//   and_expr := unary ( '&&' unary )*
//   unary    := '!' unary | '(' expr ')' | predicate
//
// Predicates (field op value — no spaces within the predicate token):
//   field             truthy: field has a non-empty value
//   field=v           exact string match against literal v
//   field!=v          string mismatch against literal v
//   field=@other      cross-field equality: field's value == other field's value
//   field!=@other     cross-field inequality: field's value != other field's value
//   field=[a,b]       value in set
//   field!=[a,b]      value not in set
//   field~=regex      regex match
//   field~!=regex     regex mismatch
//   field<n / field>n / field<=n / field>=n   numeric comparisons
//   field#=n / field#!=n                      selection-count equals / not-equals
//   field#<n / field#>n / field#<=n / field#>=n  selection-count comparisons
//   field%n=r         integer modulo equals:     (Int(field) % n) == r
//   field%n!=r        integer modulo not-equals: (Int(field) % n) != r
//   true / false      boolean literal (not a field lookup) — typically reached
//                      after a {{boolField}} interpolation substitutes literal text
//
// Field names may use letters, digits, '_', '-', a leading '$' sigil
// (for $loop.* namespace), and '.' separators for nested paths (album.title).
enum MarkdownRuleExprParser {
    private static let cacheLock = NSLock()
    private static nonisolated(unsafe) var parseCache: [String: MarkdownRuleExpr] = [:]

    static func parse(_ input: String, contextField: String? = nil) -> MarkdownRuleExpr? {
        let cacheKey = "\(contextField ?? "")|\(input)"
        cacheLock.lock()
        if let cached = parseCache[cacheKey] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        var lexer = Lexer(input, contextField: contextField)
        let tokens = lexer.tokenize()
        var pos = 0
        let parsed = parseOr(tokens, pos: &pos)
        if let parsed {
            cacheLock.lock()
            if parseCache.count >= 512 {
                parseCache.removeAll(keepingCapacity: true)
            }
            parseCache[cacheKey] = parsed
            cacheLock.unlock()
        }
        return parsed
    }

    // MARK: - Recursive Descent

    private static func parseOr(_ tokens: [Token], pos: inout Int) -> MarkdownRuleExpr? {
        guard var left = parseAnd(tokens, pos: &pos) else { return nil }
        while pos < tokens.count, case .or = tokens[pos] {
            pos += 1
            guard let right = parseAnd(tokens, pos: &pos) else { break }
            left = .or(left, right)
        }
        return left
    }

    private static func parseAnd(_ tokens: [Token], pos: inout Int) -> MarkdownRuleExpr? {
        guard var left = parseUnary(tokens, pos: &pos) else { return nil }
        while pos < tokens.count, case .and = tokens[pos] {
            pos += 1
            guard let right = parseUnary(tokens, pos: &pos) else { break }
            left = .and(left, right)
        }
        return left
    }

    private static func parseUnary(_ tokens: [Token], pos: inout Int) -> MarkdownRuleExpr? {
        if pos < tokens.count, case .not = tokens[pos] {
            pos += 1
            guard let operand = parseUnary(tokens, pos: &pos) else { return nil }
            return .not(operand)
        }
        if pos < tokens.count, case .lparen = tokens[pos] {
            pos += 1
            let inner = parseOr(tokens, pos: &pos)
            if pos < tokens.count, case .rparen = tokens[pos] { pos += 1 }
            return inner
        }
        if pos < tokens.count, case .atom(let expr) = tokens[pos] {
            pos += 1
            return expr
        }
        return nil
    }

    // MARK: - Token

    private enum Token {
        case and, or, not, lparen, rparen
        case atom(MarkdownRuleExpr)
    }

    // MARK: - Lexer

    private struct Lexer {
        let chars: [Character]
        var pos: Int = 0
        var n: Int { chars.count }
        let contextField: String?

        init(_ input: String, contextField: String? = nil) {
            self.chars = Array(input)
            self.contextField = contextField
        }

        mutating func tokenize() -> [Token] {
            var result: [Token] = []
            while pos < n {
                skipWS()
                guard pos < n else { break }
                let c = chars[pos]
                if c == "(" {
                    result.append(.lparen); pos += 1
                } else if c == ")" {
                    result.append(.rparen); pos += 1
                } else if c == "&", pos + 1 < n, chars[pos + 1] == "&" {
                    result.append(.and); pos += 2
                } else if c == "|", pos + 1 < n, chars[pos + 1] == "|" {
                    result.append(.or); pos += 2
                } else if c == "!" {
                    // Unary NOT at predicate-start; binary != is handled inside parsePredicate
                    result.append(.not); pos += 1
                } else if c.isLetter || c == "_" || c == "$" || c == "@" {
                    if c == "@" { pos += 1 }
                    let field = readIdent()
                    skipWS()
                    let lower = field.lowercased()
                    if lower == "and" {
                        result.append(.and)
                    } else if lower == "or" {
                        result.append(.or)
                    } else if lower == "not" {
                        result.append(.not)
                    } else if lower == "true" {
                        result.append(.atom(.literal(true)))
                    } else if lower == "false" {
                        result.append(.atom(.literal(false)))
                    } else if field == "empty" {
                        var target = contextField ?? "empty"
                        if pos < n && chars[pos] == "(" {
                            pos += 1
                            skipWS()
                            let inner = readIdent()
                            if !inner.isEmpty { target = inner }
                            skipWS()
                            if pos < n && chars[pos] == ")" { pos += 1 }
                        }
                        result.append(.atom(.not(.truthy(target))))
                    } else if field == "length" {
                        var targetField = contextField ?? "length"
                        if pos < n && chars[pos] == "(" {
                            pos += 1
                            skipWS()
                            let inner = readIdent()
                            if !inner.isEmpty { targetField = inner }
                            skipWS()
                            if pos < n && chars[pos] == ")" { pos += 1 }
                        }
                        skipWS()
                        var op: MarkdownRuleExpr.ComparisonOp = .eq
                        if pos < n && chars[pos] == "<" {
                            pos += 1
                            if pos < n && chars[pos] == "=" { pos += 1; op = .lte } else { op = .lt }
                        } else if pos < n && chars[pos] == ">" {
                            pos += 1
                            if pos < n && chars[pos] == "=" { pos += 1; op = .gte } else { op = .gt }
                        } else if pos < n && chars[pos] == "=" {
                            pos += 1
                            if pos < n && chars[pos] == "=" { pos += 1 }
                            op = .eq
                        } else if pos + 1 < n && chars[pos] == "!" && chars[pos + 1] == "=" {
                            pos += 2
                            op = .neq
                        }
                        skipWS()
                        var handledRhs = false
                        if pos < n && (chars[pos].isLetter) {
                            let savePos = pos
                            let rhsIdent = readIdent()
                            if rhsIdent == "length" {
                                skipWS()
                                var rhsTarget = contextField ?? "length"
                                if pos < n && chars[pos] == "(" {
                                    pos += 1
                                    skipWS()
                                    let inner = readIdent()
                                    if !inner.isEmpty { rhsTarget = inner }
                                    skipWS()
                                    if pos < n && chars[pos] == ")" { pos += 1 }
                                }
                                result.append(.atom(.lengthCompare(lhsField: targetField, op: op, rhsField: rhsTarget)))
                                handledRhs = true
                            } else {
                                pos = savePos
                            }
                        }
                        if !handledRhs {
                            let valStr = readValue()
                            let val = Int(valStr) ?? 0
                            switch op {
                            case .lt:  result.append(.atom(.countLT(field: targetField, value: val)))
                            case .lte: result.append(.atom(.countLTE(field: targetField, value: val)))
                            case .gt:  result.append(.atom(.countGT(field: targetField, value: val)))
                            case .gte: result.append(.atom(.countGTE(field: targetField, value: val)))
                            case .eq:  result.append(.atom(.countEQ(field: targetField, value: val)))
                            case .neq: result.append(.atom(.countNEQ(field: targetField, value: val)))
                            }
                        }
                    } else if field == "matches" {
                        var target = contextField ?? ""
                        var pattern = ""
                        if pos < n && chars[pos] == "(" {
                            pos += 1
                            skipWS()
                            if pos < n && (chars[pos] == "\"" || chars[pos] == "'") {
                                pattern = readQuotedString()
                            } else {
                                // Peek ahead to see if there is a comma before closing ')'
                                var scan = pos
                                var hasComma = false
                                var depth = 0
                                while scan < n {
                                    if chars[scan] == "(" { depth += 1 }
                                    else if chars[scan] == ")" {
                                        if depth == 0 { break }
                                        depth -= 1
                                    } else if chars[scan] == "," && depth == 0 {
                                        hasComma = true
                                        break
                                    }
                                    scan += 1
                                }
                                if hasComma {
                                    target = readIdent()
                                    skipWS()
                                    if pos < n && chars[pos] == "," { pos += 1 }
                                    skipWS()
                                    if pos < n && (chars[pos] == "\"" || chars[pos] == "'") {
                                        pattern = readQuotedString()
                                    } else {
                                        pattern = readRegexValue()
                                    }
                                } else {
                                    pattern = readRegexValue()
                                }
                            }
                            skipWS()
                            if pos < n && chars[pos] == ")" { pos += 1 }
                        }
                        result.append(.atom(.regexMatch(field: target, pattern: pattern)))
                    } else {
                        result.append(.atom(parsePredicate(field: field)))
                    }
                } else {
                    pos += 1
                }
            }
            return result
        }

        // MARK: - Helpers

        mutating func skipWS() {
            while pos < n && chars[pos].isWhitespace { pos += 1 }
        }

        mutating func readIdent() -> String {
            var s = ""
            // Allow '$' sigil as first character (for $loop.* namespace).
            if pos < n && chars[pos] == "$" { s.append(chars[pos]); pos += 1 }
            while pos < n && (chars[pos].isLetter || chars[pos].isNumber || chars[pos] == "_" || chars[pos] == "-") {
                s.append(chars[pos]); pos += 1
            }
            // Consume bracketed subscript e.g. tasks[0] or tasks[task-1]
            if pos < n && chars[pos] == "[" {
                s.append(chars[pos]); pos += 1
                while pos < n && chars[pos] != "]" && chars[pos] != ")" && !chars[pos].isWhitespace {
                    s.append(chars[pos]); pos += 1
                }
                if pos < n && chars[pos] == "]" {
                    s.append(chars[pos]); pos += 1
                }
            }
            // Consume dotted path components (e.g. album.title, $loop.index, tasks[0].isCompleted).
            // Only extends when the char after '.' starts a new identifier segment.
            while pos + 1 < n && chars[pos] == "."
                && (chars[pos + 1].isLetter || chars[pos + 1] == "_" || chars[pos + 1] == "$") {
                s.append(chars[pos]); pos += 1   // consume '.'
                while pos < n && (chars[pos].isLetter || chars[pos].isNumber || chars[pos] == "_" || chars[pos] == "-") {
                    s.append(chars[pos]); pos += 1
                }
            }
            return s
        }

        mutating func readValue() -> String {
            var s = ""
            while pos < n {
                let c = chars[pos]
                if c.isWhitespace || c == ")" { break }
                if c == "&", pos + 1 < n, chars[pos + 1] == "&" { break }
                if c == "|", pos + 1 < n, chars[pos + 1] == "|" { break }
                s.append(c); pos += 1
            }
            return s
        }

        // Like readValue() but treats `(` / `)` as balanced pairs so that regex
        // patterns containing groups (e.g. `^(foo|bar)$`) are captured in full.
        // A `)` that would push depth below zero is an expression-group closer and
        // is left in the stream for the tokenizer to emit as .rparen.
        mutating func readRegexValue() -> String {
            var s = ""
            var depth = 0
            while pos < n {
                let c = chars[pos]
                if depth == 0 {
                    if c.isWhitespace { break }
                    if c == "&", pos + 1 < n, chars[pos + 1] == "&" { break }
                    if c == "|", pos + 1 < n, chars[pos + 1] == "|" { break }
                }
                if c == "(" {
                    depth += 1
                } else if c == ")" {
                    depth -= 1
                    if depth < 0 { break }
                }
                s.append(c); pos += 1
            }
            return s
        }

        mutating func readArray() -> [String] {
            // Called after '[' is consumed; reads until ']'
            var items: [String] = []
            var cur = ""
            while pos < n && chars[pos] != "]" {
                if chars[pos] == "," {
                    var t = cur.trimmingCharacters(in: .whitespaces)
                    if ((t.hasPrefix("\"") && t.hasSuffix("\"")) || (t.hasPrefix("'") && t.hasSuffix("'"))), t.count >= 2 {
                        t = String(t.dropFirst().dropLast())
                    }
                    if !t.isEmpty { items.append(t) }
                    cur = ""
                } else {
                    cur.append(chars[pos])
                }
                pos += 1
            }
            var t = cur.trimmingCharacters(in: .whitespaces)
            if ((t.hasPrefix("\"") && t.hasSuffix("\"")) || (t.hasPrefix("'") && t.hasSuffix("'"))), t.count >= 2 {
                t = String(t.dropFirst().dropLast())
            }
            if !t.isEmpty { items.append(t) }
            if pos < n { pos += 1 } // consume ']'
            return items
        }

        mutating func readQuotedString() -> String {
            guard pos < n && (chars[pos] == "\"" || chars[pos] == "'") else { return "" }
            let quoteChar = chars[pos]
            pos += 1 // consume opening quote
            var s = ""
            while pos < n && chars[pos] != quoteChar {
                if chars[pos] == "\\" && pos + 1 < n {
                    pos += 1
                    s.append(chars[pos])
                } else {
                    s.append(chars[pos])
                }
                pos += 1
            }
            if pos < n && chars[pos] == quoteChar { pos += 1 } // consume closing quote
            return s
        }

        // MARK: - Predicate Parsing

        mutating func parsePredicate(field: String) -> MarkdownRuleExpr {
            skipWS()
            guard pos < n else { return .truthy(field) }

            // Check for 'not in [' or 'not in['
            if pos + 5 < n && String(chars[pos..<pos+6]).lowercased() == "not in" && (pos + 6 == n || chars[pos + 6].isWhitespace || chars[pos + 6] == "[") {
                pos += 6
                skipWS()
                if pos < n && chars[pos] == "[" {
                    pos += 1
                    return .notInSet(field: field, values: readArray())
                }
            }

            // Check for 'in [' or 'in['
            if pos + 1 < n && String(chars[pos..<pos+2]).lowercased() == "in" && (pos + 2 == n || chars[pos + 2].isWhitespace || chars[pos + 2] == "[") {
                pos += 2
                skipWS()
                if pos < n && chars[pos] == "[" {
                    pos += 1
                    return .inSet(field: field, values: readArray())
                }
            }

            switch chars[pos] {
            case "#": return parseCountPredicate(field: field)
            case "~": return parseRegexPredicate(field: field)
            case "=": return parseEqualsPredicate(field: field)
            case "!": return parseNotEqualsPredicate(field: field)
            case "%": return parseModuloPredicate(field: field)
            case "<":
                pos += 1
                let hasEq = pos < n && chars[pos] == "="
                if hasEq { pos += 1 }
                skipWS()
                let rhs = readValue()
                return hasEq ? .numericLTE(field: field, rhs: rhs) : .numericLT(field: field, rhs: rhs)
            case ">":
                pos += 1
                let hasEq = pos < n && chars[pos] == "="
                if hasEq { pos += 1 }
                skipWS()
                let rhs = readValue()
                return hasEq ? .numericGTE(field: field, rhs: rhs) : .numericGT(field: field, rhs: rhs)
            default:
                return .truthy(field)
            }
        }

        mutating func parseModuloPredicate(field: String) -> MarkdownRuleExpr {
            pos += 1 // consume '%'
            skipWS()
            var modStr = ""
            while pos < n && (chars[pos].isNumber || chars[pos] == ".") { modStr.append(chars[pos]); pos += 1 }
            let mod = Double(modStr) ?? 2.0
            skipWS()
            guard pos < n else { return .truthy(field) }
            if chars[pos] == "=" {
                pos += 1
                if pos < n && chars[pos] == "=" { pos += 1 }
                skipWS()
                return .moduloEquals(field: field, mod: mod, value: Double(readValue()) ?? 0.0)
            }
            if chars[pos] == "!", pos + 1 < n, chars[pos + 1] == "=" {
                pos += 2
                skipWS()
                return .moduloNotEquals(field: field, mod: mod, value: Double(readValue()) ?? 0.0)
            }
            return .truthy(field)
        }

        mutating func parseCountPredicate(field: String) -> MarkdownRuleExpr {
            pos += 1 // consume '#'
            guard pos < n else { return .truthy(field) }
            switch chars[pos] {
            case "<":
                pos += 1
                let hasEq = pos < n && chars[pos] == "="
                if hasEq { pos += 1 }
                skipWS()
                let val = Int(readValue()) ?? 0
                return hasEq ? .countLTE(field: field, value: val) : .countLT(field: field, value: val)
            case ">":
                pos += 1
                let hasEq = pos < n && chars[pos] == "="
                if hasEq { pos += 1 }
                skipWS()
                let val = Int(readValue()) ?? 0
                return hasEq ? .countGTE(field: field, value: val) : .countGT(field: field, value: val)
            case "=":
                pos += 1
                skipWS()
                return .countEQ(field: field, value: Int(readValue()) ?? 0)
            case "!":
                guard pos + 1 < n, chars[pos + 1] == "=" else { return .truthy(field) }
                pos += 2
                skipWS()
                return .countNEQ(field: field, value: Int(readValue()) ?? 0)
            default:
                return .truthy(field)
            }
        }

        mutating func parseRegexPredicate(field: String) -> MarkdownRuleExpr {
            pos += 1 // consume '~'
            guard pos < n else { return .truthy(field) }
            if chars[pos] == "!", pos + 1 < n, chars[pos + 1] == "=" {
                pos += 2
                skipWS()
                return .regexNotMatch(field: field, pattern: readRegexValue())
            }
            if chars[pos] == "=" {
                pos += 1
                skipWS()
                return .regexMatch(field: field, pattern: readRegexValue())
            }
            return .truthy(field)
        }

        mutating func parseEqualsPredicate(field: String) -> MarkdownRuleExpr {
            pos += 1 // consume '='
            if pos < n && chars[pos] == "=" { pos += 1 } // allow '=='
            skipWS()
            guard pos < n else { return .truthy(field) }
            if chars[pos] == "[" { pos += 1; return .inSet(field: field, values: readArray()) }
            if chars[pos] == "\"" || chars[pos] == "'" { return .equals(field: field, value: readQuotedString()) }
            if chars[pos] == "@" {
                pos += 1 // consume '@'
                let rhsField = readIdent()
                guard !rhsField.isEmpty else { return .truthy(field) }
                return .equalsField(lhsField: field, rhsField: rhsField)
            }
            return .equals(field: field, value: readValue())
        }

        mutating func parseNotEqualsPredicate(field: String) -> MarkdownRuleExpr {
            guard pos + 1 < n, chars[pos + 1] == "=" else { return .truthy(field) }
            pos += 2 // consume '!='
            skipWS()
            guard pos < n else { return .truthy(field) }
            if chars[pos] == "[" { pos += 1; return .notInSet(field: field, values: readArray()) }
            if chars[pos] == "\"" || chars[pos] == "'" { return .notEquals(field: field, value: readQuotedString()) }
            if chars[pos] == "@" {
                pos += 1 // consume '@'
                let rhsField = readIdent()
                guard !rhsField.isEmpty else { return .truthy(field) }
                return .notEqualsField(lhsField: field, rhsField: rhsField)
            }
            return .notEquals(field: field, value: readValue())
        }
    }
}
