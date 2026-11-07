//
//  MarkdownParserContext.swift
//  MarkdownUI
//
import Foundation

// The interface block and inline handlers depend on.
// Decouples handlers from MarkdownSAXParser; enables mock injection for unit tests.
protocol MarkdownParserContext: AnyObject {
    func emitStart(_ tag: MarkdownTag)
    func emitEnd(_ tag: MarkdownTag)
    func emitCharacters(_ text: String)
    func closeImplicitBlocks(excluding: (any MarkdownImplicitCloseHandler)?)
    func parseInlineContent(_ text: String)
    func countLeadingSpaces(_ line: String) -> Int
    func checkOrderedListPrefix(_ text: String) -> (Int, String)?

    // Used by LoopHandler to re-process expanded template lines.
    func processLine(_ line: String)
    // Shared record storage populated by DataVariableHandler and read by LoopHandler.
    var parsedRecords: [String: [[String: MarkdownVariable]]] { get set }
    // Scalar variable storage populated by DataVariableHandler and read by LoopHandler.
    var parsedVariables: [String: MarkdownVariable] { get set }
    // Declarative rules populated by RuleDefinitionHandler.
    var parsedRules: [String: [MarkdownInputValidationRule]] { get set }

    /// Reports an authoring or parsing diagnostic (warning or error) to diagnostic delegates.
    func reportDiagnostic(_ diagnostic: MarkdownParserDiagnostic)
    func reportDiagnostic(_ message: String, severity: MarkdownParserDiagnostic.Severity)
}

extension MarkdownParserContext {
    var parsedRules: [String: [MarkdownInputValidationRule]] {
        get { [:] }
        set {}
    }
    func closeImplicitBlocks() { closeImplicitBlocks(excluding: nil) }
    func reportDiagnostic(_ diagnostic: MarkdownParserDiagnostic) {}
    func reportDiagnostic(_ message: String, severity: MarkdownParserDiagnostic.Severity = .warning) {
        reportDiagnostic(MarkdownParserDiagnostic(severity: severity, message: message))
    }
}
