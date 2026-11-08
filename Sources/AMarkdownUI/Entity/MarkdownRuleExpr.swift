//
//  MarkdownRuleExpr.swift
//  MarkdownUI
//
import Foundation

// AST for `fails-if:` rule expressions.
// evaluate(state:) returns true when the error condition is met.
public indirect enum MarkdownRuleExpr: Sendable, Equatable, Hashable {
    // Logical combinators
    case and(MarkdownRuleExpr, MarkdownRuleExpr)
    case or(MarkdownRuleExpr, MarkdownRuleExpr)
    case not(MarkdownRuleExpr)

    // Presence — field has a non-empty value / at least one selection
    case truthy(String)

    // Boolean literal — `true` / `false` (typically reached after a {{boolField}}
    // interpolation substitutes literal text into the rule before parsing).
    case literal(Bool)

    // String equality (literal)
    case equals(field: String, value: String)
    case notEquals(field: String, value: String)

    // Cross-field string equality — rhs is another field name in state
    case equalsField(lhsField: String, rhsField: String)
    case notEqualsField(lhsField: String, rhsField: String)

    // Set membership
    case inSet(field: String, values: [String])
    case notInSet(field: String, values: [String])

    // Regex
    case regexMatch(field: String, pattern: String)
    case regexNotMatch(field: String, pattern: String)

    // Numeric comparisons (field's numeric value vs threshold).
    // `rhs` is either a numeric literal ("42") or a state variable name ("todayNumeric").
    case numericLT(field: String, rhs: String)
    case numericGT(field: String, rhs: String)
    case numericLTE(field: String, rhs: String)
    case numericGTE(field: String, rhs: String)

    // Selection-count comparisons (number of selected items in an array group)
    case countEQ(field: String, value: Int)
    case countNEQ(field: String, value: Int)
    case countLT(field: String, value: Int)
    case countGT(field: String, value: Int)
    case countLTE(field: String, value: Int)
    case countGTE(field: String, value: Int)

    // Modulo comparisons — used for loop index patterns and decimal step divisibility: _index%2=0, qty%0.5!=0, etc.
    case moduloEquals(field: String, mod: Double, value: Double)
    case moduloNotEquals(field: String, mod: Double, value: Double)

    public enum ComparisonOp: String, Sendable, Equatable, Hashable {
        case lt = "<"
        case lte = "<="
        case gt = ">"
        case gte = ">="
        case eq = "=="
        case neq = "!="
    }

    // Cross-field length/count comparison (e.g. length(bio) <= length(title))
    case lengthCompare(lhsField: String, op: ComparisonOp, rhsField: String)
}

extension MarkdownRuleExpr {
    private static let redosDetector = try? NSRegularExpression(pattern: #"(\([^)]*[+*][^)]*\))[+*?]"#)
    private static let regexCacheLock = NSLock()
    private static nonisolated(unsafe) var regexCache: [String: NSRegularExpression] = [:]

    public static func isSafeRegexPattern(_ pattern: String) -> Bool {
        guard !pattern.isEmpty, pattern.count <= 512 else { return false }
        if let detector = redosDetector,
           detector.firstMatch(in: pattern, range: NSRange(pattern.startIndex..., in: pattern)) != nil {
            return false
        }
        return true
    }

    private static func compiledRegex(for pattern: String) -> NSRegularExpression? {
        guard isSafeRegexPattern(pattern) else { return nil }
        regexCacheLock.lock()
        if let cached = regexCache[pattern] {
            regexCacheLock.unlock()
            return cached
        }
        regexCacheLock.unlock()
        guard let compiled = try? NSRegularExpression(pattern: pattern) else { return nil }
        regexCacheLock.lock()
        if regexCache.count >= 512 {
            regexCache.removeAll(keepingCapacity: true)
        }
        regexCache[pattern] = compiled
        regexCacheLock.unlock()
        return compiled
    }

    private func resolveField(_ field: String, in state: [String: MarkdownVariable]) -> MarkdownVariable? {
        let cleanField = field.hasPrefix("@") ? String(field.dropFirst()) : field
        if let v = state[cleanField] ?? state[field] {
            if case .string(let s) = v, MarkdownArithmeticEvaluator.hasArithmeticOperators(s) {
                if let num = MarkdownArithmeticEvaluator.evaluate(s, state: state) {
                    return .number(num)
                }
            }
            return v
        }
        if cleanField.contains("[") && cleanField.contains("]") {
            return MarkdownArrayActionEngine.resolvePath(key: cleanField, state: state)
        }
        if MarkdownArithmeticEvaluator.hasArithmeticOperators(cleanField) {
            if let num = MarkdownArithmeticEvaluator.evaluate(cleanField, state: state) {
                return .number(num)
            }
        }
        return nil
    }

    // Returns true when the fails-if condition is satisfied (rule has an error).
    func evaluate(state: [String: MarkdownVariable]) -> Bool {
        switch self {
        case .and(let a, let b):
            return a.evaluate(state: state) && b.evaluate(state: state)
        case .or(let a, let b):
            return a.evaluate(state: state) || b.evaluate(state: state)
        case .not(let expr):
            return !expr.evaluate(state: state)

        case .truthy(let field):
            switch resolveField(field, in: state) {
            case .none:          return false
            case .bool(let b):   return b
            case .string(let s): return !s.isEmpty
            case .number:        return true
            case .array(let a):  return !a.isEmpty
            case .object(let o): return !o.isEmpty
            case .date:          return true
            }

        case .literal(let b):
            return b

        case .equals(let field, let value):
            let fVal = resolveField(field, in: state)
            if let other = resolveField(value, in: state) {
                return stringValue(fVal) == stringValue(other)
            }
            switch fVal {
            case .string(let s): return s == value
            case .bool(let b):   return value == (b ? "true" : "false")
            case .number(let n): return value == String(n) || (n == Double(Int(n)) && value == String(Int(n)))
            case .array(let a):  return a.contains { $0.stringValue == value }
            case .object(let o): return o[value] != nil
            default:             return false
            }

        case .notEquals(let field, let value):
            let fVal = resolveField(field, in: state)
            if let other = resolveField(value, in: state) {
                return stringValue(fVal) != stringValue(other)
            }
            switch fVal {
            case .none:          return true
            case .string(let s): return s != value
            case .bool(let b):   return value != (b ? "true" : "false")
            case .number(let n): return !(value == String(n) || (n == Double(Int(n)) && value == String(Int(n))))
            case .array:         return true
            case .object(let o): return o[value] == nil
            case .date:          return true
            }

        case .equalsField(let lhs, let rhs):
            return stringValue(resolveField(lhs, in: state)) == stringValue(resolveField(rhs, in: state))

        case .notEqualsField(let lhs, let rhs):
            return stringValue(resolveField(lhs, in: state)) != stringValue(resolveField(rhs, in: state))

        case .inSet(let field, let values):
            switch resolveField(field, in: state) {
            case .string(let s): return values.contains(s)
            case .array(let a):  return a.contains { values.contains($0.stringValue) }
            default:             return false
            }

        case .notInSet(let field, let values):
            switch resolveField(field, in: state) {
            case .none:          return true
            case .string(let s): return !values.contains(s)
            case .array(let a):  return !a.contains { values.contains($0.stringValue) }
            case .bool(let b):   return !values.contains(b ? "true" : "false")
            case .number(let n): return !(values.contains(String(n)) || (n == Double(Int(n)) && values.contains(String(Int(n)))))
            case .date:          return true
            case .object:        return true
            }

        case .regexMatch(let field, let pattern):
            guard case .string(let s) = resolveField(field, in: state),
                  let regex = Self.compiledRegex(for: pattern) else { return false }
            return regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil

        case .regexNotMatch(let field, let pattern):
            // Nil or empty: let a `required` rule own that case — format rules shouldn't fire.
            guard case .string(let s) = resolveField(field, in: state), !s.isEmpty,
                  let regex = Self.compiledRegex(for: pattern) else { return false }
            return regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) == nil

        case .numericLT(let field, let rhs):
            let t = resolveNumeric(rhs, state: state)
            return numericValue(resolveField(field, in: state)).map { $0 < t } ?? false
        case .numericGT(let field, let rhs):
            let t = resolveNumeric(rhs, state: state)
            return numericValue(resolveField(field, in: state)).map { $0 > t } ?? false
        case .numericLTE(let field, let rhs):
            let t = resolveNumeric(rhs, state: state)
            return numericValue(resolveField(field, in: state)).map { $0 <= t } ?? false
        case .numericGTE(let field, let rhs):
            let t = resolveNumeric(rhs, state: state)
            return numericValue(resolveField(field, in: state)).map { $0 >= t } ?? false

        case .countEQ(let field, let n):  return selectionCount(resolveField(field, in: state)) == n
        case .countNEQ(let field, let n): return selectionCount(resolveField(field, in: state)) != n
        case .countLT(let field, let n):  return selectionCount(resolveField(field, in: state)) < n
        case .countGT(let field, let n):  return selectionCount(resolveField(field, in: state)) > n
        case .countLTE(let field, let n): return selectionCount(resolveField(field, in: state)) <= n
        case .countGTE(let field, let n): return selectionCount(resolveField(field, in: state)) >= n

        case .moduloEquals(let field, let mod, let value):
            guard mod != 0, let n = numericValue(resolveField(field, in: state)) else { return false }
            let rem = n.truncatingRemainder(dividingBy: mod)
            return abs(rem - value) < 1e-9
        case .moduloNotEquals(let field, let mod, let value):
            guard mod != 0 else { return false }
            guard let n = numericValue(resolveField(field, in: state)) else { return true }
            let rem = n.truncatingRemainder(dividingBy: mod)
            return abs(rem - value) >= 1e-9

        case .lengthCompare(let lField, let op, let rField):
            let lLen = itemLength(resolveField(lField, in: state))
            let rLen = itemLength(resolveField(rField, in: state))
            switch op {
            case .lt:  return lLen < rLen
            case .lte: return lLen <= rLen
            case .gt:  return lLen > rLen
            case .gte: return lLen >= rLen
            case .eq:  return lLen == rLen
            case .neq: return lLen != rLen
            }
        }
    }

    // Returns the set of field names directly referenced in this expression tree.
    // LoopHandler uses this to decide whether an expression is expansion-time
    // ($loop.* and legacy _index/_count only) or a runtime field reference.
    func referencedFields() -> Set<String> {
        switch self {
        case .and(let a, let b), .or(let a, let b):
            return a.referencedFields().union(b.referencedFields())
        case .not(let a):
            return a.referencedFields()
        case .literal:
            return []
        case .truthy(let f),
             .equals(let f, _), .notEquals(let f, _),
             .inSet(let f, _), .notInSet(let f, _),
             .regexMatch(let f, _), .regexNotMatch(let f, _),
             .numericLT(let f, _), .numericGT(let f, _),
             .numericLTE(let f, _), .numericGTE(let f, _),
             .countEQ(let f, _), .countNEQ(let f, _),
             .countLT(let f, _), .countGT(let f, _),
             .countLTE(let f, _), .countGTE(let f, _),
             .moduloEquals(let f, _, _), .moduloNotEquals(let f, _, _):
            return [f]
        case .equalsField(let l, let r), .notEqualsField(let l, let r):
            return [l, r]
        case .lengthCompare(let l, _, let r):
            return [l, r]
        }
    }

    private func stringValue(_ v: MarkdownVariable?) -> String {
        v?.stringValue ?? ""
    }

    private func numericValue(_ v: MarkdownVariable?) -> Double? {
        v?.doubleValue
    }

    // Resolves a comparison RHS: tries as a state variable name first, then as an arithmetic expression, then as a literal Double.
    private func resolveNumeric(_ rhs: String, state: [String: MarkdownVariable]) -> Double {
        if let fieldVal = resolveField(rhs, in: state), let n = numericValue(fieldVal) { return n }
        if MarkdownArithmeticEvaluator.hasArithmeticOperators(rhs),
           let n = MarkdownArithmeticEvaluator.evaluate(rhs, state: state) {
            return n
        }
        return Double(rhs) ?? 0
    }

    private func itemLength(_ v: MarkdownVariable?) -> Int {
        switch v {
        case .none:          return 0
        case .string(let s): return s.count
        case .array(let a):  return a.count
        case .object(let o): return o.count
        case .bool(let b):   return b ? 1 : 0
        case .number(let n): return n == Double(Int(n)) ? String(Int(n)).count : String(n).count
        case .date:          return 1
        }
    }

    private func selectionCount(_ v: MarkdownVariable?) -> Int {
        itemLength(v)
    }
}
