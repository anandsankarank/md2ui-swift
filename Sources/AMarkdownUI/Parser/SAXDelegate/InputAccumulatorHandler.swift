//
//  InputAccumulatorHandler.swift
//  MarkdownUI
//

// Handles ??? input elements.
// All inputs are containers — start opens a child scope; end pops it and pushes the block.
struct InputAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .input = tag { return true }; return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .input = tag else { return }
        context.blockStack.append([])
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .input(let type) = tag else { return }
        if context.blockStack.count > 1 {
            let childBlocks = context.blockStack.removeLast()
            context.pushBlock(.input(type: type, blocks: childBlocks))
        } else {
            context.pushBlock(.input(type: type, blocks: []))
        }
    }
}
