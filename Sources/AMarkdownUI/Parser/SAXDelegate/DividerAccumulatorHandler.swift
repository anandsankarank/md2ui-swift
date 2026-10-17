//
//  DividerAccumulatorHandler.swift
//  MarkdownUI
//

struct DividerAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .divider = tag { return true }
        if case .dividerFull = tag { return true }
        return false
    }
    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        if case .dividerFull = tag {
            context.pushBlock(.dividerFull)
        } else {
            context.pushBlock(.divider)
        }
    }
    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {}
}
