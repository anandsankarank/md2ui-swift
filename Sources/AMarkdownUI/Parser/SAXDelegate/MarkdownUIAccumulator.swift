//
//  MarkdownUIAccumulator.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//
import Foundation
import SwiftUI

@MainActor
final class MarkdownUIAccumulator: MarkdownSAXParserDelegate {
    private var context = AccumulatorContext()
    var UIBlocks: [ParsedBlockType] { context.topBlocks }
    var parsedVariables: [String: MarkdownVariable] { context.parsedVariables }

    // Ordered handler chain — first handler whose canHandle returns true wins the tag.
    private let handlers: [any MarkdownAccumulatorHandler] = [
        TextScopeAccumulatorHandler(),
        InlineTraitAccumulatorHandler(),
        CodeBlockAccumulatorHandler(),
        ListAccumulatorHandler(),
        TableAccumulatorHandler(),
        GroupAccumulatorHandler(),
        AccordionAccumulatorHandler(),
        ConditionalAccumulatorHandler(),
        ActionAccumulatorHandler(),
        InputAccumulatorHandler(),
        DataVariableAccumulatorHandler(),
        PanelAccumulatorHandler(),
        FootnoteDefinitionAccumulatorHandler(),
        DividerAccumulatorHandler(),
        BlockquoteAccumulatorHandler(),
        ImageAccumulatorHandler(),
        MediaAccumulatorHandler(),
    ]

    func parserDidStartDocument() {
        context = AccumulatorContext()
    }

    func parserDidStartElement(_ tag: MarkdownTag) {
        for handler in handlers where handler.canHandle(tag) {
            handler.didStart(tag, context: &context); return
        }
    }

    func parserFoundCharacters(_ text: String) {
        context.processCharacters(text)
    }

    func parserDidEndElement(_ tag: MarkdownTag) {
        for handler in handlers where handler.canHandle(tag) {
            handler.didEnd(tag, context: &context); return
        }
    }

    func parserDidEndDocument() {}
}
