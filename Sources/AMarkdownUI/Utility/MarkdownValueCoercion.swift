//
//  MarkdownValueCoercion.swift
//  MarkdownUI
//

import Foundation

// Shared primitives for resolving `MarkdownVariable` state, used by the arithmetic evaluator,
// the array action engine, and MarkdownView's inline action handling. These previously each
// hand-rolled their own copy of case-insensitive state lookup and bool/number literal parsing,
// which could — and did — drift out of sync (e.g. `Bool("TRUE")` is case-sensitive and returns
// nil, so a case-varied literal silently fell through to `.string` in one implementation but
// not another).
enum MarkdownValueCoercion {
    /// Looks up `key` in `state`, first by exact match, then falling back to a case-insensitive
    /// scan. Used for both top-level variable state and nested object dictionaries.
    static func lookup(_ key: String, in state: [String: MarkdownVariable]) -> MarkdownVariable? {
        state[key] ?? state.first(where: { $0.key.caseInsensitiveCompare(key) == .orderedSame })?.value
    }

    /// Parses `token` as a boolean (case-insensitive `true`/`false`) or a numeric literal.
    /// Returns `nil` for anything else (quoted strings, identifiers, state references, etc.),
    /// leaving those to the caller's own literal/lookup handling.
    static func coerceBoolOrNumber(_ token: String) -> MarkdownVariable? {
        if token.caseInsensitiveCompare("true") == .orderedSame {
            return .bool(true)
        }
        if token.caseInsensitiveCompare("false") == .orderedSame {
            return .bool(false)
        }
        if let number = Double(token) {
            return .number(number)
        }
        return nil
    }
}
