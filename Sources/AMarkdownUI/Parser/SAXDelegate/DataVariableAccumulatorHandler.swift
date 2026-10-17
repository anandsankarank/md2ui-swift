//
//  DataVariableAccumulatorHandler.swift
//  MarkdownUI
//

// Handles .variable tags emitted by DataVariableHandler.
// Stores each @key(value) entry into AccumulatorContext.parsedVariables.
struct DataVariableAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .variable = tag { return true }
        return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {}

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .variable(let key, let value) = tag else { return }
        context.parsedVariables[key] = value
    }
}
