//
//  MarkdownColorPalette 2.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//

import SwiftUI

// MARK: - Interpolation Value

struct MarkdownInterpolation: Hashable, Sendable {
    let key: String
    let fallback: String?
    let format: String?
    let font: MarkdownFontPalette.MarkdownFont?
    let color: MarkdownColorPalette.MarkdownColor?

    init(
        key: String,
        fallback: String? = nil,
        format: String? = nil,
        font: MarkdownFontPalette.MarkdownFont? = nil,
        color: MarkdownColorPalette.MarkdownColor? = nil
    ) {
        self.key = key
        self.fallback = fallback
        self.format = format
        self.font = font
        self.color = color
    }
}

enum MarkdownInterpolationAttribute: AttributedStringKey {
    typealias Value = MarkdownInterpolation
    static let name = "markdownInterpolation"
}

// MARK: - Existing Custom Attributes

enum MarkdownCustomStyleAttribute: AttributedStringKey {
    typealias Value = MarkdownFontPalette.MarkdownFont
    static let name = "markdownCustomStyle"
}

enum MarkdownCustomColorAttribute: AttributedStringKey {
    typealias Value = MarkdownColorPalette.MarkdownColor
    static let name = "markdownCustomColor"
}

enum MarkdownBackgroundColorAttribute: AttributedStringKey {
    typealias Value = MarkdownColorPalette.MarkdownColor
    static let name = "markdownBackgroundColor"
}

struct MarkdownAttributeScopes: AttributeScope {
    let customStyle: MarkdownCustomStyleAttribute
    let customColor: MarkdownCustomColorAttribute
    let backgroundColor: MarkdownBackgroundColorAttribute
    let interpolation: MarkdownInterpolationAttribute
}

extension AttributeScopes {
    var markdown: MarkdownAttributeScopes.Type { MarkdownAttributeScopes.self }
}

extension AttributeContainer {
    var markdownFont: MarkdownFontPalette.MarkdownFont? {
        get { self[MarkdownCustomStyleAttribute.self] }
        set { self[MarkdownCustomStyleAttribute.self] = newValue }
    }
    var markdownColor: MarkdownColorPalette.MarkdownColor? {
        get { self[MarkdownCustomColorAttribute.self] }
        set { self[MarkdownCustomColorAttribute.self] = newValue }
    }
    var markdownBackgroundColor: MarkdownColorPalette.MarkdownColor? {
        get { self[MarkdownBackgroundColorAttribute.self] }
        set { self[MarkdownBackgroundColorAttribute.self] = newValue }
    }
    var markdownInterpolation: MarkdownInterpolation? {
        get { self[MarkdownInterpolationAttribute.self] }
        set { self[MarkdownInterpolationAttribute.self] = newValue }
    }
}

extension AttributedString {
    var markdownInterpolation: MarkdownInterpolation? {
        get { self[MarkdownInterpolationAttribute.self] }
        set { self[MarkdownInterpolationAttribute.self] = newValue }
    }

    var hasLiveTimer: Bool {
        for run in runs {
            if let interp = run.attributes.markdownInterpolation,
               let fmt = interp.format?.lowercased(),
               (fmt == "relativetime" || fmt == "relative" || fmt == "countdown") {
                return true
            }
        }
        return false
    }
}

// MARK: - Palette Resolution Extensions

extension AttributedString {
    @MainActor
    func resolvedWithPalettes(
        fontPalette: MarkdownFontPalette,
        colorPalette: MarkdownColorPalette
    ) -> AttributedString {
        guard runs.contains(where: {
            $0.attributes.markdownFont != nil ||
            $0.attributes.markdownColor != nil ||
            $0.attributes.markdownBackgroundColor != nil
        }) else {
            return self
        }
        var resolved = self

        for run in resolved.runs {
            var container = AttributeContainer()

            if let markdownFont = run.attributes.markdownFont,
               let customFont = fontPalette.font(for: markdownFont) {
                container.font = customFont
            }

            if let markdownColor = run.attributes.markdownColor {
                container.foregroundColor = colorPalette.color(for: markdownColor)
            }

            if let markdownColor = run.attributes.markdownBackgroundColor {
                container.backgroundColor = colorPalette.color(for: markdownColor)
            }

            resolved[run.range].mergeAttributes(container)
        }

        return resolved
    }

    // Replaces runs tagged with MarkdownInterpolationAttribute with their resolved values,
    // applying any format mask/name and inline font/color style.
    func resolvingInterpolations(state: [String: MarkdownVariable], now: Date = Date(), referenceDate: Date? = nil) -> AttributedString {
        guard runs.contains(where: { $0.attributes.markdownInterpolation != nil }) else {
            return self
        }
        var result = AttributedString()
        for run in runs {
            guard let interp = run.attributes.markdownInterpolation else {
                result.append(self[run.range])
                continue
            }
            var variable = MarkdownInterpolation.resolveVariable(for: interp.key, in: state)
            var rawValue = variable.map(\.displayValue).flatMap { $0.isEmpty ? nil : $0 }
            let isDateRaw: Bool = {
                if case .date = variable { return true }
                if let raw = rawValue, MarkdownVariable.parseDate(raw) != nil { return true }
                return false
            }()
            let exprToEval: String? = {
                if !isDateRaw, let raw = rawValue, MarkdownArithmeticEvaluator.hasArithmeticOperators(raw) {
                    return raw
                }
                if MarkdownArithmeticEvaluator.hasArithmeticOperators(interp.key),
                   MarkdownVariable.parseDate(interp.key) == nil {
                    return interp.key
                }
                return nil
            }()
            if let expr = exprToEval {
                if let evalResult = MarkdownArithmeticEvaluator.evaluate(expr, state: state) {
                    let formatted: String
                    if evalResult.truncatingRemainder(dividingBy: 1) == 0 {
                        formatted = String(Int(evalResult))
                    } else {
                        let rounded = (evalResult * 10000).rounded() / 10000
                        formatted = rounded.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(rounded)) : String(rounded)
                    }
                    variable = .number(evalResult)
                    rawValue = formatted
                } else if let strResult = MarkdownArithmeticEvaluator.evaluateString(expr, state: state), !strResult.isEmpty {
                    variable = .string(strResult)
                    rawValue = strResult
                }
            }
            var resolved = rawValue ?? interp.fallback ?? interp.key
            if let fmt = interp.format, rawValue != nil {
                resolved = MarkdownInterpolation.applyFormat(fmt, to: resolved, variable: variable, now: now, referenceDate: referenceDate)
            }
            var segment = AttributedString(resolved)
            var attrs = run.attributes
            attrs.markdownInterpolation = nil
            if let font = interp.font { attrs.markdownFont = font }
            if let color = interp.color { attrs.markdownColor = color }
            segment.mergeAttributes(attrs)
            result.append(segment)
        }
        return result
    }
}

// MARK: - Format Application

extension MarkdownInterpolation {
    static func resolveVariable(for key: String, in state: [String: MarkdownVariable]) -> MarkdownVariable? {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let direct = state[trimmed] {
            return direct
        }
        let lower = trimmed.lowercased()
        if lower.hasSuffix(".count") || lower.hasSuffix(".length") {
            let suffixLen = lower.hasSuffix(".count") ? 6 : 7
            let arrKey = String(trimmed.dropLast(suffixLen))
            if let v = state[arrKey] ?? MarkdownArrayActionEngine.resolvePath(key: arrKey, in: state) {
                switch v {
                case .array(let a): return .number(Double(a.count))
                case .string(let s): return .number(Double(s.count))
                case .object(let o): return .number(Double(o.count))
                default: return .number(0)
                }
            }
        } else if lower.hasSuffix(".completedcount") {
            let arrKey = String(trimmed.dropLast(15))
            if let v = state[arrKey] ?? MarkdownArrayActionEngine.resolvePath(key: arrKey, in: state),
               case .array(let items) = v {
                let count = items.filter { item in
                    if case .object(let dict) = item,
                       let flag = dict["isCompleted"] ?? dict["completed"] ?? dict["done"] ?? dict["isDone"] {
                        return flag.boolValue == true
                    }
                    return false
                }.count
                return .number(Double(count))
            }
        } else if lower.hasSuffix(".pendingcount") {
            let arrKey = String(trimmed.dropLast(13))
            if let v = state[arrKey] ?? MarkdownArrayActionEngine.resolvePath(key: arrKey, in: state),
               case .array(let items) = v {
                let count = items.filter { item in
                    if case .object(let dict) = item {
                        if let flag = dict["isCompleted"] ?? dict["completed"] ?? dict["done"] ?? dict["isDone"] {
                            return flag.boolValue == false
                        }
                        return true
                    }
                    return false
                }.count
                return .number(Double(count))
            }
        }
        if let pathVal = MarkdownArrayActionEngine.resolvePath(key: trimmed, in: state) {
            return pathVal
        }
        return nil
    }

    static func applyFormat(
        _ format: String,
        to value: String,
        variable: MarkdownVariable?,
        now: Date = Date(),
        referenceDate: Date? = nil
    ) -> String {
        let lower = format.lowercased()
        if lower.hasPrefix("currency") {
            let symbol: String? = {
                if format.contains(":") {
                    let s = String(format.split(separator: ":", maxSplits: 1).last ?? "").trimmingCharacters(in: .whitespaces)
                    return s.isEmpty ? nil : s
                }
                return nil
            }()
            let n: Double? = {
                if let v = variable, case .number(let n) = v { return n }
                return Double(value)
            }()
            if let n { return formatAsCurrency(n, customSymbol: symbol) }
            return value
        }
        if lower.hasPrefix("date:") {
            let pattern = String(format.split(separator: ":", maxSplits: 1).last ?? "").trimmingCharacters(in: .whitespaces)
            if let d = resolveDate(from: value, variable: variable, now: now, referenceDate: referenceDate, allowRelativeOffset: false) {
                let df = DateFormatter()
                df.locale = Locale(identifier: "en_US_POSIX")
                df.dateFormat = pattern.isEmpty ? "yyyy-MM-dd" : pattern
                return df.string(from: d)
            }
            return value
        }
        switch lower {
        case "phone":
            return applyMask("(###) ###-####", to: value)
        case "number", "decimal":
            let n: Double? = {
                if let v = variable, case .number(let n) = v { return n }
                return Double(value)
            }()
            if let n { return formatAsNumber(n) }
            return value
        case "percent":
            let n: Double? = {
                if let v = variable, case .number(let n) = v { return n }
                return Double(value)
            }()
            if let n { return formatAsPercent(n) }
            return value
        case "date":
            if let d = resolveDate(from: value, variable: variable, now: now, referenceDate: referenceDate, allowRelativeOffset: false) {
                return formatDate(d, dateStyle: .medium, timeStyle: .none)
            }
            return value
        case "date-short":
            if let d = resolveDate(from: value, variable: variable, now: now, referenceDate: referenceDate, allowRelativeOffset: false) {
                return formatDate(d, dateStyle: .short, timeStyle: .none)
            }
            return value
        case "date-long":
            if let d = resolveDate(from: value, variable: variable, now: now, referenceDate: referenceDate, allowRelativeOffset: false) {
                return formatDate(d, dateStyle: .long, timeStyle: .none)
            }
            return value
        case "date-time":
            if let d = resolveDate(from: value, variable: variable, now: now, referenceDate: referenceDate, allowRelativeOffset: false) {
                return formatDate(d, dateStyle: .medium, timeStyle: .short)
            }
            return value
        case "uppercase":
            return value.uppercased()
        case "lowercase":
            return value.lowercased()
        case "capitalize":
            return value.capitalized
        case "relativetime", "relative":
            if let d = resolveDate(from: value, variable: variable, now: now, referenceDate: referenceDate, allowRelativeOffset: true) {
                return formatRelativeTime(d, now: now)
            }
            return value
        case "countdown":
            return formatCountdown(from: value, variable: variable, now: now, referenceDate: referenceDate)
        case "list", "display", "text":
            return variable?.displayValue ?? value
        default:
            // Treat as a mask pattern when it contains '#' placeholder characters.
            if format.contains("#") { return applyMask(format, to: value) }
            return value
        }
    }

    private static func resolveDate(
        from value: String,
        variable: MarkdownVariable?,
        now: Date,
        referenceDate: Date?,
        allowRelativeOffset: Bool = true
    ) -> Date? {
        let baseline = referenceDate ?? now
        if let v = variable {
            switch v {
            case .date(let d):
                return d
            case .number(let n):
                if n > 1_000_000_000_000 {
                    return Date(timeIntervalSince1970: n / 1000.0)
                } else if n > 1_000_000_000 || !allowRelativeOffset {
                    return Date(timeIntervalSince1970: n)
                } else {
                    return baseline.addingTimeInterval(n)
                }
            case .string(let s):
                if let d = MarkdownVariable.parseDate(s) { return d }
                if let n = Double(s) {
                    if n > 1_000_000_000_000 {
                        return Date(timeIntervalSince1970: n / 1000.0)
                    } else if n > 1_000_000_000 || !allowRelativeOffset {
                        return Date(timeIntervalSince1970: n)
                    } else {
                        return baseline.addingTimeInterval(n)
                    }
                }
            default:
                break
            }
        }
        if let d = MarkdownVariable.parseDate(value) { return d }
        if let n = Double(value) {
            if n > 1_000_000_000_000 {
                return Date(timeIntervalSince1970: n / 1000.0)
            } else if n > 1_000_000_000 || !allowRelativeOffset {
                return Date(timeIntervalSince1970: n)
            } else {
                return baseline.addingTimeInterval(n)
            }
        }
        return nil
    }

    private static func formatRelativeTime(_ date: Date, now: Date) -> String {
        let diff = now.timeIntervalSince(date)
        if abs(diff) < 15 {
            return "just now"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: now)
    }

    private static func formatCountdown(
        from value: String,
        variable: MarkdownVariable?,
        now: Date,
        referenceDate: Date?
    ) -> String {
        let baseline = referenceDate ?? now
        let elapsed = max(0, now.timeIntervalSince(baseline))

        let remainingSeconds: Int = {
            if let v = variable {
                switch v {
                case .date(let d):
                    return max(0, Int(d.timeIntervalSince(now)))
                case .number(let n):
                    if n > 1_000_000_000_000 {
                        let target = Date(timeIntervalSince1970: n / 1000.0)
                        return max(0, Int(target.timeIntervalSince(now)))
                    } else if n > 1_000_000_000 {
                        let target = Date(timeIntervalSince1970: n)
                        return max(0, Int(target.timeIntervalSince(now)))
                    } else {
                        return max(0, Int(n - elapsed))
                    }
                case .string(let s):
                    if let d = MarkdownVariable.parseDate(s) {
                        return max(0, Int(d.timeIntervalSince(now)))
                    }
                    if let n = Double(s) {
                        if n > 1_000_000_000_000 {
                            let target = Date(timeIntervalSince1970: n / 1000.0)
                            return max(0, Int(target.timeIntervalSince(now)))
                        } else if n > 1_000_000_000 {
                            let target = Date(timeIntervalSince1970: n)
                            return max(0, Int(target.timeIntervalSince(now)))
                        } else {
                            return max(0, Int(n - elapsed))
                        }
                    }
                default:
                    break
                }
            }
            if let d = MarkdownVariable.parseDate(value) {
                return max(0, Int(d.timeIntervalSince(now)))
            }
            if let n = Double(value) {
                if n > 1_000_000_000_000 {
                    let target = Date(timeIntervalSince1970: n / 1000.0)
                    return max(0, Int(target.timeIntervalSince(now)))
                } else if n > 1_000_000_000 {
                    let target = Date(timeIntervalSince1970: n)
                    return max(0, Int(target.timeIntervalSince(now)))
                } else {
                    return max(0, Int(n - elapsed))
                }
            }
            return 0
        }()

        if remainingSeconds <= 0 {
            return "00:00"
        }
        let hours = remainingSeconds / 3600
        let minutes = (remainingSeconds % 3600) / 60
        let seconds = remainingSeconds % 60
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    // Fills '#' placeholders in mask with consecutive digits from value.
    private static func applyMask(_ mask: String, to value: String) -> String {
        let digits = value.filter(\.isNumber)
        var result = ""
        var digitIndex = digits.startIndex
        for ch in mask {
            if ch == "#" {
                guard digitIndex < digits.endIndex else { break }
                result.append(digits[digitIndex])
                digitIndex = digits.index(after: digitIndex)
            } else {
                result.append(ch)
            }
        }
        return result
    }

    private static func formatAsCurrency(_ n: Double, customSymbol: String? = nil) -> String {
        let f = NumberFormatter()
        f.numberStyle = .currency
        if let customSymbol {
            f.currencySymbol = customSymbol
        }
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: n)) ?? String(format: "%@%.2f", customSymbol ?? "$", n)
    }

    private static func formatAsNumber(_ n: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: n)) ?? String(n)
    }

    private static func formatAsPercent(_ n: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .percent
        f.maximumFractionDigits = 1
        return f.string(from: NSNumber(value: n)) ?? "\(n)%"
    }

    private static func formatDate(_ d: Date, dateStyle: DateFormatter.Style, timeStyle: DateFormatter.Style) -> String {
        let f = DateFormatter()
        f.dateStyle = dateStyle
        f.timeStyle = timeStyle
        return f.string(from: d)
    }
}

// MARK: - String Interpolation

extension String {
    // Resolves {{key}}, {{key|fallback}}, {{key||format}}, {{key|fallback|format}},
    // and brace-block style tokens {{key}{style}} in a plain string (e.g. URL templates).
    // Style annotations are stripped — only the resolved value is substituted.
    func resolvingInterpolations(state: [String: MarkdownVariable], now: Date = Date(), referenceDate: Date? = nil) -> String {
        var result = ""
        var pos = startIndex
        while pos < endIndex {
            guard self[pos] == "{" else { result.append(self[pos]); pos = index(after: pos); continue }
            let next = index(after: pos)
            guard next < endIndex, self[next] == "{" else { result.append(self[pos]); pos = index(after: pos); continue }
            let contentStart = index(after: next)
            var cur = contentStart
            var found = false
            while cur < endIndex {
                if self[cur] == "}" {
                    let afterFirst = index(after: cur)
                    if afterFirst < endIndex, self[afterFirst] == "}" {
                        let content = String(self[contentStart..<cur]).trimmingCharacters(in: .whitespaces)
                        if !content.isEmpty {
                            // Strip trailing brace-block style annotation; style is ignored here.
                            let (core, _) = extractInterpolationStyleBlock(from: content)
                            // Split on unescaped pipes; 4th+ segments (style) are ignored.
                            let allSegs = splitInterpolationPipes(core)
                            let (key, fallback, format) = parseInterpolationSegments(Array(allSegs.prefix(3)))
                            if !key.isEmpty {
                                var variable = MarkdownInterpolation.resolveVariable(for: key, in: state)
                                var rawValue = variable.map(\.interpolationValue).flatMap { $0.isEmpty ? nil : $0 }
                                let isDateRaw: Bool = {
                                    if case .date = variable { return true }
                                    if let raw = rawValue, MarkdownVariable.parseDate(raw) != nil { return true }
                                    return false
                                }()
                                let exprToEval: String? = {
                                    if !isDateRaw, let raw = rawValue, MarkdownArithmeticEvaluator.hasArithmeticOperators(raw) {
                                        return raw
                                    }
                                    if MarkdownArithmeticEvaluator.hasArithmeticOperators(key),
                                       MarkdownVariable.parseDate(key) == nil {
                                        return key
                                    }
                                    return nil
                                }()
                                if let expr = exprToEval {
                                    if let evalResult = MarkdownArithmeticEvaluator.evaluate(expr, state: state) {
                                        let formatted: String
                                        if evalResult.truncatingRemainder(dividingBy: 1) == 0 {
                                            formatted = String(Int(evalResult))
                                        } else {
                                            let rounded = (evalResult * 10000).rounded() / 10000
                                            formatted = rounded.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(rounded)) : String(rounded)
                                        }
                                        variable = .number(evalResult)
                                        rawValue = formatted
                                    } else if let strResult = MarkdownArithmeticEvaluator.evaluateString(expr, state: state), !strResult.isEmpty {
                                        variable = .string(strResult)
                                        rawValue = strResult
                                    }
                                }
                                var value = rawValue ?? fallback ?? key
                                if let fmt = format {
                                    value = MarkdownInterpolation.applyFormat(fmt, to: value, variable: variable, now: now, referenceDate: referenceDate)
                                }
                                result += value
                            }
                        }
                        pos = index(after: afterFirst)
                        found = true
                        break
                    }
                }
                cur = index(after: cur)
            }
            if !found { result.append(self[pos]); pos = index(after: pos) }
        }
        return result
    }
}

// MARK: - Interpolation Parsing Helpers
// Internal utilities shared between InterpolationInlineHandler and String.resolvingInterpolations.

/// Splits `content` on unescaped '|' characters.
/// '\\|' is treated as a literal pipe and unescaped in the resulting segments.
func splitInterpolationPipes(_ content: String) -> [String] {
    var segments: [String] = []
    var current = ""
    var idx = content.startIndex
    while idx < content.endIndex {
        let c = content[idx]
        if c == "\\" {
            let nxt = content.index(after: idx)
            if nxt < content.endIndex && content[nxt] == "|" {
                current.append("|")
                idx = content.index(after: nxt)
                continue
            }
        }
        if c == "|" {
            segments.append(current)
            current = ""
        } else {
            current.append(c)
        }
        idx = content.index(after: idx)
    }
    segments.append(current)
    return segments
}

/// Detects a brace-block style segment using the "}{" adjacent pair as separator.
/// Handles two forms:
///   - "core}{style"  — style's closing "}" is shared with the interpolation "}}" closer
///   - "core}{style}" — style's closing "}" is embedded in the content
/// Scans RTL for the rightmost "{" immediately preceded by "}"; strips a trailing "}"
/// from the style when present. Returns (core, style) when found; (original, nil) otherwise.
func extractInterpolationStyleBlock(from content: String) -> (core: String, style: String?) {
    var idx = content.endIndex
    while idx > content.startIndex {
        let curIdx = content.index(before: idx)
        if content[curIdx] == "{" && curIdx > content.startIndex {
            let prevIdx = content.index(before: curIdx)
            if content[prevIdx] == "}" {
                var style = String(content[content.index(after: curIdx)...])
                if style.hasSuffix("}") { style = String(style.dropLast()) }
                let core = String(content[..<prevIdx])
                return (core, style.isEmpty ? nil : style)
            }
        }
        idx = curIdx
    }
    return (content, nil)
}

/// Checks if a string matches a known interpolation format keyword or mask pattern.
func isKnownInterpolationFormat(_ str: String) -> Bool {
    let lower = str.trimmingCharacters(in: .whitespaces).lowercased()
    let known: Set<String> = [
        "currency", "number", "decimal", "percent", "phone",
        "date", "date-short", "date-long", "date-time",
        "uppercase", "lowercase", "capitalize",
        "list", "display", "text",
        "relativetime", "relative", "countdown"
    ]
    if known.contains(lower) { return true }
    if lower.hasPrefix("currency:") || lower.hasPrefix("date:") { return true }
    if str.contains("#") { return true }
    return false
}

/// Extracts key, fallback, and format from up to 3 pipe-separated segments.
func parseInterpolationSegments(_ segments: [String]) -> (key: String, fallback: String?, format: String?) {
    let key = segments[0].trimmingCharacters(in: .whitespaces)
    if segments.count == 2 {
        let seg1 = segments[1].trimmingCharacters(in: .whitespaces)
        if isKnownInterpolationFormat(seg1) {
            return (key, nil, seg1)
        } else {
            return (key, seg1.isEmpty ? nil : seg1, nil)
        }
    }
    let fallback: String? = segments.count >= 2 ? {
        let fb = segments[1].trimmingCharacters(in: .whitespaces)
        return fb.isEmpty ? nil : fb
    }() : nil
    let format: String? = segments.count >= 3 ? {
        let fmt = segments[2].trimmingCharacters(in: .whitespaces)
        return fmt.isEmpty ? nil : fmt
    }() : nil
    return (key, fallback, format)
}
