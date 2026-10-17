//
//  MarkdownInputData.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/15/26.
//
import Foundation

/// A host-facing data representation for injecting external data and state into `MarkdownView`.
///
/// `MarkdownInputData` supports scalar primitives, arrays, and nested JSON-compatible objects.
/// When passed to `MarkdownView` (via the `setData` callback in
/// `onMarkdownActionEvent`), nested objects are automatically flattened into dot-notation keys
/// (e.g. `receipt.id`, `receipt.total`) and converted to `MarkdownVariable` internally.
///
/// Expressible by Swift literals:
/// ```swift
/// let data: [String: MarkdownInputData] = [
///     "orderState": "processing",
///     "count": 42,
///     "price": 19.99,
///     "isReady": true,
///     "tags": ["urgent", "express"],
///     "receipt": [
///         "id": "MDUI-8942-X",
///         "total": "$49.00",
///         "shipping": [
///             "carrier": "FedEx",
///             "eta": "Tomorrow by 10 AM"
///         ]
///     ]
/// ]
/// ```
public enum MarkdownInputData: Sendable, Equatable, Hashable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case array([MarkdownInputData])
    case object([String: MarkdownInputData])

    // MARK: - Initializer from Any (JSONSerialization / Decodable output)

    public init(any: Any) {
        switch any {
        case let str as String:
            self = .string(str)
        case let b as Bool:
            self = .bool(b)
        case let int as Int:
            self = .int(int)
        case let d as Double:
            self = .double(d)
        case let n as NSNumber:
            #if canImport(CoreFoundation)
            if CFGetTypeID(n) == CFBooleanGetTypeID() {
                self = .bool(n.boolValue)
                return
            }
            #endif
            // Check if it's an integer or floating point
            if floor(n.doubleValue) == n.doubleValue && !n.doubleValue.isInfinite {
                self = .int(n.intValue)
            } else {
                self = .double(n.doubleValue)
            }
        case let dict as [String: Any]:
            var obj: [String: MarkdownInputData] = [:]
            for (k, v) in dict {
                obj[k] = MarkdownInputData(any: v)
            }
            self = .object(obj)
        case let arr as [Any]:
            self = .array(arr.map { MarkdownInputData(any: $0) })
        case let input as MarkdownInputData:
            self = input
        case let mv as MarkdownVariable:
            switch mv {
            case .string(let s): self = .string(s)
            case .number(let n): self = .double(n)
            case .bool(let b):   self = .bool(b)
            case .date(let d):   self = .string(ISO8601DateFormatter().string(from: d))
            case .array(let a):  self = .array(a.map { MarkdownInputData(any: $0) })
            case .object(let o): self = .object(o.mapValues { MarkdownInputData(any: $0) })
            }
        default:
            self = .string(String(describing: any))
        }
    }

    // MARK: - Flattening to dot-notation MarkdownVariable dictionary

    /// Flattens this input data recursively into a dictionary of scalar `MarkdownVariable` values.
    /// Nested object keys become dot-delimited (e.g. `user.address.city`).
    public func flatten(prefix: String) -> [String: MarkdownVariable] {
        switch self {
        case .string(let s):
            return [prefix: .string(s)]
        case .int(let i):
            return [prefix: .number(Double(i))]
        case .double(let d):
            return [prefix: .number(d)]
        case .bool(let b):
            return [prefix: .bool(b)]
        case .array(let items):
            let vars = items.map { item -> MarkdownVariable in
                switch item {
                case .string(let s): return .string(s)
                case .int(let i): return .number(Double(i))
                case .double(let d): return .number(d)
                case .bool(let b): return .bool(b)
                default: return .string("")
                }
            }
            return [prefix: .array(vars)]
        case .object(let dict):
            var result: [String: MarkdownVariable] = [:]
            for (k, v) in dict {
                let key = prefix.isEmpty ? k : "\(prefix).\(k)"
                result.merge(v.flatten(prefix: key)) { _, new in new }
            }
            return result
        }
    }

    /// If this data represents an array of objects, returns each record flattened for loop expansion (`~~~ key as item ~~~`).
    public func asRecords() -> [[String: MarkdownVariable]]? {
        switch self {
        case .array(let items):
            var records: [[String: MarkdownVariable]] = []
            for item in items {
                if case .object(let dict) = item {
                    var record: [String: MarkdownVariable] = [:]
                    for (k, v) in dict {
                        record.merge(v.flatten(prefix: k)) { _, new in new }
                    }
                    records.append(record)
                }
            }
            return records.isEmpty ? nil : records
        case .object(let dict):
            var record: [String: MarkdownVariable] = [:]
            for (k, v) in dict {
                record.merge(v.flatten(prefix: k)) { _, new in new }
            }
            return [record]
        default:
            return nil
        }
    }
}

// MARK: - ExpressibleBy Literals

extension MarkdownInputData: ExpressibleByStringLiteral, ExpressibleByStringInterpolation {
    public init(stringLiteral value: String) {
        self = .string(value)
    }
}

extension MarkdownInputData: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) {
        self = .int(value)
    }
}

extension MarkdownInputData: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Double) {
        self = .double(value)
    }
}

extension MarkdownInputData: ExpressibleByBooleanLiteral {
    public init(booleanLiteral value: Bool) {
        self = .bool(value)
    }
}

extension MarkdownInputData: ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: MarkdownInputData...) {
        self = .array(elements)
    }
}

extension MarkdownInputData: ExpressibleByDictionaryLiteral {
    public init(dictionaryLiteral elements: (String, MarkdownInputData)...) {
        var dict: [String: MarkdownInputData] = [:]
        for (k, v) in elements {
            dict[k] = v
        }
        self = .object(dict)
    }
}
