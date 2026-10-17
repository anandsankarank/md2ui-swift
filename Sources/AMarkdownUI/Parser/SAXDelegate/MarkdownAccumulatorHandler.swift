//
//  MarkdownAccumulatorHandler.swift
//  MarkdownUI
//

// Each block element type owns one handler that registers with the accumulator.
// The accumulator calls the first handler whose canHandle returns true.
protocol MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool
    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext)
    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext)
}
