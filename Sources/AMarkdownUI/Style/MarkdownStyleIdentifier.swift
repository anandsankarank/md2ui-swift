//
//  MarkdownStyleIdentifier.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/13/26.
//

import Foundation

/// A namespaced style identifier used for resolving built-in vs host-application custom styles.
///
/// Format: `[namespace:]name` (e.g. `app:lineChart`, `custom:otpField`, `card`, `primary`).
/// - Unprefixed styles (`card`, `primary`, `auto`) are reserved for built-in core archetypes.
/// - Prefixed styles (`app:lineChart`, `acme:badge`) indicate host-application custom styles.
public struct MarkdownStyleIdentifier: Hashable, Sendable, CustomStringConvertible {
    public let namespace: String?
    public let name: String
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = self.rawValue.split(separator: ":", maxSplits: 1).map(String.init)
        if parts.count == 2 {
            self.namespace = parts[0].trimmingCharacters(in: .whitespaces)
            self.name = parts[1].trimmingCharacters(in: .whitespaces)
        } else {
            self.namespace = nil
            self.name = self.rawValue
        }
    }

    /// Returns `true` if this style is namespaced and not part of the reserved `"core"` namespace.
    public var isAppSpecific: Bool {
        guard let ns = namespace else { return false }
        return ns.lowercased() != "core"
    }

    public var description: String { rawValue }

    /// Checks if this identifier matches a target string or wildcard pattern.
    ///
    /// If target is "*", matches any identifier.
    /// If target has namespace with "*" name (e.g. "app:*"), matches any style within that namespace.
    /// If both have namespaces, namespaces and names must match (case-insensitively).
    /// If target has no namespace, it matches if the names match.
    public func matches(_ target: String) -> Bool {
        let trimmedTarget = target.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTarget == "*" { return true }

        let targetIdentifier = MarkdownStyleIdentifier(trimmedTarget)
        if let targetNs = targetIdentifier.namespace {
            guard let selfNs = self.namespace,
                  targetNs.lowercased() == selfNs.lowercased() else {
                return false
            }
            if targetIdentifier.name == "*" { return true }
            return targetIdentifier.name.lowercased() == self.name.lowercased()
        }
        if targetIdentifier.name == "*" { return true }
        return targetIdentifier.name.lowercased() == self.name.lowercased()
    }
}
