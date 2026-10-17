//
//  BlockquoteAccumulatorHandler.swift
//  MarkdownUI
//

// MARK: - Blockquote Accumulator Handler
// Stores the stripped blockquote content along with its pre-parsed child AST blocks.
struct BlockquoteAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .blockquote = tag { return true }
        return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {}

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .blockquote(let rawMarkdown) = tag else { return }
        let innerBlocks: [ParsedBlockType] = MainActor.assumeIsolated {
            let innerParser = MarkdownSAXParser(markdown: rawMarkdown)
            let innerAccumulator = MarkdownUIAccumulator()
            innerParser.delegate = innerAccumulator
            innerParser.parse()
            return innerAccumulator.UIBlocks
        }
        context.pushBlock(.blockquote(rawMarkdown: rawMarkdown, blocks: innerBlocks))
    }
}
