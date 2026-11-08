//
//  MarkdownSAXParser.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//
import Foundation

// MARK: - Delegate

protocol MarkdownSAXParserDelegate: AnyObject {
    func parserDidStartDocument()
    func parserDidEndDocument()
    func parserDidStartElement(_ tag: MarkdownTag)
    func parserDidEndElement(_ tag: MarkdownTag)
    func parserFoundCharacters(_ text: String)
}

// MARK: - Parser

final class MarkdownSAXParser: @unchecked Sendable {
    private let markdown: String
    weak var delegate: MarkdownSAXParserDelegate?
    public weak var diagnosticDelegate: (any MarkdownParserDiagnosticDelegate)?

    // Shared storage populated by data-block handlers and consumed by LoopHandler.
    var parsedRecords: [String: [[String: MarkdownVariable]]] = [:]
    var parsedVariables: [String: MarkdownVariable] = [:]
    var parsedRules: [String: [MarkdownInputValidationRule]] = [:]

    private var registry: MarkdownHandlerRegistry
    private lazy var inlineHandlers: [any MarkdownInlineHandler] = registry.makeInlineHandlers()
    private lazy var lineHandlers: [any MarkdownLineHandler] = registry.makeLineHandlers(for: self)

    init(markdown: String, registry: MarkdownHandlerRegistry = .shared) {
        self.markdown = markdown
        self.registry = registry
    }

    // MARK: - Asynchronous Parsing API

    static func parseAsync(
        markdown: String,
        externalData: [String: MarkdownInputData]? = nil
    ) async -> MarkdownParsedDocument {
        let parser = MarkdownSAXParser(markdown: markdown)
        if let externalData {
            for (key, inputData) in externalData {
                if let records = inputData.asRecords() {
                    parser.parsedRecords[key] = records
                }
                for (flatKey, flatVal) in inputData.flatten(prefix: key) {
                    parser.parsedVariables[flatKey] = flatVal
                }
            }
        }
        return await MainActor.run {
            let accumulator = MarkdownUIAccumulator()
            parser.delegate = accumulator
            parser.parse()
            var pRegistry = MarkdownRegistry<MarkdownPanelData>()
            var fRegistry = MarkdownRegistry<MarkdownFootnoteData>()
            for block in accumulator.UIBlocks {
                if case .panel(let type, let rawMarkdown) = block {
                    pRegistry.definitions[type.id] = MarkdownPresentationCoordinator.makePanelData(panel: type, rawMarkdown: rawMarkdown)
                } else if case .footnoteDefinition(let defId, let number, let text) = block {
                    fRegistry.definitions[defId] = MarkdownFootnoteData(id: defId, number: number, text: text)
                }
            }
            return MarkdownParsedDocument(
                blocks: accumulator.UIBlocks,
                parsedVariables: parser.parsedVariables,
                parsedRecords: parser.parsedRecords,
                parsedRules: parser.parsedRules,
                panelRegistry: pRegistry,
                footnoteRegistry: fRegistry
            )
        }
    }

    // MARK: - Authoring Diagnostics / Linting

    public static func lint(_ markdown: String) -> [MarkdownParserDiagnostic] {
        final class Collector: MarkdownParserDiagnosticDelegate, @unchecked Sendable {
            var diagnostics: [MarkdownParserDiagnostic] = []
            func parserDidEmitDiagnostic(_ diagnostic: MarkdownParserDiagnostic) {
                diagnostics.append(diagnostic)
            }
        }
        let collector = Collector()
        let lines = markdown.components(separatedBy: .newlines)
        struct FenceEntry {
            let fence: String
            let line: Int
            let isChart: Bool
            var hasTable: Bool
        }
        var fenceStack: [FenceEntry] = []
        var inComment = false
        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let lineNum = index + 1
            if inComment {
                if trimmed.contains("-->") {
                    inComment = false
                }
                continue
            }
            if trimmed.hasPrefix("<!--") {
                if !trimmed.contains("-->") {
                    inComment = true
                }
                continue
            }
            if trimmed.hasPrefix("//") {
                continue
            }

            if trimmed.hasPrefix("|") && trimmed.hasSuffix("|") && !fenceStack.isEmpty {
                fenceStack[fenceStack.count - 1].hasTable = true
            }

            if trimmed.hasPrefix(":::") {
                if trimmed == ":::" {
                    if let last = fenceStack.last, last.fence == ":::" {
                        _ = fenceStack.popLast()
                        if last.isChart && !last.hasTable {
                            collector.diagnostics.append(
                                MarkdownParserDiagnostic(
                                    line: last.line,
                                    severity: .warning,
                                    message: "Chart container opened at line \(last.line) contains no markdown table"
                                )
                            )
                        }
                    } else {
                        collector.diagnostics.append(MarkdownParserDiagnostic(line: lineNum, severity: .warning, message: "Unmatched closing container fence ':::'"))
                    }
                } else {
                    let remainder = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    if GroupHandler.parseSingleLine(remainder: remainder) == nil && !MediaHandler.parseSingleLine(remainder: remainder) {
                        let firstToken = remainder.split(separator: " ").first.map(String.init) ?? ""
                        let isChart = MarkdownGroup.Style.style(for: firstToken).isChart
                        fenceStack.append(FenceEntry(fence: ":::", line: lineNum, isChart: isChart, hasTable: false))
                    }
                }
            } else if trimmed.hasPrefix("???") {
                if trimmed == "???" {
                    if fenceStack.last?.fence == "???" {
                        _ = fenceStack.popLast()
                    } else {
                        collector.diagnostics.append(MarkdownParserDiagnostic(line: lineNum, severity: .warning, message: "Unmatched closing input fence '???'"))
                    }
                } else {
                    let remainder = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    if MarkdownInputHandler.parseSingleLine(remainder: remainder) == nil {
                        fenceStack.append(FenceEntry(fence: "???", line: lineNum, isChart: false, hasTable: false))
                    }
                }
            } else if trimmed.hasPrefix("|||") {
                if trimmed == "|||" {
                    if fenceStack.last?.fence == "|||" {
                        _ = fenceStack.popLast()
                    } else {
                        collector.diagnostics.append(MarkdownParserDiagnostic(line: lineNum, severity: .warning, message: "Unmatched closing conditional fence '|||'"))
                    }
                } else {
                    fenceStack.append(FenceEntry(fence: "|||", line: lineNum, isChart: false, hasTable: false))
                }
            } else if trimmed.hasPrefix("^^^") {
                if trimmed == "^^^" {
                    if fenceStack.last?.fence == "^^^" {
                        _ = fenceStack.popLast()
                    } else {
                        collector.diagnostics.append(MarkdownParserDiagnostic(line: lineNum, severity: .warning, message: "Unmatched closing accordion fence '^^^'"))
                    }
                } else {
                    fenceStack.append(FenceEntry(fence: "^^^", line: lineNum, isChart: false, hasTable: false))
                }
            }
        }
        for unclosed in fenceStack {
            collector.diagnostics.append(
                MarkdownParserDiagnostic(
                    line: unclosed.line,
                    severity: .error,
                    message: "Unclosed block fence '\(unclosed.fence)' opened at line \(unclosed.line)"
                )
            )
        }
        return collector.diagnostics
    }

    // MARK: - Dynamic Registration API (Static / Global)

    static func registerLineHandler(
        placement: MarkdownHandlerPlacement = .standard,
        factory: @escaping MarkdownLineHandlerFactory
    ) {
        MarkdownHandlerRegistry.shared.registerLineHandler(placement: placement, factory: factory)
    }

    static func registerLineHandler<T: MarkdownLineHandlerProvider>(
        _ provider: T.Type,
        placement: MarkdownHandlerPlacement? = nil
    ) {
        MarkdownHandlerRegistry.shared.registerLineHandler(provider, placement: placement)
    }

    static func register<T: MarkdownLineHandlerProvider>(_ provider: T.Type) {
        MarkdownHandlerRegistry.shared.registerLineHandler(provider)
    }

    static func registerInlineHandler(
        placement: MarkdownInlinePlacement = .standard,
        factory: @escaping MarkdownInlineHandlerFactory
    ) {
        MarkdownHandlerRegistry.shared.registerInlineHandler(placement: placement, factory: factory)
    }

    static func registerInlineHandler<T: MarkdownInlineHandlerProvider>(
        _ provider: T.Type,
        placement: MarkdownInlinePlacement? = nil
    ) {
        MarkdownHandlerRegistry.shared.registerInlineHandler(provider, placement: placement)
    }

    static func register<T: MarkdownInlineHandlerProvider>(_ provider: T.Type) {
        MarkdownHandlerRegistry.shared.registerInlineHandler(provider)
    }

    static func resetHandlerRegistryToDefaults() {
        MarkdownHandlerRegistry.shared.resetToDefaults()
    }

    // MARK: - Dynamic Registration API (Instance Scoped)

    func registerLineHandler(
        placement: MarkdownHandlerPlacement = .standard,
        factory: @escaping MarkdownLineHandlerFactory
    ) {
        if registry === MarkdownHandlerRegistry.shared {
            registry = registry.clone()
        }
        registry.registerLineHandler(placement: placement, factory: factory)
        lineHandlers = registry.makeLineHandlers(for: self)
    }

    func registerLineHandler<T: MarkdownLineHandlerProvider>(
        _ provider: T.Type,
        placement: MarkdownHandlerPlacement? = nil
    ) {
        if registry === MarkdownHandlerRegistry.shared {
            registry = registry.clone()
        }
        registry.registerLineHandler(provider, placement: placement)
        lineHandlers = registry.makeLineHandlers(for: self)
    }

    func registerInlineHandler(
        placement: MarkdownInlinePlacement = .standard,
        factory: @escaping MarkdownInlineHandlerFactory
    ) {
        if registry === MarkdownHandlerRegistry.shared {
            registry = registry.clone()
        }
        registry.registerInlineHandler(placement: placement, factory: factory)
        inlineHandlers = registry.makeInlineHandlers()
    }

    func registerInlineHandler<T: MarkdownInlineHandlerProvider>(
        _ provider: T.Type,
        placement: MarkdownInlinePlacement? = nil
    ) {
        if registry === MarkdownHandlerRegistry.shared {
            registry = registry.clone()
        }
        registry.registerInlineHandler(provider, placement: placement)
        inlineHandlers = registry.makeInlineHandlers()
    }

    // MARK: - Parse Entry Point

    func parse() {
        guard let delegate = delegate else { return }
        resetParseState()
        delegate.parserDidStartDocument()
        for line in markdown.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            for handler in lineHandlers {
                if handler.handle(line: line, trimmed: trimmed) { break }
            }
        }
        closeImplicitBlocks()
        finalizeDocument()
        delegate.parserDidEndDocument()
    }

    // MARK: - State Reset

    private var isFirstParse = true
    private var initialRecords: [String: [[String: MarkdownVariable]]] = [:]
    private var initialVariables: [String: MarkdownVariable] = [:]

    private func resetParseState() {
        if isFirstParse {
            initialRecords = parsedRecords
            initialVariables = parsedVariables
            isFirstParse = false
        } else {
            parsedRecords = initialRecords
            parsedVariables = initialVariables
        }
        lineHandlers.forEach {
            if let handler = $0 as? MarkdownResettableHandler { handler.reset() }
        }
    }

    // MARK: - Line Re-injection (used by LoopHandler during template expansion)

    func processLine(_ line: String) {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        for handler in lineHandlers {
            if handler.handle(line: line, trimmed: trimmed) { break }
        }
    }

    // MARK: - Cross-Handler Operations
    // Called by handlers that need to close implicit blocks before opening new ones.
    // A handler can pass itself as `excluding` to close all *other* implicit-close handlers
    // without closing itself (used by List/Table for their mutual-exclusion handshake).

    func closeImplicitBlocks(excluding excluded: (any MarkdownImplicitCloseHandler)? = nil) {
        lineHandlers.forEach {
            guard let handler = $0 as? any MarkdownImplicitCloseHandler else { return }
            if let excluded, handler === excluded { return }
            handler.close()
        }
    }

    // MARK: - End-of-Document Cleanup

    private func finalizeDocument() {
        lineHandlers.forEach {
            if let handler = $0 as? MarkdownFinalizableHandler {
                handler.finalize()
            }
        }
    }

    // MARK: - Inline Content Parser (shared utility, called by all block handlers)

    func parseInlineContent(_ text: String) {
        var context = InlineParseContext(parser: self)
        var index = text.startIndex
        while index < text.endIndex {
            var matched = false
            for handler in inlineHandlers {
                if let next = handler.parse(in: text, at: index, context: &context) {
                    index = next; matched = true; break
                }
            }
            if !matched {
                context.textBuffer.append(text[index])
                index = text.index(after: index)
            }
        }
        context.flush()
    }

    // MARK: - Utilities

    func countLeadingSpaces(_ line: String) -> Int {
        var count = 0
        for ch in line {
            if ch == " " { count += 1 } else if ch == "\t" { count += 4 } else { break }
        }
        return count
    }

    func checkOrderedListPrefix(_ text: String) -> (Int, String)? {
        let pattern = #"^([0-9]+)\.\s+(.*)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        let numStr = String(text[Range(match.range(at: 1), in: text)!])
        let contentStr = String(text[Range(match.range(at: 2), in: text)!])
        return (Int(numStr) ?? 1, contentStr)
    }
}

// MARK: - MarkdownParserContext Conformance

extension MarkdownSAXParser: MarkdownParserContext {
    func emitStart(_ tag: MarkdownTag) { delegate?.parserDidStartElement(tag) }
    func emitEnd(_ tag: MarkdownTag) { delegate?.parserDidEndElement(tag) }
    func emitCharacters(_ text: String) { delegate?.parserFoundCharacters(text) }
    func reportDiagnostic(_ diagnostic: MarkdownParserDiagnostic) {
        diagnosticDelegate?.parserDidEmitDiagnostic(diagnostic)
    }
    func reportDiagnostic(_ message: String, severity: MarkdownParserDiagnostic.Severity = .warning) {
        diagnosticDelegate?.parserDidEmitDiagnostic(MarkdownParserDiagnostic(severity: severity, message: message))
    }
}
