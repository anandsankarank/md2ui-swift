//
//  GroupAccumulatorHandler.swift
//  MarkdownUI
//

// Handles group blocks by pushing/popping a scope on the blockStack.
struct GroupAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .group = tag { return true }; return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        context.blockStack.append([])
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .group(let type) = tag, context.blockStack.count > 1 else { return }
        let groupBlocks = context.blockStack.removeLast()
        context.pushBlock(.group(type: type, blocks: groupBlocks))
    }
}
