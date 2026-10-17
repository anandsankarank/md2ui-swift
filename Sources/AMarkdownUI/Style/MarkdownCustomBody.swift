//
//  MarkdownCustomBody.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/13/26.
//

import Foundation

/// A structured container representing the raw inner body content declared inside a custom element
/// (e.g. between `---` and closing tags `:::`, `!!!`, or `???`).
///
/// Provides convenient, zero-boilerplate accessors for raw text, lines, key-value pairs, CSV/delimited rows,
/// and direct Decodable JSON deserialization.
public struct MarkdownCustomBody: Equatable, Hashable, Sendable, CustomStringConvertible, ExpressibleByStringLiteral {
    /// The raw, untouched body text preserving exact line breaks and indentation.
    public let raw: String

    public init(_ raw: String = "") {
        self.raw = raw
    }

    public init(stringLiteral value: String) {
        self.raw = value
    }

    public var description: String {
        raw
    }

    /// Whether the body is empty or whitespace-only.
    public var isEmpty: Bool {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Pre-split lines with newlines trimmed.
    public var lines: [String] {
        raw.components(separatedBy: .newlines)
    }

    /// Non-empty, trimmed lines (skips empty lines and comment lines starting with `#` or `//`).
    public var trimmedLines: [String] {
        lines
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") && !$0.hasPrefix("//") }
    }

    /// Automatically parses lines matching `key: value` into a dictionary.
    public var keyValues: [String: String] {
        var dict: [String: String] = [:]
        for line in trimmedLines {
            if let colonIndex = line.firstIndex(of: ":") {
                let k = String(line[..<colonIndex]).trimmingCharacters(in: .whitespaces)
                let v = String(line[line.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
                if !k.isEmpty {
                    dict[k] = v
                }
            }
        }
        return dict
    }

    /// Delimited rows (e.g. CSV with comma, TSV with tab, or pipe-separated).
    public func table(delimiter: Character = ",") -> [[String]] {
        trimmedLines.map { line in
            line.split(separator: delimiter, omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
        }
    }

    /// Direct Decodable JSON deserialization from the raw body text.
    public func decodeJSON<T: Decodable>(_ type: T.Type, decoder: JSONDecoder = JSONDecoder()) throws -> T {
        guard let data = raw.data(using: .utf8) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: [], debugDescription: "Invalid UTF-8 data in custom element body")
            )
        }
        return try decoder.decode(type, from: data)
    }
}
