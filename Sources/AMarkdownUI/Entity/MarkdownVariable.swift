//
//  MarkdownVariable.swift
//  MarkdownUI
//
import Foundation
#if canImport(CoreFoundation)
import CoreFoundation
#endif

// MARK: - Recursive Tree Value Type for @key(value) Data Entries

public indirect enum MarkdownVariable: Hashable, Sendable, Equatable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case date(Date)
    case object([String: MarkdownVariable])
    case array([MarkdownVariable])

    // MARK: - Computed Accessors

    public var stringValue: String {
        switch self {
        case .string(let s): return s
        case .number(let n): return n.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(n)) : String(n)
        case .bool(let b): return b ? "true" : "false"
        case .date(let d): return ISO8601DateFormatter().string(from: d)
        case .array(let a): return a.map(\.stringValue).joined(separator: ",")
        case .object(let o):
            if let data = try? JSONSerialization.data(withJSONObject: toJSONObject(), options: [.sortedKeys]),
               let str = String(data: data, encoding: .utf8) {
                return str
            }
            return "{\(o.map { "\($0.key):\($0.value.stringValue)" }.joined(separator: ","))}"
        }
    }

    /// Human-readable value for display in interpolated text (arrays use ", " separator).
    public var displayValue: String {
        switch self {
        case .string(let s): return s
        case .number(let n): return n.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(n)) : String(n)
        case .bool(let b): return b ? "true" : "false"
        case .date(let d): return ISO8601DateFormatter().string(from: d)
        case .array(let a): return a.map(\.displayValue).joined(separator: ", ")
        case .object(let o):
            return "{\(o.map { "\($0.key): \($0.value.displayValue)" }.joined(separator: ", "))}"
        }
    }

    /// Value used when substituting into plain-string templates (e.g. loop expansion,
    /// URL templates). Arrays are formatted as "[a,b]" so that the result can be parsed
    /// by the rule expression engine as an inSet value set.
    var interpolationValue: String {
        if case .array(let a) = self {
            return "[" + a.map(\.interpolationValue).joined(separator: ",") + "]"
        }
        return displayValue
    }

    public var doubleValue: Double? {
        switch self {
        case .number(let n): return n
        case .string(let s): return Double(s)
        case .bool(let b): return b ? 1.0 : 0.0
        default: return nil
        }
    }

    public var boolValue: Bool {
        switch self {
        case .bool(let b): return b
        case .string(let s): return !s.isEmpty && s != "false" && s != "0"
        case .number(let n): return n != 0
        case .array(let a): return !a.isEmpty
        case .object(let o): return !o.isEmpty
        case .date: return true
        }
    }

    public var countValue: Int {
        switch self {
        case .array(let a): return a.count
        case .object(let o): return o.count
        case .string(let s): return s.isEmpty ? 0 : 1
        default: return boolValue ? 1 : 0
        }
    }

    public var objectValue: [String: MarkdownVariable]? {
        if case .object(let dict) = self { return dict }
        return nil
    }

    public var arrayValue: [MarkdownVariable]? {
        if case .array(let items) = self { return items }
        return nil
    }

    public var stringArrayValue: [String] {
        if case .array(let items) = self {
            return items.map(\.stringValue)
        }
        return []
    }

    // MARK: - Subscripts

    public subscript(key: String) -> MarkdownVariable? {
        get {
            if case .object(let dict) = self { return dict[key] }
            return nil
        }
        set {
            if case .object(var dict) = self {
                dict[key] = newValue
                self = .object(dict)
            }
        }
    }

    public subscript(index: Int) -> MarkdownVariable? {
        get {
            if case .array(let items) = self, items.indices.contains(index) {
                return items[index]
            }
            return nil
        }
        set {
            if case .array(var items) = self, items.indices.contains(index) {
                if let newValue {
                    items[index] = newValue
                } else {
                    items.remove(at: index)
                }
                self = .array(items)
            }
        }
    }

    // MARK: - Operations

    func contains(_ value: String) -> Bool {
        switch self {
        case .string(let v): return v == value
        case .array(let v):  return v.contains { $0.stringValue == value }
        case .object(let o): return o[value] != nil
        default: return false
        }
    }

    @discardableResult
    mutating func remove(_ value: String) -> MarkdownVariable? {
        if case .array(var v) = self {
            if let index = v.firstIndex(where: { $0.stringValue == value }) {
                let item = v.remove(at: index)
                self = .array(v)
                return item
            }
        } else if case .object(var o) = self {
            let item = o.removeValue(forKey: value)
            self = .object(o)
            return item
        }
        return nil
    }

    mutating func insert(_ value: String) {
        insert(.string(value))
    }

    mutating func insert(_ value: MarkdownVariable) {
        if case .array(var v) = self {
            v.append(value)
            self = .array(v)
        }
    }

    mutating func assign(_ value: String) {
        switch self {
        case .string:
            var s = value.trimmingCharacters(in: .whitespaces)
            if (s.hasPrefix("\"") && s.hasSuffix("\"") && s.count >= 2) ||
               (s.hasPrefix("'") && s.hasSuffix("'") && s.count >= 2) {
                s = String(s.dropFirst().dropLast())
            }
            self = .string(s)
        case .array:
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                self = MarkdownDataParser.parsePayload(trimmed)
            } else {
                let parts = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                self = .array(parts.map { .string($0) })
            }
        case .bool:
            self = value.trimmingCharacters(in: .whitespaces).lowercased() == "true" ? .bool(true) : .bool(false)
        case .number:
            if let d = Double(value) { self = .number(d) }
        case .date:
            if let d = ISO8601DateFormatter().date(from: value) { self = .date(d) }
        case .object:
            self = MarkdownDataParser.parsePayload(value)
        }
    }

    mutating func toggle() {
        switch self {
        case .bool(let b):
            self = .bool(!b)
        case .number(let n):
            self = .number(n == 0 ? 1 : 0)
        case .string(let s):
            let lower = s.trimmingCharacters(in: .whitespaces).lowercased()
            if lower == "true" {
                self = .string("false")
            } else if lower == "false" {
                self = .string("true")
            } else if lower == "0" {
                self = .string("1")
            } else if lower == "1" {
                self = .string("0")
            } else if let n = Double(lower) {
                self = .number(n == 0 ? 1 : 0)
            } else {
                self = .bool(false)
            }
        default:
            self = .bool(true)
        }
    }

    /// Converts to JSON-compatible foundation objects.
    public func toJSONObject() -> Any {
        switch self {
        case .string(let s): return s
        case .number(let n): return n
        case .bool(let b): return b
        case .date(let d): return ISO8601DateFormatter().string(from: d)
        case .array(let a): return a.map { $0.toJSONObject() }
        case .object(let o): return o.mapValues { $0.toJSONObject() }
        }
    }

    /// Flattens a recursive MarkdownVariable tree into dot-delimited key paths.
    public func flatten(prefix: String = "") -> [String: MarkdownVariable] {
        switch self {
        case .object(let dict):
            var result: [String: MarkdownVariable] = [:]
            if !prefix.isEmpty {
                result[prefix] = self
            }
            for (k, v) in dict {
                let fullKey = prefix.isEmpty ? k : "\(prefix).\(k)"
                result.merge(v.flatten(prefix: fullKey)) { _, new in new }
            }
            return result
        default:
            return prefix.isEmpty ? [:] : [prefix: self]
        }
    }
}

// MARK: - Expressible By Literal Protocols

extension MarkdownVariable: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self = .string(value)
    }
}

extension MarkdownVariable: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) {
        self = .number(Double(value))
    }
}

extension MarkdownVariable: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Double) {
        self = .number(value)
    }
}

extension MarkdownVariable: ExpressibleByBooleanLiteral {
    public init(booleanLiteral value: Bool) {
        self = .bool(value)
    }
}

extension MarkdownVariable: ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: MarkdownVariable...) {
        self = .array(elements)
    }
}

extension MarkdownVariable: ExpressibleByDictionaryLiteral {
    public init(dictionaryLiteral elements: (String, MarkdownVariable)...) {
        var dict: [String: MarkdownVariable] = [:]
        for (k, v) in elements {
            dict[k] = v
        }
        self = .object(dict)
    }
}

extension MarkdownVariable {
    public init(any: Any) {
        self = MarkdownDataParser.parseAny(any)
    }

    public static func parseDate(_ str: String) -> Date? {
        MarkdownDataParser.parseDate(str)
    }
}

// MARK: - Value Parser for DataVariableHandler

public struct MarkdownDataParser {
    public static func parsePayload(_ value: String) -> MarkdownVariable {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("["), trimmed.hasSuffix("]") {
            if let data = trimmed.data(using: .utf8),
               let array = try? JSONSerialization.jsonObject(with: data) as? [Any] {
                return .array(array.map { parseAny($0) })
            }
            let relaxed = MarkdownArrayActionEngine.evaluatePayload(trimmed, state: [:])
            if case .array = relaxed {
                return relaxed
            }
        }
        if trimmed.hasPrefix("{"), trimmed.hasSuffix("}") {
            if let data = trimmed.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return .object(obj.mapValues { parseAny($0) })
            }
            let relaxed = MarkdownArrayActionEngine.evaluatePayload(trimmed, state: [:])
            if case .object = relaxed {
                return relaxed
            }
        }
        return parseValue(trimmed)
    }

    public static func parseAny(_ any: Any) -> MarkdownVariable {
        switch any {
        case let s as String:
            return .string(s)
        case let date as Date:
            return .date(date)
        case let n as NSNumber:
            #if canImport(CoreFoundation)
            if CFGetTypeID(n) == CFBooleanGetTypeID() {
                return .bool(n.boolValue)
            }
            #endif
            return .number(n.doubleValue)
        case let b as Bool:
            return .bool(b)
        case let a as [Any]:
            return .array(a.map { parseAny($0) })
        case let d as [String: Any]:
            return .object(d.mapValues { parseAny($0) })
        case let mv as MarkdownVariable:
            return mv
        default:
            return .string("\(any)")
        }
    }

    public static func parseValue(_ value: String) -> MarkdownVariable {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .string("") }
        // Array: [a, b, c]
        if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
            let inner = String(trimmed.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
            if inner.isEmpty { return .array([]) }
            let items = inner.components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            return .array(items.map { parseValue($0) })
        }
        // Bool
        switch trimmed.lowercased() {
        case "true":  return .bool(true)
        case "false": return .bool(false)
        default: break
        }
        // Quoted string: "" or "hello" or '' or 'hello'
        if (trimmed.hasPrefix("\"") && trimmed.hasSuffix("\"") && trimmed.count >= 2) ||
           (trimmed.hasPrefix("'") && trimmed.hasSuffix("'") && trimmed.count >= 2) {
            return .string(String(trimmed.dropFirst().dropLast()))
        }
        // Number
        if let d = Double(trimmed) { return .number(d) }
        // ISO8601 date (e.g. 2026-09-18T09:30:00-05:00, 2026-09-18T14:30:00Z, 1979-06-21)
        if let d = parseDate(trimmed) { return .date(d) }
        // String
        return .string(trimmed)
    }

    public static func parseDate(_ str: String) -> Date? {
        let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 8,
              !trimmed.contains(" - "),
              !trimmed.contains(" / "),
              trimmed.prefix(4).allSatisfy(\.isNumber) else {
            return nil
        }

        let isoFull = ISO8601DateFormatter()
        if let d = isoFull.date(from: trimmed) { return d }

        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFractional.date(from: trimmed) { return d }

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        for fmt in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd", "yyyy/MM/dd"] {
            df.dateFormat = fmt
            if let d = df.date(from: trimmed) { return d }
        }

        let isoDateOnly = ISO8601DateFormatter()
        isoDateOnly.formatOptions = [.withFullDate]
        return isoDateOnly.date(from: trimmed)
    }

    // Helper for flattening raw dictionary into dot-notation keyed MarkdownVariable entries.
    public static func flattenObject(_ obj: [String: Any], prefix: String) -> [String: MarkdownVariable] {
        let varObj = parseAny(obj)
        return varObj.flatten(prefix: prefix)
    }
}
