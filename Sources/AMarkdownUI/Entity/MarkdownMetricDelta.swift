//
//  MarkdownMetricDelta.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import Foundation

/// Represents trend and delta indicators for Metric KPI Cards (e.g. `### $128k {+14.2%}`).
public struct MarkdownMetricDelta: Hashable, Sendable {
    public enum Direction: String, Sendable {
        case up
        case down
        case neutral
    }

    public enum Sentiment: String, Sendable {
        case positive // Green / success
        case negative // Red / destructive
        case neutral  // Secondary / gray
        case warning  // Yellow / warning
        case info     // Blue / accent
    }

    public var rawText: String
    public var displayText: String
    public var direction: Direction
    public var sentiment: Sentiment
    public var period: String?
    public var size: String?
    public var badgeOverride: String?

    public init(
        rawText: String,
        displayText: String,
        direction: Direction,
        sentiment: Sentiment,
        period: String? = nil,
        size: String? = nil,
        badgeOverride: String? = nil
    ) {
        self.rawText = rawText
        self.displayText = displayText
        self.direction = direction
        self.sentiment = sentiment
        self.period = period
        self.size = size
        self.badgeOverride = badgeOverride
    }

    public var accessibilityDescription: String {
        let dirDesc: String
        switch direction {
        case .up:
            let clean = rawText.replacingOccurrences(of: "+", with: "").replacingOccurrences(of: "↑", with: "").trimmingCharacters(in: .whitespaces)
            dirDesc = "Increased by \(clean)"
        case .down:
            let clean = rawText.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: "↓", with: "").trimmingCharacters(in: .whitespaces)
            dirDesc = "Decreased by \(clean)"
        case .neutral:
            dirDesc = "No change, \(rawText)"
        }

        var result = dirDesc
        if sentiment == .positive && direction == .down {
            result += ", positive trend"
        } else if sentiment == .negative && direction == .up {
            result += ", negative trend"
        }
        if let p = period, !p.isEmpty {
            result += ", \(p)"
        }
        return result
    }

    /// Parses trailing `{...}` attribute block on a heading line to extract a metric delta.
    /// Returns `(cleanedText, delta)` if valid, or `nil` if not a delta indicator.
    public static func parse(from text: String) -> (cleanedText: String, delta: MarkdownMetricDelta)? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasSuffix("}") else { return nil }
        guard let openIndex = trimmed.lastIndex(of: "{") else { return nil }

        let inner = String(trimmed[trimmed.index(after: openIndex)..<trimmed.index(before: trimmed.endIndex)]).trimmingCharacters(in: .whitespaces)
        guard !inner.isEmpty else { return nil }

        var remaining = inner
        var period: String? = nil
        var size: String? = nil
        var badgeOverride: String? = nil

        // Extract period:"..." or period:...
        if let periodRange = remaining.range(of: #"period\s*:\s*"([^"]*)""#, options: .regularExpression) {
            let match = String(remaining[periodRange])
            if let colIdx = match.firstIndex(of: ":") {
                let val = match[match.index(after: colIdx)...].trimmingCharacters(in: .whitespaces)
                period = val.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            }
            remaining.removeSubrange(periodRange)
        } else if let periodRange = remaining.range(of: #"period\s*:\s*([^\s]+)"#, options: .regularExpression) {
            let match = String(remaining[periodRange])
            if let colIdx = match.firstIndex(of: ":") {
                period = String(match[match.index(after: colIdx)...]).trimmingCharacters(in: .whitespaces)
            }
            remaining.removeSubrange(periodRange)
        }

        // Extract size:"..." or size:...
        if let sizeRange = remaining.range(of: #"size\s*:\s*"([^"]*)""#, options: .regularExpression) {
            let match = String(remaining[sizeRange])
            if let colIdx = match.firstIndex(of: ":") {
                let val = match[match.index(after: colIdx)...].trimmingCharacters(in: .whitespaces)
                size = val.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            }
            remaining.removeSubrange(sizeRange)
        } else if let sizeRange = remaining.range(of: #"size\s*:\s*([^\s]+)"#, options: .regularExpression) {
            let match = String(remaining[sizeRange])
            if let colIdx = match.firstIndex(of: ":") {
                size = String(match[match.index(after: colIdx)...]).trimmingCharacters(in: .whitespaces)
            }
            remaining.removeSubrange(sizeRange)
        }

        // Extract badge:value
        if let badgeRange = remaining.range(of: #"badge\s*:\s*([^\s]+)"#, options: .regularExpression) {
            let match = String(remaining[badgeRange])
            if let colIdx = match.firstIndex(of: ":") {
                badgeOverride = String(match[match.index(after: colIdx)...]).trimmingCharacters(in: .whitespaces)
            }
            remaining.removeSubrange(badgeRange)
        }

        let words = remaining.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        guard !words.isEmpty || badgeOverride != nil else { return nil }

        // Determine if inner contains a valid delta marker
        var isDeltaCandidate = badgeOverride != nil
        for word in words {
            let w = word.lowercased()
            if w.hasPrefix("+") || w.hasPrefix("-") || w.hasPrefix("↑") || w.hasPrefix("↓") ||
               w.hasPrefix("→") || w.hasPrefix("▲") || w.hasPrefix("▼") ||
               w == "neutral" || w == "flat" || w.hasSuffix("%") {
                isDeltaCandidate = true
                break
            }
        }
        guard isDeltaCandidate else { return nil }

        var sentimentOverride: Sentiment? = nil
        if let badge = badgeOverride?.lowercased() {
            switch badge {
            case "success", "good", "positive": sentimentOverride = .positive
            case "destructive", "bad", "negative": sentimentOverride = .negative
            case "warning": sentimentOverride = .warning
            case "neutral", "muted": sentimentOverride = .neutral
            case "info": sentimentOverride = .info
            default: break
            }
        }

        var rawDelta: String? = nil
        for word in words {
            let lower = word.lowercased()
            if lower == "good" || lower == "positive" || lower == "success" || lower == "invert" {
                sentimentOverride = .positive
            } else if lower == "bad" || lower == "negative" || lower == "destructive" {
                sentimentOverride = .negative
            } else if lower == "warning" {
                sentimentOverride = .warning
            } else if lower == "neutral" || lower == "flat" {
                if rawDelta == nil { rawDelta = "neutral" }
                sentimentOverride = .neutral
            } else {
                if rawDelta == nil {
                    rawDelta = word
                }
            }
        }

        guard let deltaValue = rawDelta else { return nil }

        let direction: Direction
        let arrow: String
        let defaultSentiment: Sentiment

        if deltaValue.hasPrefix("+") || deltaValue.hasPrefix("↑") || deltaValue.hasPrefix("▲") {
            direction = .up
            arrow = "↑"
            defaultSentiment = .positive
        } else if deltaValue.hasPrefix("-") || deltaValue.hasPrefix("↓") || deltaValue.hasPrefix("▼") {
            direction = .down
            arrow = "↓"
            defaultSentiment = .negative
        } else if deltaValue.lowercased() == "neutral" || deltaValue.lowercased() == "flat" || deltaValue.hasPrefix("→") || deltaValue == "0" || deltaValue == "0%" || deltaValue == "0.0%" {
            direction = .neutral
            arrow = "→"
            defaultSentiment = .neutral
        } else {
            direction = .neutral
            arrow = "→"
            defaultSentiment = .neutral
        }

        let sentiment = sentimentOverride ?? defaultSentiment

        let displayText: String
        if deltaValue.hasPrefix("↑") || deltaValue.hasPrefix("↓") || deltaValue.hasPrefix("→") || deltaValue.hasPrefix("▲") || deltaValue.hasPrefix("▼") {
            displayText = deltaValue
        } else if deltaValue.lowercased() == "neutral" || deltaValue.lowercased() == "flat" {
            displayText = "→ 0.0%"
        } else {
            displayText = "\(arrow) \(deltaValue)"
        }

        let cleaned = String(trimmed[..<openIndex]).trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty else { return nil }

        let model = MarkdownMetricDelta(
            rawText: deltaValue,
            displayText: displayText,
            direction: direction,
            sentiment: sentiment,
            period: period,
            size: size,
            badgeOverride: badgeOverride
        )
        return (cleaned, model)
    }
}
