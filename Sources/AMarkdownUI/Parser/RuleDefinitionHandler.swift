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
        guard let colonIdx = rest.firstIndex(of: ":") else { return true }

        let field = String(rest[..<colonIdx]).trimmingCharacters(in: .whitespaces)
        let rulePart = String(rest[rest.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)

        let ruleExprStr: String
        let errorMessage: String
        if let arrowRange = rulePart.range(of: "->") {
            ruleExprStr = String(rulePart[..<arrowRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            let msgRaw = String(rulePart[arrowRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            if (msgRaw.hasPrefix("\"") && msgRaw.hasSuffix("\"") && msgRaw.count >= 2) ||
               (msgRaw.hasPrefix("'") && msgRaw.hasSuffix("'") && msgRaw.count >= 2) {
                errorMessage = String(msgRaw.dropFirst().dropLast())
            } else {
                errorMessage = msgRaw
            }
        } else {
            ruleExprStr = rulePart
            errorMessage = "Invalid \(field)"
        }

        if let expr = MarkdownRuleExprParser.parse(ruleExprStr, contextField: field) {
            let rule = MarkdownInputValidationRule(failsIf: expr, errorMessage: errorMessage)
            var current = parser.parsedRules[field] ?? []
            current.append(rule)
            parser.parsedRules[field] = current
        }

        return true
    }
}

