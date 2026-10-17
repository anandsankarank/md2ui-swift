//
//  ListAccumulatorHandler.swift
//  MarkdownUI
//
import SwiftUI

// Handles unorderedList, orderedList, and listItem tags via listFrameStack.
struct ListAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        switch tag { case .unorderedList, .orderedList, .listItem: return true; default: return false }
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .unorderedList:
            context.listFrameStack.append(AccumulatorListFrame(type: .unordered))
        case .orderedList:
            context.listFrameStack.append(AccumulatorListFrame(type: .ordered))
        case .listItem(let index):
            guard !context.listFrameStack.isEmpty else { return }
            let i = context.listFrameStack.count - 1
            context.listFrameStack[i].currentItemText = AttributedString()
            context.listFrameStack[i].currentItemIndex = index
            context.listFrameStack[i].pendingChildren = nil
            context.traitStack.removeAll()
        default: break
        }
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .listItem:
            guard !context.listFrameStack.isEmpty else { return }
            let frame = context.listFrameStack[context.listFrameStack.count - 1]
            let item = MarkdownListItem(text: frame.currentItemText, index: frame.currentItemIndex, children: frame.pendingChildren)
            context.listFrameStack[context.listFrameStack.count - 1].items.append(item)
            context.listFrameStack[context.listFrameStack.count - 1].pendingChildren = nil
        case .unorderedList:
            guard let frame = context.listFrameStack.popLast() else { return }
            let block = MarkdownListBlock.unordered(items: frame.items)
            if context.listFrameStack.isEmpty { context.pushBlock(.unorderedList(block)) }
            else { context.listFrameStack[context.listFrameStack.count - 1].pendingChildren = block }
        case .orderedList:
            guard let frame = context.listFrameStack.popLast() else { return }
            let block = MarkdownListBlock.ordered(items: frame.items)
            if context.listFrameStack.isEmpty { context.pushBlock(.orderedList(block)) }
            else { context.listFrameStack[context.listFrameStack.count - 1].pendingChildren = block }
        default: break
        }
    }
}
