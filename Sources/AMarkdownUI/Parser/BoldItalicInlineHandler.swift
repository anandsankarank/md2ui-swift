//
//  BoldItalicInlineHandler.swift
//  MarkdownUI
//

// MARK: - Bold / Italic Handler (***, **, *, ___, __, _)
// Handles all asterisk and underscore markers in longest-match order.
// Underscore variants enforce flanking rules to avoid breaking snake_case identifiers:
// a _ can only open emphasis when NOT preceded by a word character, and can only
// close when NOT followed by a word character.
struct BoldItalicInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        let remainder = text[index...]

        // MARK: Asterisk variants (no flanking rules)
        if remainder.hasPrefix("***") {
            context.flush()
            if context.openTokens.contains("**") && context.openTokens.contains("*") {
                context.parser.emitEnd(.italic)
                context.parser.emitEnd(.bold)
                context.openTokens.removeAll { $0 == "*" || $0 == "**" }
            } else if !context.openTokens.contains("**") && !context.openTokens.contains("*") {
                context.openTokens.append("*"); context.openTokens.append("**")
                context.parser.emitStart(.italic)
                context.parser.emitStart(.bold)
            }
            return text.index(index, offsetBy: 3)
        }
        if remainder.hasPrefix("**") {
            context.flush()
            if context.openTokens.contains("**") {
                context.openTokens.removeAll { $0 == "**" }
                context.parser.emitEnd(.bold)
            } else {
                context.openTokens.append("**")
                context.parser.emitStart(.bold)
            }
            return text.index(index, offsetBy: 2)
        }
        if remainder.hasPrefix("*"), !remainder.hasPrefix("**") {
            context.flush()
            if context.openTokens.contains("*") {
                context.openTokens.removeAll { $0 == "*" }
                context.parser.emitEnd(.italic)
            } else {
                context.openTokens.append("*")
                context.parser.emitStart(.italic)
            }
            return text.index(index, offsetBy: 1)
        }

        // MARK: Underscore variants (flanking rules)
        if remainder.hasPrefix("___") {
            let canOpen = !isWordCharBefore(text, index)
            let canClose = !isWordCharAfter(text, index, offset: 3)
            let boldOpen = context.openTokens.contains("__")
            let italicOpen = context.openTokens.contains("_")
            if boldOpen && italicOpen && canClose {
                context.flush()
                context.parser.emitEnd(.italic)
                context.parser.emitEnd(.bold)
                context.openTokens.removeAll { $0 == "_" || $0 == "__" }
                return text.index(index, offsetBy: 3)
            } else if !boldOpen && !italicOpen && canOpen {
                context.flush()
                context.openTokens.append("_"); context.openTokens.append("__")
                context.parser.emitStart(.italic)
                context.parser.emitStart(.bold)
                return text.index(index, offsetBy: 3)
            }
            return nil
        }
        if remainder.hasPrefix("__"), !remainder.hasPrefix("___") {
            let canOpen = !isWordCharBefore(text, index)
            let canClose = !isWordCharAfter(text, index, offset: 2)
            let isOpen = context.openTokens.contains("__")
            if isOpen && canClose {
                context.flush()
                context.openTokens.removeAll { $0 == "__" }
                context.parser.emitEnd(.bold)
                return text.index(index, offsetBy: 2)
            } else if !isOpen && canOpen {
                context.flush()
                context.openTokens.append("__")
                context.parser.emitStart(.bold)
                return text.index(index, offsetBy: 2)
            }
            return nil
        }
        if remainder.hasPrefix("_"), !remainder.hasPrefix("__") {
            let canOpen = !isWordCharBefore(text, index)
            let canClose = !isWordCharAfter(text, index, offset: 1)
            let isOpen = context.openTokens.contains("_")
            if isOpen && canClose {
                context.flush()
                context.openTokens.removeAll { $0 == "_" }
                context.parser.emitEnd(.italic)
                return text.index(index, offsetBy: 1)
            } else if !isOpen && canOpen {
                context.flush()
                context.openTokens.append("_")
                context.parser.emitStart(.italic)
                return text.index(index, offsetBy: 1)
            }
            return nil
        }

        return nil
    }

    // Returns true when the character immediately before `index` is a word character (letter, digit, or _).
    private func isWordCharBefore(_ text: String, _ index: String.Index) -> Bool {
        guard index > text.startIndex else { return false }
        let ch = text[text.index(before: index)]
        return ch.isLetter || ch.isNumber || ch == "_"
    }

    // Returns true when the character `offset` positions after `index` is a word character.
    private func isWordCharAfter(_ text: String, _ index: String.Index, offset: Int) -> Bool {
        guard let afterIndex = text.index(index, offsetBy: offset, limitedBy: text.endIndex),
              afterIndex < text.endIndex else { return false }
        let ch = text[afterIndex]
        return ch.isLetter || ch.isNumber || ch == "_"
    }
}
