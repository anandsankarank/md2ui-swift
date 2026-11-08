//
//  MarkdownInputValidationRule.swift
//  MarkdownUI
//
import Foundation

public typealias MarkdownValidationRule = MarkdownInputValidationRule

public struct MarkdownInputValidationRule: Equatable, Hashable, Sendable {
    public let failsIf: MarkdownRuleExpr
    public let errorMessage: String

    public init(failsIf: MarkdownRuleExpr, errorMessage: String) {
        self.failsIf = failsIf
        self.errorMessage = errorMessage
    }
}
