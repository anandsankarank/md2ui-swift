//
//  CommentHandler.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import Foundation

// MARK: - Comment Handler (Line-level)
// Owns: inBlockComment state.
// Handles single-line HTML comments (<!-- ... -->), multi-line block comments,
// and single-line developer comments (//).
final class CommentHandler: MarkdownLineHandler, MarkdownResettableHandler, MarkdownFinalizableHandler {
    unowned let parser: any MarkdownParserContext
    private var inBlockComment = false

    init(parser: any MarkdownParserContext) {
        self.parser = parser
    }

    func reset() {
        inBlockComment = false
    }

    func finalize() {
        inBlockComment = false
    }

    func handle(line: String, trimmed: String) -> Bool {
        if inBlockComment {
            if let closeRange = trimmed.range(of: "-->") {
                inBlockComment = false
                let remaining = String(trimmed[closeRange.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !remaining.isEmpty {
                    parser.processLine(remaining)
                }
            }
            return true
        }

        if trimmed.hasPrefix("<!--") {
            if let closeRange = trimmed.range(of: "-->") {
                // Self-contained on one line: <!-- comment --> [trailing content]
                let remaining = String(trimmed[closeRange.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !remaining.isEmpty {
                    parser.processLine(remaining)
                }
                return true
            } else {
                inBlockComment = true
                return true
            }
        }

        if trimmed.hasPrefix("//") && !trimmed.hasPrefix("///") {
            return true
        }

        return false
    }
}
