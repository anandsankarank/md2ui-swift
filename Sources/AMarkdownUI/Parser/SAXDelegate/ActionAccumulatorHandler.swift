//
//  ActionAccumulatorHandler.swift
//  MarkdownUI
//

// Handles !!! action elements.
// All actions are containers — start opens a child scope; end pops it and pushes the block.
struct ActionAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .action = tag { return true }; return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .action = tag else { return }
        context.blockStack.append([])
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .action(let type) = tag else { return }
        if context.blockStack.count > 1 {
            let childBlocks = context.blockStack.removeLast()
            context.pushBlock(.action(type: type, blocks: childBlocks))
        } else {
            context.pushBlock(.action(type: type, blocks: []))
        }
    }
}
