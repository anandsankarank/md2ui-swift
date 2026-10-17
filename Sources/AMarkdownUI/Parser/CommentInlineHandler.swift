//
//  CommentInlineHandler.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import Foundation

// MARK: - Comment Inline Handler
// Matches inline HTML comments: <!-- ... --> inside text spans and skips them.
struct CommentInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index...].hasPrefix("<!--") else { return nil }

        // Advance scanner past "<!--"
        guard let startOfInside = text.index(index, offsetBy: 4, limitedBy: text.endIndex) else {
            return nil
        }

        // Find closing "-->"
        guard let closeRange = text[startOfInside...].range(of: "-->") else {
            // Unclosed inline comment consumes until end of text
            return text.endIndex
        }

        // Advance index past "-->" without emitting any text to context.textBuffer
        return closeRange.upperBound
    }
}
