//
//  TextScopeAccumulatorHandler.swift
//  MarkdownUI
//

// Handles block elements that open a plain text scope: header and paragraph.
struct TextScopeAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        switch tag { case .header, .metric, .paragraph: return true; default: return false }
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        context.beginTextScope()
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .header(let level): context.pushBlock(.header(level: level, text: context.currentBlockText))
        case .metric(let level, let delta): context.pushBlock(.metric(level: level, text: context.currentBlockText, delta: delta))
        case .paragraph:         context.pushBlock(.paragraph(text: context.currentBlockText))
        default: break
        }
    }
}
