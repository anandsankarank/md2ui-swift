//
//  MarkdownLineHandler.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//

// Each block element owns one handler that registers with the parser.
// The parser calls handle(line:trimmed:) in order until one returns true.
protocol MarkdownLineHandler {
    func handle(line: String, trimmed: String) -> Bool
}

// Adopted only by handlers with an explicit close tag (```, :::, >>>).
// The parser calls finalize() at end-of-document to flush any unclosed blocks.
protocol MarkdownFinalizableHandler {
    func finalize()
}

// Adopted by stateful handlers that accumulate parse state across lines.
// The parser calls reset() before each parse() run to clear prior state.
protocol MarkdownResettableHandler {
    func reset()
}

// Adopted by implicit-close handlers (list, table) that have no explicit close marker.
// Class-constrained so handlers can exclude themselves via === when calling closeImplicitBlocks.
protocol MarkdownImplicitCloseHandler: AnyObject {
    func close()
}
