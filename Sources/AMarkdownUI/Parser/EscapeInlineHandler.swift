//
//  EscapeInlineHandler.swift
//  MarkdownUI
//

// Handles backslash escaping: \X emits X as a literal character, ignoring any
// structural meaning X would otherwise have. \\ emits a single literal backslash.
//
// \{ emits a literal '{'. \{{ emits '{{' (two braces) to prevent the interpolation
// handler from matching; the remaining 'key}}' then falls through as plain text,
// producing the literal string '{{key}}'.
// The double-brace special case is required because CustomStyleInlineHandler matches
// any non-empty {word} span; without it, \{{key}} would produce "{}" instead of "{{key}}".
//
// Must be registered FIRST in the inlineHandlers chain so it takes precedence
// over all other handlers (bold/italic, links, custom styles, etc.).
struct EscapeInlineHandler: MarkdownInlineHandler {
    private static let escapable: Set<Character> = [
        "\\", "#", "*", "-", "|", ":", "[", "]", "!", "{", "}", "^", ">", "~", "+"
    ]

    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index] == "\\" else { return nil }
        let next = text.index(after: index)
        guard next < text.endIndex, Self.escapable.contains(text[next]) else { return nil }
        // \{{ emits "{{" to prevent InterpolationHandler from matching the opener;
        // "key}}" then falls through as plain text.
        if text[next] == "{" {
            let afterNext = text.index(after: next)
            if afterNext < text.endIndex, text[afterNext] == "{" {
                context.textBuffer.append("{")
                context.textBuffer.append("{")
                return text.index(after: afterNext)
            }
        }
        context.textBuffer.append(text[next])
        return text.index(after: next)
    }
}
