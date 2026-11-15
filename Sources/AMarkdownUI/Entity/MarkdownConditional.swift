//
//  MarkdownConditional.swift
//  MarkdownUI
//
import Foundation

public struct MarkdownConditionalBranch: Sendable {
    public let caseValue: String
    public let transitionDelay: Double?
    public let transitionTarget: String?
    public let announcement: String?
    let blocks: [ParsedBlockType]

    init(
        caseValue: String,
        transitionDelay: Double? = nil,
        transitionTarget: String? = nil,
        announcement: String? = nil,
        blocks: [ParsedBlockType] = []
    ) {
        self.caseValue = caseValue
        self.transitionDelay = transitionDelay
        self.transitionTarget = transitionTarget
        self.announcement = announcement
        self.blocks = blocks
    }
}

public struct MarkdownConditional: Sendable {
    public enum Kind: Sendable {
        case ifElse(expr: MarkdownRuleExpr)
        case switchCase(variable: String)
    }

    public let id: String
    public let kind: Kind
    public let announcement: String?
    public let branches: [MarkdownConditionalBranch]
    let trueView: [ParsedBlockType]
    let falseView: [ParsedBlockType]

    // Backwards-compatible initializer for binary if/else
    init(id: String, expr: MarkdownRuleExpr, trueView: [ParsedBlockType], falseView: [ParsedBlockType], announcement: String? = nil) {
        self.id = id
        self.kind = .ifElse(expr: expr)
        self.announcement = announcement
        self.branches = []
        self.trueView = trueView
        self.falseView = falseView
    }

    // Initializer for multi-branch switch/case
    init(
        id: String,
        variable: String,
        branches: [MarkdownConditionalBranch],
        defaultBlocks: [ParsedBlockType] = []
    ) {
        self.id = id
        self.kind = .switchCase(variable: variable)
        self.announcement = nil
        self.branches = branches
        self.trueView = []
        self.falseView = defaultBlocks
    }

    // Property for backwards compatibility with any code accessing .expr
    public var expr: MarkdownRuleExpr {
        switch kind {
        case .ifElse(let e): return e
        case .switchCase: return .truthy("")
        }
    }
}
