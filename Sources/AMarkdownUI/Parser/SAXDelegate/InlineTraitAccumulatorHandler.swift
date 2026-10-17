//
//  InlineTraitAccumulatorHandler.swift
//  MarkdownUI
//

// Handles inline styling tags by pushing/popping them from the shared trait stack.
// processCharacters() in AccumulatorContext applies active traits when building text.
struct InlineTraitAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        switch tag {
        case .bold, .italic, .link, .inlineCode, .footnoteRef, .customStyle,
             .strikethrough, .underline, .superscript, .subscript, .interpolation: return true
        default: return false
        }
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        context.traitStack.append(tag)
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        if let idx = context.traitStack.lastIndex(of: tag) {
            context.traitStack.remove(at: idx)
        }
    }
}
