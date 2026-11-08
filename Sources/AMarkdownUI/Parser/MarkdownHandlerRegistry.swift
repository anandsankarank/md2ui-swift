//
//  MarkdownHandlerRegistry.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/7/26.
//

import Foundation

// MARK: - Placement Options

enum MarkdownHandlerPlacement {
    /// Placed before the catch-all ParagraphHandler (standard for content blocks).
    case standard
    /// Placed at the very beginning of the handler chain (before preprocessors).
    case first
    /// Placed immediately before the specified handler type.
    case before(any MarkdownLineHandler.Type)
    /// Placed immediately after the specified handler type.
    case after(any MarkdownLineHandler.Type)
}

enum MarkdownInlinePlacement {
    /// Placed before the catch-all BoldItalicInlineHandler.
    case standard
    /// Placed at the very beginning of the inline handler chain.
    case first
    /// Placed immediately before the specified inline handler type.
    case before(any MarkdownInlineHandler.Type)
    /// Placed immediately after the specified inline handler type.
    case after(any MarkdownInlineHandler.Type)
    /// Placed at the very end of the inline handler chain.
    case last
}

// MARK: - Factory Closures & Provider Protocols

typealias MarkdownLineHandlerFactory = @Sendable (any MarkdownParserContext) -> any MarkdownLineHandler
typealias MarkdownInlineHandlerFactory = @Sendable () -> any MarkdownInlineHandler

protocol MarkdownLineHandlerProvider: Sendable {
    static var defaultPlacement: MarkdownHandlerPlacement { get }
    static func makeHandler(parser: any MarkdownParserContext) -> any MarkdownLineHandler
}

extension MarkdownLineHandlerProvider {
    static var defaultPlacement: MarkdownHandlerPlacement { .standard }
}

protocol MarkdownInlineHandlerProvider: Sendable {
    static var defaultPlacement: MarkdownInlinePlacement { get }
    static func makeHandler() -> any MarkdownInlineHandler
}

extension MarkdownInlineHandlerProvider {
    static var defaultPlacement: MarkdownInlinePlacement { .standard }
}

// MARK: - Handler Registry

final class MarkdownHandlerRegistry: @unchecked Sendable {
    static let shared = MarkdownHandlerRegistry()

    struct LineRegistration: @unchecked Sendable {
        let handlerType: (any MarkdownLineHandler.Type)?
        let factory: MarkdownLineHandlerFactory
    }

    struct InlineRegistration: @unchecked Sendable {
        let handlerType: (any MarkdownInlineHandler.Type)?
        let factory: MarkdownInlineHandlerFactory
    }

    private let lock = NSLock()
    private var lineRegistrations: [LineRegistration] = []
    private var inlineRegistrations: [InlineRegistration] = []

    init(empty: Bool = false) {
        if !empty {
            registerDefaults()
        }
    }

    func registerLineHandler(
        type: (any MarkdownLineHandler.Type)? = nil,
        placement: MarkdownHandlerPlacement = .standard,
        factory: @escaping MarkdownLineHandlerFactory
    ) {
        lock.lock()
        defer { lock.unlock() }
        let reg = LineRegistration(handlerType: type, factory: factory)
        switch placement {
        case .first:
            lineRegistrations.insert(reg, at: 0)
        case .before(let target):
            if let idx = lineRegistrations.firstIndex(where: { $0.handlerType == target }) {
                lineRegistrations.insert(reg, at: idx)
            } else {
                insertStandardLine(reg)
            }
        case .after(let target):
            if let idx = lineRegistrations.firstIndex(where: { $0.handlerType == target }) {
                lineRegistrations.insert(reg, at: idx + 1)
            } else {
                insertStandardLine(reg)
            }
        case .standard:
            insertStandardLine(reg)
        }
    }

    private func insertStandardLine(_ reg: LineRegistration) {
        if let idx = lineRegistrations.firstIndex(where: { $0.handlerType == ParagraphHandler.self }) {
            lineRegistrations.insert(reg, at: idx)
        } else {
            lineRegistrations.append(reg)
        }
    }

    func registerLineHandler<T: MarkdownLineHandlerProvider>(_ provider: T.Type, placement: MarkdownHandlerPlacement? = nil) {
        let actualPlacement = placement ?? provider.defaultPlacement
        registerLineHandler(type: provider as? any MarkdownLineHandler.Type, placement: actualPlacement) { parser in
            T.makeHandler(parser: parser)
        }
    }

    func registerInlineHandler(
        type: (any MarkdownInlineHandler.Type)? = nil,
        placement: MarkdownInlinePlacement = .standard,
        factory: @escaping MarkdownInlineHandlerFactory
    ) {
        lock.lock()
        defer { lock.unlock() }
        let reg = InlineRegistration(handlerType: type, factory: factory)
        switch placement {
        case .first:
            inlineRegistrations.insert(reg, at: 0)
        case .before(let target):
            if let idx = inlineRegistrations.firstIndex(where: { $0.handlerType == target }) {
                inlineRegistrations.insert(reg, at: idx)
            } else {
                insertStandardInline(reg)
            }
        case .after(let target):
            if let idx = inlineRegistrations.firstIndex(where: { $0.handlerType == target }) {
                inlineRegistrations.insert(reg, at: idx + 1)
            } else {
                insertStandardInline(reg)
            }
        case .standard:
            insertStandardInline(reg)
        case .last:
            inlineRegistrations.append(reg)
        }
    }

    private func insertStandardInline(_ reg: InlineRegistration) {
        if let idx = inlineRegistrations.firstIndex(where: { $0.handlerType == BoldItalicInlineHandler.self }) {
            inlineRegistrations.insert(reg, at: idx)
        } else {
            inlineRegistrations.append(reg)
        }
    }

    func registerInlineHandler<T: MarkdownInlineHandlerProvider>(_ provider: T.Type, placement: MarkdownInlinePlacement? = nil) {
        let actualPlacement = placement ?? provider.defaultPlacement
        registerInlineHandler(type: provider as? any MarkdownInlineHandler.Type, placement: actualPlacement) {
            T.makeHandler()
        }
    }

    func makeLineHandlers(for context: any MarkdownParserContext) -> [any MarkdownLineHandler] {
        lock.lock()
        let registrations = lineRegistrations
        lock.unlock()
        return registrations.map { $0.factory(context) }
    }

    func makeInlineHandlers() -> [any MarkdownInlineHandler] {
        lock.lock()
        let registrations = inlineRegistrations
        lock.unlock()
        return registrations.map { $0.factory() }
    }

    func clone() -> MarkdownHandlerRegistry {
        lock.lock()
        defer { lock.unlock() }
        let copy = MarkdownHandlerRegistry(empty: true)
        copy.lineRegistrations = self.lineRegistrations
        copy.inlineRegistrations = self.inlineRegistrations
        return copy
    }

    func resetToDefaults() {
        lock.lock()
        defer { lock.unlock() }
        registerDefaults()
    }

    private func registerDefaults() {
        // Built-in line handlers in exact deterministic priority order
        // MarkdownPanelHandler is first to capture full sub-document panel bodies.
        // CodeBlockHandler is next to shield code blocks from directive parsing.
        lineRegistrations = [
            LineRegistration(handlerType: MarkdownPanelHandler.self, factory: { MarkdownPanelHandler(parser: $0) }),
            LineRegistration(handlerType: CodeBlockHandler.self, factory: { CodeBlockHandler(parser: $0) }),
            LineRegistration(handlerType: CommentHandler.self, factory: { CommentHandler(parser: $0) }),
            LineRegistration(handlerType: LoopHandler.self, factory: { LoopHandler(parser: $0) }),
            LineRegistration(handlerType: DataVariableHandler.self, factory: { DataVariableHandler(parser: $0) }),
            LineRegistration(handlerType: RuleDefinitionHandler.self, factory: { RuleDefinitionHandler(parser: $0) }),
            LineRegistration(handlerType: MediaHandler.self, factory: { MediaHandler(parser: $0) }),
            LineRegistration(handlerType: AccordionHandler.self, factory: { AccordionHandler(parser: $0) }),
            LineRegistration(handlerType: GroupHandler.self, factory: { GroupHandler(parser: $0) }),
            LineRegistration(handlerType: MarkdownInputHandler.self, factory: { MarkdownInputHandler(parser: $0) }),
            LineRegistration(handlerType: ConditionalHandler.self, factory: { ConditionalHandler(parser: $0) }),
            LineRegistration(handlerType: ActionHandler.self, factory: { ActionHandler(parser: $0) }),
            LineRegistration(handlerType: EmptyLineHandler.self, factory: { EmptyLineHandler(parser: $0) }),
            LineRegistration(handlerType: BlockquoteHandler.self, factory: { BlockquoteHandler(parser: $0) }),
            LineRegistration(handlerType: ListHandler.self, factory: { ListHandler(parser: $0) }),
            LineRegistration(handlerType: TableRowHandler.self, factory: { TableRowHandler(parser: $0) }),
            LineRegistration(handlerType: FootnoteDefinitionHandler.self, factory: { FootnoteDefinitionHandler(parser: $0) }),
            LineRegistration(handlerType: HeaderHandler.self, factory: { HeaderHandler(parser: $0) }),
            LineRegistration(handlerType: ImageHandler.self, factory: { ImageHandler(parser: $0) }),
            LineRegistration(handlerType: ActionLinkHandler.self, factory: { ActionLinkHandler(parser: $0) }),
            LineRegistration(handlerType: DividerHandler.self, factory: { DividerHandler(parser: $0) }),
            LineRegistration(handlerType: ParagraphHandler.self, factory: { ParagraphHandler(parser: $0) }),
        ]

        // Built-in inline handlers in exact deterministic priority order
        inlineRegistrations = [
            InlineRegistration(handlerType: CommentInlineHandler.self, factory: { CommentInlineHandler() }),
            InlineRegistration(handlerType: EscapeInlineHandler.self, factory: { EscapeInlineHandler() }),
            InlineRegistration(handlerType: InlineCodeHandler.self, factory: { InlineCodeHandler() }),
            InlineRegistration(handlerType: InterpolationInlineHandler.self, factory: { InterpolationInlineHandler() }),
            InlineRegistration(handlerType: CustomStyleInlineHandler.self, factory: { CustomStyleInlineHandler() }),
            InlineRegistration(handlerType: FootnoteRefInlineHandler.self, factory: { FootnoteRefInlineHandler() }),
            InlineRegistration(handlerType: LinkInlineHandler.self, factory: { LinkInlineHandler() }),
            InlineRegistration(handlerType: AutolinkInlineHandler.self, factory: { AutolinkInlineHandler() }),
            InlineRegistration(handlerType: UnderlineInlineHandler.self, factory: { UnderlineInlineHandler() }),
            InlineRegistration(handlerType: StrikethroughInlineHandler.self, factory: { StrikethroughInlineHandler() }),
            InlineRegistration(handlerType: SubscriptInlineHandler.self, factory: { SubscriptInlineHandler() }),
            InlineRegistration(handlerType: SuperscriptInlineHandler.self, factory: { SuperscriptInlineHandler() }),
            InlineRegistration(handlerType: BoldItalicInlineHandler.self, factory: { BoldItalicInlineHandler() }),
        ]
    }
}
