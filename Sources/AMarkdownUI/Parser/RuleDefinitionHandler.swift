//
//  RuleDefinitionHandler.swift
//  MarkdownUI
//
import Foundation

/// Handles declarative validation rules (`/// field: rule -> "error"` or `/// field: rule`).
/// Priority: 4 (before CommentHandler).
final class RuleDefinitionHandler: MarkdownLineHandler {
    unowned let parser: any MarkdownParserContext

    init(parser: any MarkdownParserContext) {
        self.parser = parser
    }

    func handle(line: String, trimmed: String) -> Bool {
        guard trimmed.hasPrefix("///") else { return false }
        let rest = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        guard !rest.isEmpty else { return true }

        let lhsPart: String
        let errorMessageOpt: String?
        if let arrowRange = rest.range(of: "->") {
            lhsPart = String(rest[..<arrowRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            let msgRaw = String(rest[arrowRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            if (msgRaw.hasPrefix("\"") && msgRaw.hasSuffix("\"") && msgRaw.count >= 2) ||
               (msgRaw.hasPrefix("'") && msgRaw.hasSuffix("'") && msgRaw.count >= 2) {
                errorMessageOpt = String(msgRaw.dropFirst().dropLast())
            } else {
                errorMessageOpt = msgRaw
            }
        } else {
            lhsPart = rest
            errorMessageOpt = nil
        }

        let field: String
        var ruleExprStr: String

        // Extract leading identifier token
        var identEnd = lhsPart.startIndex
        if identEnd < lhsPart.endIndex && lhsPart[identEnd] == "!" {
            // e.g. /// !email -> "Required"
            let afterBang = lhsPart.index(after: identEnd)
            var cur = afterBang
            while cur < lhsPart.endIndex && (lhsPart[cur].isLetter || lhsPart[cur].isNumber || lhsPart[cur] == "_" || lhsPart[cur] == "-" || lhsPart[cur] == ".") {
                cur = lhsPart.index(after: cur)
            }
            let ident = String(lhsPart[afterBang..<cur])
            field = ident
            ruleExprStr = lhsPart
        } else {
            while identEnd < lhsPart.endIndex && (lhsPart[identEnd].isLetter || lhsPart[identEnd].isNumber || lhsPart[identEnd] == "_" || lhsPart[identEnd] == "-" || lhsPart[identEnd] == ".") {
                identEnd = lhsPart.index(after: identEnd)
            }
            let firstIdent = String(lhsPart[..<identEnd]).trimmingCharacters(in: .whitespaces)
            guard !firstIdent.isEmpty else { return true }
            field = firstIdent
            let afterIdent = String(lhsPart[identEnd...]).trimmingCharacters(in: .whitespaces)
            if afterIdent.hasPrefix(":") {
                ruleExprStr = String(afterIdent.dropFirst()).trimmingCharacters(in: .whitespaces)
            } else if afterIdent.isEmpty {
                ruleExprStr = "!\(field)"
            } else {
                let lowerAfter = afterIdent.lowercased()
                if lowerAfter.hasPrefix("empty") || lowerAfter.hasPrefix("!empty") ||
                   lowerAfter.hasPrefix("length") || lowerAfter.hasPrefix("!length") ||
                   lowerAfter.hasPrefix("matches") || lowerAfter.hasPrefix("!matches") ||
                   lowerAfter == "required" {
                    ruleExprStr = afterIdent
                } else {
                    ruleExprStr = lhsPart
                }
            }
        }

        if ruleExprStr.lowercased() == "required" {
            ruleExprStr = "!\(field)"
        } else if let firstChar = ruleExprStr.first, ["<", ">", "=", "~", "%", "#"].contains(firstChar) {
            ruleExprStr = "\(field) \(ruleExprStr)"
        } else if ruleExprStr.hasPrefix("!=") {
            ruleExprStr = "\(field) \(ruleExprStr)"
        }

        let errorMessage = errorMessageOpt ?? "Invalid \(field)"

        if let expr = MarkdownRuleExprParser.parse(ruleExprStr, contextField: field) {
            let rule = MarkdownInputValidationRule(failsIf: expr, errorMessage: errorMessage)
            var current = parser.parsedRules[field] ?? []
            current.append(rule)
            parser.parsedRules[field] = current
        }

        return true
    }
}

