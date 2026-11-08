//
//  MarkdownParserDiagnostic.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import Foundation

public struct MarkdownParserDiagnostic: Sendable, Equatable {
    public enum Severity: String, Sendable, Equatable {
        case warning
        case error
    }

    public let line: Int?
    public let severity: Severity
    public let message: String

    public init(line: Int? = nil, severity: Severity = .warning, message: String) {
        self.line = line
        self.severity = severity
        self.message = message
    }
}

public protocol MarkdownParserDiagnosticDelegate: AnyObject, Sendable {
    func parserDidEmitDiagnostic(_ diagnostic: MarkdownParserDiagnostic)
}

public struct MarkdownParsedDocument: Sendable {
    let blocks: [ParsedBlockType]
    public let parsedVariables: [String: MarkdownVariable]
    public let parsedRecords: [String: [[String: MarkdownVariable]]]
    public let parsedRules: [String: [MarkdownInputValidationRule]]
    let panelRegistry: MarkdownRegistry<MarkdownPanelData>
    let footnoteRegistry: MarkdownRegistry<MarkdownFootnoteData>

    init(
        blocks: [ParsedBlockType] = [],
        parsedVariables: [String: MarkdownVariable] = [:],
        parsedRecords: [String: [[String: MarkdownVariable]]] = [:],
        parsedRules: [String: [MarkdownInputValidationRule]] = [:],
        panelRegistry: MarkdownRegistry<MarkdownPanelData> = MarkdownRegistry(),
        footnoteRegistry: MarkdownRegistry<MarkdownFootnoteData> = MarkdownRegistry()
    ) {
        self.blocks = blocks
        self.parsedVariables = parsedVariables
        self.parsedRecords = parsedRecords
        self.parsedRules = parsedRules
        self.panelRegistry = panelRegistry
        self.footnoteRegistry = footnoteRegistry
    }
}
