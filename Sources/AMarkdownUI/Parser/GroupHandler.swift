//
//  GroupHandler.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/5/26.
//

import Foundation
import SwiftUI

// Tracks a ::: group block while it's being parsed.
// inHeader is true until the --- separator or an implicit header end.
struct MGroupFrame {
    var id: String = ""
    var rawStyle: String = ""
    var style: MarkdownGroup.Style = .plain
    var styleIdentifier: MarkdownStyleIdentifier = MarkdownStyleIdentifier("plain")
    var bgImage: String? = nil
    var attributes: [String: String] = [:]
    var bodyLines: [String] = []
    var inHeader: Bool = true
    var conditionalId: String? = nil
    var conditionalExpr: String? = nil
}

// MARK: - Group Handler (:::)
// Owns: groupStack.
final class GroupHandler: MarkdownLineHandler, MarkdownFinalizableHandler, MarkdownResettableHandler {
    unowned let parser: any MarkdownParserContext
    private var groupStack: [MGroupFrame] = []
    private var nextConditionalId: Int = 0

    private static var knownArchetypes: Set<String> {
        MarkdownGroup.Style.knownArchetypes
    }

    static func resolveCompoundArchetype(_ token: String) -> (style: String, layout: String)? {
        let separator: Character? = {
            if token.contains("+") { return "+" }
            if token.contains(",") { return "," }
            return nil
        }()
        guard let sep = separator else { return nil }
        let parts = token.split(separator: sep).map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard parts.count >= 2 else { return nil }
        let validLayouts: Set<String> = ["row", "column", "grid", "auto", "flow", "carousel", "skeleton"]
        func isLayoutToken(_ s: String) -> Bool {
            let lower = s.lowercased()
            return validLayouts.contains(lower) || (lower.hasPrefix("grid(") && lower.hasSuffix(")"))
        }
        guard let layoutIdx = parts.lastIndex(where: { isLayoutToken($0) }) else { return nil }
        let layoutPart = parts[layoutIdx]
        let styleParts = parts.enumerated().compactMap { idx, val in idx == layoutIdx ? nil : val }
        guard let primaryStyle = styleParts.first, !primaryStyle.isEmpty else { return nil }
        return (style: primaryStyle, layout: layoutPart)
    }

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() {
        groupStack = []
        nextConditionalId = 0
    }

    func finalize() {
        while !groupStack.isEmpty {
            var frame = groupStack.removeLast()
            if frame.inHeader {
                frame.inHeader = false
                emitGroupStart(&frame)
            }
            emitGroupEnd(frame)
        }
    }

    func handle(line: String, trimmed: String) -> Bool {
        if trimmed == ":::" {
            if !groupStack.isEmpty {
                return handleClose(frame: groupStack.removeLast())
            } else {
                return handleOpen(trimmed: trimmed)
            }
        }

        if trimmed.hasPrefix(":::"), trimmed.count > 3 {
            let remainder = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            if let singleLine = Self.parseSingleLine(remainder: remainder) {
                return handleSingleLine(singleLine)
            }
            return handleOpen(trimmed: trimmed)
        }

        if !groupStack.isEmpty {
            if groupStack[groupStack.count - 1].inHeader {
                return handleHeader(trimmed: trimmed)
            } else {
                groupStack[groupStack.count - 1].bodyLines.append(line)
            }
        }

        return false
    }

    struct SingleLineGroup: Sendable {
        var frame: MGroupFrame
        var elements: [String]
    }

    private func handleSingleLine(_ singleLine: SingleLineGroup) -> Bool {
        parser.closeImplicitBlocks()

        // If a parent group on groupStack was still in the header phase, finalize its header now.
        if let lastIdx = groupStack.indices.last, groupStack[lastIdx].inHeader {
            groupStack[lastIdx].inHeader = false
            emitGroupStart(&groupStack[lastIdx])
        }

        var frame = singleLine.frame
        frame.inHeader = false
        emitGroupStart(&frame)

        for element in singleLine.elements {
            parser.processLine(element)
            parser.closeImplicitBlocks()
        }

        emitGroupEnd(frame)
        return true
    }

    static func parseSingleLine(remainder: String) -> SingleLineGroup? {
        let trimmed = remainder.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != ":::" else { return nil }

        let tokens = parseTokens(from: trimmed)
        guard !tokens.isEmpty else { return nil }

        var rawStyle = ""
        var initialStyle = MarkdownGroup.Style.plain
        var styleIdentifier = MarkdownStyleIdentifier("plain")
        var attributes: [String: String] = [:]
        var conditionalId: String? = nil
        var conditionalExpr: String? = nil
        var id = ""

        var tokenIdx = 0

        func applyCompound(_ compound: (style: String, layout: String)) {
            rawStyle = compound.style
            initialStyle = .style(for: compound.style, attributes: [:])
            styleIdentifier = MarkdownStyleIdentifier(compound.style)
            attributes["style"] = compound.style
            let lowerLayout = compound.layout.lowercased()
            if lowerLayout.hasPrefix("grid(") && compound.layout.hasSuffix(")") {
                let cols = String(compound.layout.dropFirst(5).dropLast()).trimmingCharacters(in: .whitespaces)
                attributes["layout"] = "grid"
                if !cols.isEmpty { attributes["columns"] = cols }
            } else {
                attributes["layout"] = compound.layout
            }
        }

        // 1. First token: Archetype or {style}
        let firstToken = tokens[0]
        let baseFirstToken = firstToken.hasSuffix(":") ? String(firstToken.dropLast()) : firstToken
        let firstLower = baseFirstToken.lowercased()

        if let compound = Self.resolveCompoundArchetype(baseFirstToken) {
            applyCompound(compound)
            tokenIdx += 1
        } else if tokens.count > 2 && (tokens[1] == "+" || tokens[1] == ",") {
            var combined = baseFirstToken
            var step = 1
            while step + 1 < tokens.count && (tokens[step] == "+" || tokens[step] == ",") {
                combined += "+\(tokens[step + 1])"
                step += 2
            }
            if let compound = Self.resolveCompoundArchetype(combined) {
                applyCompound(compound)
                tokenIdx += step
            } else {
                return nil
            }
        } else if baseFirstToken.hasPrefix("{") && baseFirstToken.hasSuffix("}") && baseFirstToken.count >= 2 {
            let inside = String(baseFirstToken.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
            rawStyle = inside
            initialStyle = .style(for: inside, attributes: [:])
            styleIdentifier = MarkdownStyleIdentifier(inside)
            attributes["style"] = inside
            tokenIdx += 1
        } else if firstLower.hasPrefix("grid(") && baseFirstToken.hasSuffix(")") {
            let cols = String(baseFirstToken.dropFirst(5).dropLast()).trimmingCharacters(in: .whitespaces)
            rawStyle = "grid"
            initialStyle = .grid
            styleIdentifier = MarkdownStyleIdentifier("grid")
            attributes["style"] = "grid"
            if !cols.isEmpty { attributes["columns"] = cols }
            tokenIdx += 1
        } else if knownArchetypes.contains(firstLower) {
            rawStyle = baseFirstToken
            initialStyle = .style(for: baseFirstToken, attributes: [:])
            styleIdentifier = MarkdownStyleIdentifier(baseFirstToken)
            attributes["style"] = baseFirstToken
            tokenIdx += 1
        } else if firstLower.hasPrefix("style:") {
            let sName = String(baseFirstToken.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            rawStyle = sName
            initialStyle = .style(for: sName, attributes: [:])
            styleIdentifier = MarkdownStyleIdentifier(sName)
            attributes["style"] = sName
            tokenIdx += 1
        } else {
            // Could be custom archetype name if followed by pipe or markdown formatting
            let hasPipe = trimmed.contains("|")
            let hasFormatting = tokens.count > 1 && (
                tokens[1].hasPrefix("#") ||
                tokens[1].hasPrefix("*") ||
                tokens[1].hasPrefix("_") ||
                tokens[1].hasPrefix("[") ||
                tokens[1].hasPrefix("!") ||
                tokens[1].hasPrefix("`") ||
                tokens[1].hasPrefix("~") ||
                tokens[1].hasPrefix("{{")
            )
            if hasPipe || hasFormatting || firstToken.hasSuffix(":") {
                rawStyle = baseFirstToken
                initialStyle = .style(for: baseFirstToken, attributes: [:])
                styleIdentifier = MarkdownStyleIdentifier(baseFirstToken)
                attributes["style"] = baseFirstToken
                tokenIdx += 1
            } else {
                return nil
            }
        }

        // 2. Consume optional attributes: if=..., unless=..., id=..., {modifier}, style:...
        while tokenIdx < tokens.count {
            let token = tokens[tokenIdx]
            let lower = token.lowercased()

            if lower == "if:" || lower == "(if:" {
                let hadLeadingParen = lower.hasPrefix("(")
                tokenIdx += 1
                if tokenIdx < tokens.count {
                    var rawExpr = tokens[tokenIdx]
                    tokenIdx += 1
                    if hadLeadingParen {
                        while !rawExpr.hasSuffix(")") && tokenIdx < tokens.count {
                            rawExpr += " " + tokens[tokenIdx]
                            tokenIdx += 1
                        }
                        if rawExpr.hasSuffix(")") {
                            rawExpr = String(rawExpr.dropLast())
                        }
                    } else if !rawExpr.hasPrefix("\"") && !rawExpr.hasPrefix("'") {
                        while tokenIdx < tokens.count && !Self.isNextAttributeToken(tokens[tokenIdx]) {
                            rawExpr += " " + tokens[tokenIdx]
                            tokenIdx += 1
                        }
                    }
                    let expr = cleanQuotes(rawExpr)
                    if !expr.isEmpty {
                        conditionalId = "group-cond-single-\(expr)"
                        conditionalExpr = expr
                        attributes["if"] = expr
                    }
                }
            } else if lower.hasPrefix("if:") || lower.hasPrefix("(if:") {
                let hadLeadingParen = lower.hasPrefix("(")
                var rawExpr = String(token.dropFirst(hadLeadingParen ? 4 : 3))
                tokenIdx += 1
                if hadLeadingParen {
                    while !rawExpr.hasSuffix(")") && tokenIdx < tokens.count {
                        rawExpr += " " + tokens[tokenIdx]
                        tokenIdx += 1
                    }
                    if rawExpr.hasSuffix(")") {
                        rawExpr = String(rawExpr.dropLast())
                    }
                } else if !rawExpr.hasPrefix("\"") && !rawExpr.hasPrefix("'") {
                    while tokenIdx < tokens.count && !Self.isNextAttributeToken(tokens[tokenIdx]) {
                        rawExpr += " " + tokens[tokenIdx]
                        tokenIdx += 1
                    }
                }
                let expr = cleanQuotes(rawExpr)
                if !expr.isEmpty {
                    conditionalId = "group-cond-single-\(expr)"
                    conditionalExpr = expr
                    attributes["if"] = expr
                }
            } else if lower == "unless:" || lower == "(unless:" {
                let hadLeadingParen = lower.hasPrefix("(")
                tokenIdx += 1
                if tokenIdx < tokens.count {
                    var rawExpr = tokens[tokenIdx]
                    tokenIdx += 1
                    if hadLeadingParen {
                        while !rawExpr.hasSuffix(")") && tokenIdx < tokens.count {
                            rawExpr += " " + tokens[tokenIdx]
                            tokenIdx += 1
                        }
                        if rawExpr.hasSuffix(")") {
                            rawExpr = String(rawExpr.dropLast())
                        }
                    } else if !rawExpr.hasPrefix("\"") && !rawExpr.hasPrefix("'") {
                        while tokenIdx < tokens.count && !Self.isNextAttributeToken(tokens[tokenIdx]) {
                            rawExpr += " " + tokens[tokenIdx]
                            tokenIdx += 1
                        }
                    }
                    let expr = cleanQuotes(rawExpr)
                    if !expr.isEmpty {
                        conditionalId = "group-cond-single-unless-\(expr)"
                        conditionalExpr = "!(\(expr))"
                        attributes["unless"] = expr
                    }
                }
            } else if lower.hasPrefix("unless:") || lower.hasPrefix("(unless:") {
                let hadLeadingParen = lower.hasPrefix("(")
                var rawExpr = String(token.dropFirst(hadLeadingParen ? 8 : 7))
                tokenIdx += 1
                if hadLeadingParen {
                    while !rawExpr.hasSuffix(")") && tokenIdx < tokens.count {
                        rawExpr += " " + tokens[tokenIdx]
                        tokenIdx += 1
                    }
                    if rawExpr.hasSuffix(")") {
                        rawExpr = String(rawExpr.dropLast())
                    }
                } else if !rawExpr.hasPrefix("\"") && !rawExpr.hasPrefix("'") {
                    while tokenIdx < tokens.count && !Self.isNextAttributeToken(tokens[tokenIdx]) {
                        rawExpr += " " + tokens[tokenIdx]
                        tokenIdx += 1
                    }
                }
                let expr = cleanQuotes(rawExpr)
                if !expr.isEmpty {
                    conditionalId = "group-cond-single-unless-\(expr)"
                    conditionalExpr = "!(\(expr))"
                    attributes["unless"] = expr
                }
            } else if lower.hasPrefix("id:") {
                id = cleanQuotes(String(token.dropFirst(3)))
                tokenIdx += 1
            } else if lower.hasPrefix("columns:") || lower.hasPrefix("columns=") {
                let delimIdx = token.firstIndex(where: { $0 == ":" || $0 == "=" })!
                let after = String(token[token.index(after: delimIdx)...]).trimmingCharacters(in: .whitespaces)
                if !after.isEmpty {
                    attributes["columns"] = cleanQuotes(after)
                } else if tokenIdx + 1 < tokens.count {
                    tokenIdx += 1
                    attributes["columns"] = cleanQuotes(tokens[tokenIdx])
                }
                tokenIdx += 1
            } else if lower.hasPrefix("min-cell-width:") || lower.hasPrefix("min-width:") {
                let colonIdx = token.firstIndex(of: ":")!
                let after = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                if !after.isEmpty {
                    attributes["min-cell-width"] = cleanQuotes(after)
                } else if tokenIdx + 1 < tokens.count {
                    tokenIdx += 1
                    attributes["min-cell-width"] = cleanQuotes(tokens[tokenIdx])
                }
                tokenIdx += 1
            } else if lower.hasPrefix("selection:") || lower.hasPrefix("bind:") {
                let colonIdx = token.firstIndex(of: ":")!
                let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                if !val.isEmpty {
                    attributes["selection"] = cleanQuotes(val)
                } else if tokenIdx + 1 < tokens.count {
                    tokenIdx += 1
                    attributes["selection"] = cleanQuotes(tokens[tokenIdx])
                }
                tokenIdx += 1
            } else if lower.hasPrefix("onselect:") || lower.hasPrefix("on-select:") {
                let colonIdx = token.firstIndex(of: ":")!
                let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                if !val.isEmpty {
                    let existing = attributes["onSelect"]
                    attributes["onSelect"] = existing != nil ? "\(existing!);\(cleanQuotes(val))" : cleanQuotes(val)
                } else if tokenIdx + 1 < tokens.count {
                    tokenIdx += 1
                    let val2 = cleanQuotes(tokens[tokenIdx])
                    let existing = attributes["onSelect"]
                    attributes["onSelect"] = existing != nil ? "\(existing!);\(val2)" : val2
                }
                tokenIdx += 1
            } else if lower.hasPrefix("trigger:") {
                let colonIdx = token.firstIndex(of: ":")!
                let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                if !val.isEmpty {
                    let existing = attributes["trigger"]
                    attributes["trigger"] = existing != nil ? "\(existing!);\(cleanQuotes(val))" : cleanQuotes(val)
                } else if tokenIdx + 1 < tokens.count {
                    tokenIdx += 1
                    let val2 = cleanQuotes(tokens[tokenIdx])
                    let existing = attributes["trigger"]
                    attributes["trigger"] = existing != nil ? "\(existing!);\(val2)" : val2
                }
                tokenIdx += 1
            } else if lower.hasPrefix("interactive:") {
                let colonIdx = token.firstIndex(of: ":")!
                let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                attributes["interactive"] = cleanQuotes(val).lowercased()
                tokenIdx += 1
            } else if lower == "interactive" {
                attributes["interactive"] = "true"
                tokenIdx += 1
            } else if token.hasPrefix("{") && token.hasSuffix("}") && token.count >= 2 {
                let inside = String(token.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                rawStyle = inside
                initialStyle = .style(for: inside, attributes: [:])
                styleIdentifier = MarkdownStyleIdentifier(inside)
                attributes["style"] = inside
                tokenIdx += 1
            } else if lower.hasPrefix("style:") {
                let sName = String(token.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                rawStyle = sName
                initialStyle = .style(for: sName, attributes: [:])
                styleIdentifier = MarkdownStyleIdentifier(sName)
                attributes["style"] = sName
                tokenIdx += 1
            } else if let compound = Self.resolveCompoundArchetype(token), rawStyle.isEmpty {
                applyCompound(compound)
                tokenIdx += 1
            } else if tokenIdx + 2 < tokens.count && (tokens[tokenIdx + 1] == "+" || tokens[tokenIdx + 1] == ","), rawStyle.isEmpty {
                var combined = token
                var step = 1
                while tokenIdx + step + 1 < tokens.count && (tokens[tokenIdx + step] == "+" || tokens[tokenIdx + step] == ",") {
                    combined += "+\(tokens[tokenIdx + step + 1])"
                    step += 2
                }
                if let compound = Self.resolveCompoundArchetype(combined) {
                    applyCompound(compound)
                    tokenIdx += step
                } else {
                    break
                }
            } else if knownArchetypes.contains(lower) && rawStyle.isEmpty {
                rawStyle = token
                initialStyle = .style(for: token, attributes: [:])
                styleIdentifier = MarkdownStyleIdentifier(token)
                attributes["style"] = token
                tokenIdx += 1
            } else {
                break
            }
        }

        guard tokenIdx < tokens.count else {
            // No content after archetype/attributes -> multi-line opener!
            return nil
        }

        // Check if there is an optional colon token: e.g. `::: card : content`
        if tokens[tokenIdx] == ":" {
            tokenIdx += 1
            guard tokenIdx < tokens.count else { return nil }
        }

        // If only 1 token left, check if it's a simple id identifier rather than content
        if tokenIdx == tokens.count - 1 {
            let lastToken = tokens[tokenIdx]
            let isFormatted = lastToken.hasPrefix("#") ||
                              lastToken.hasPrefix("*") ||
                              lastToken.hasPrefix("_") ||
                              lastToken.hasPrefix("[") ||
                              lastToken.hasPrefix("!") ||
                              lastToken.hasPrefix("`") ||
                              lastToken.hasPrefix("~") ||
                              lastToken.hasPrefix("{{") ||
                              trimmed.contains("|") ||
                              firstToken.hasSuffix(":")
            let isWordOrSentence = lastToken.contains(" ") || !lastToken.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" })
            if !isFormatted && !isWordOrSentence && id.isEmpty {
                return nil
            }
        }

        // Extract raw content string from trimmed starting at tokens[tokenIdx]
        var searchPos = trimmed.startIndex
        for i in 0..<tokenIdx {
            if let r = trimmed[searchPos...].range(of: tokens[i]) {
                searchPos = r.upperBound
            }
        }
        var rawContent = String(trimmed[searchPos...]).trimmingCharacters(in: .whitespaces)
        if rawContent.hasPrefix(":") {
            rawContent = String(rawContent.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        guard !rawContent.isEmpty else { return nil }

        let elements = splitPipes(in: rawContent)
        guard !elements.isEmpty else { return nil }

        let frame = MGroupFrame(
            id: id,
            rawStyle: rawStyle,
            style: initialStyle,
            styleIdentifier: styleIdentifier,
            bgImage: nil,
            attributes: attributes,
            bodyLines: [],
            inHeader: false,
            conditionalId: conditionalId,
            conditionalExpr: conditionalExpr
        )
        return SingleLineGroup(frame: frame, elements: elements)
    }

    static func splitPipes(in input: String) -> [String] {
        var results: [String] = []
        var current = ""
        var inBacktick = false
        var bracketDepth = 0
        var parenDepth = 0

        for ch in input {
            if ch == "`" {
                inBacktick.toggle()
                current.append(ch)
            } else if !inBacktick {
                if ch == "[" {
                    bracketDepth += 1
                    current.append(ch)
                } else if ch == "]" {
                    bracketDepth = max(0, bracketDepth - 1)
                    current.append(ch)
                } else if ch == "(" {
                    parenDepth += 1
                    current.append(ch)
                } else if ch == ")" {
                    parenDepth = max(0, parenDepth - 1)
                    current.append(ch)
                } else if ch == "|" && bracketDepth == 0 && parenDepth == 0 {
                    let trimmed = current.trimmingCharacters(in: .whitespaces)
                    if !trimmed.isEmpty {
                        results.append(trimmed)
                    }
                    current = ""
                } else {
                    current.append(ch)
                }
            } else {
                current.append(ch)
            }
        }
        let trimmed = current.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            results.append(trimmed)
        }
        return results
    }

    private func handleClose(frame: MGroupFrame) -> Bool {
        parser.closeImplicitBlocks()
        var f = frame
        if f.inHeader {
            f.inHeader = false
            emitGroupStart(&f)
        }
        emitGroupEnd(f)
        return true
    }

    private func handleOpen(trimmed: String) -> Bool {
        parser.closeImplicitBlocks()
        if let lastIdx = groupStack.indices.last, groupStack[lastIdx].inHeader {
            groupStack[lastIdx].inHeader = false
            emitGroupStart(&groupStack[lastIdx])
        }

        let remainder = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        var id = ""
        var rawStyle = ""
        var initialStyle = MarkdownGroup.Style.plain
        var styleIdentifier = MarkdownStyleIdentifier("plain")
        var attributes: [String: String] = [:]
        var conditionalId: String? = nil
        var conditionalExpr: String? = nil

        func applyCompound(_ compound: (style: String, layout: String)) {
            rawStyle = compound.style
            initialStyle = .style(for: compound.style, attributes: [:])
            styleIdentifier = MarkdownStyleIdentifier(compound.style)
            attributes["style"] = compound.style
            let lowerLayout = compound.layout.lowercased()
            if lowerLayout.hasPrefix("grid(") && compound.layout.hasSuffix(")") {
                let cols = String(compound.layout.dropFirst(5).dropLast()).trimmingCharacters(in: .whitespaces)
                attributes["layout"] = "grid"
                if !cols.isEmpty { attributes["columns"] = cols }
            } else {
                attributes["layout"] = compound.layout
            }
        }

        if !remainder.isEmpty {
            let tokens = parseTokens(from: remainder)
            var i = 0

            while i < tokens.count {
                let token = tokens[i]
                let lower = token.lowercased()

                // 1. Condition: if="..." or if:... or (if: ...)
                if lower == "if:" || lower == "(if:" {
                    let hadLeadingParen = lower.hasPrefix("(")
                    i += 1
                    if i < tokens.count {
                        var rawExpr = tokens[i]
                        i += 1
                        if hadLeadingParen {
                            while !rawExpr.hasSuffix(")") && i < tokens.count {
                                rawExpr += " " + tokens[i]
                                i += 1
                            }
                            if rawExpr.hasSuffix(")") {
                                rawExpr = String(rawExpr.dropLast())
                            }
                        } else if !rawExpr.hasPrefix("\"") && !rawExpr.hasPrefix("'") {
                            while i < tokens.count && !Self.isNextAttributeToken(tokens[i]) {
                                rawExpr += " " + tokens[i]
                                i += 1
                            }
                        }
                        let expr = cleanQuotes(rawExpr)
                        if !expr.isEmpty {
                            nextConditionalId += 1
                            conditionalId = "group-cond-\(nextConditionalId)"
                            conditionalExpr = expr
                            attributes["if"] = expr
                        }
                    }
                } else if lower.hasPrefix("if:") || lower.hasPrefix("(if:") {
                    let hadLeadingParen = lower.hasPrefix("(")
                    var rawExpr = String(token.dropFirst(hadLeadingParen ? 4 : 3))
                    i += 1
                    if hadLeadingParen {
                        while !rawExpr.hasSuffix(")") && i < tokens.count {
                            rawExpr += " " + tokens[i]
                            i += 1
                        }
                        if rawExpr.hasSuffix(")") {
                            rawExpr = String(rawExpr.dropLast())
                        }
                    } else if !rawExpr.hasPrefix("\"") && !rawExpr.hasPrefix("'") {
                        while i < tokens.count && !Self.isNextAttributeToken(tokens[i]) {
                            rawExpr += " " + tokens[i]
                            i += 1
                        }
                    }
                    let expr = cleanQuotes(rawExpr)
                    if !expr.isEmpty {
                        nextConditionalId += 1
                        conditionalId = "group-cond-\(nextConditionalId)"
                        conditionalExpr = expr
                        attributes["if"] = expr
                    }
                // 2. Condition: unless:... or (unless: ...)
                } else if lower == "unless:" || lower == "(unless:" {
                    let hadLeadingParen = lower.hasPrefix("(")
                    i += 1
                    if i < tokens.count {
                        var rawExpr = tokens[i]
                        i += 1
                        if hadLeadingParen {
                            while !rawExpr.hasSuffix(")") && i < tokens.count {
                                rawExpr += " " + tokens[i]
                                i += 1
                            }
                            if rawExpr.hasSuffix(")") {
                                rawExpr = String(rawExpr.dropLast())
                            }
                        } else if !rawExpr.hasPrefix("\"") && !rawExpr.hasPrefix("'") {
                            while i < tokens.count && !Self.isNextAttributeToken(tokens[i]) {
                                rawExpr += " " + tokens[i]
                                i += 1
                            }
                        }
                        let expr = cleanQuotes(rawExpr)
                        if !expr.isEmpty {
                            nextConditionalId += 1
                            conditionalId = "group-cond-\(nextConditionalId)"
                            conditionalExpr = "!(\(expr))"
                            attributes["unless"] = expr
                        }
                    }
                } else if lower.hasPrefix("unless:") || lower.hasPrefix("(unless:") {
                    let hadLeadingParen = lower.hasPrefix("(")
                    var rawExpr = String(token.dropFirst(hadLeadingParen ? 8 : 7))
                    i += 1
                    if hadLeadingParen {
                        while !rawExpr.hasSuffix(")") && i < tokens.count {
                            rawExpr += " " + tokens[i]
                            i += 1
                        }
                        if rawExpr.hasSuffix(")") {
                            rawExpr = String(rawExpr.dropLast())
                        }
                    } else if !rawExpr.hasPrefix("\"") && !rawExpr.hasPrefix("'") {
                        while i < tokens.count && !Self.isNextAttributeToken(tokens[i]) {
                            rawExpr += " " + tokens[i]
                            i += 1
                        }
                    }
                    let expr = cleanQuotes(rawExpr)
                    if !expr.isEmpty {
                        nextConditionalId += 1
                        conditionalId = "group-cond-\(nextConditionalId)"
                        conditionalExpr = "!(\(expr))"
                        attributes["unless"] = expr
                    }
                // 4. Columns / Min cell width: columns: N, grid(N), min-cell-width: N, min-width: N
                } else if lower.hasPrefix("columns:") || lower.hasPrefix("columns=") {
                    let delimIdx = token.firstIndex(where: { $0 == ":" || $0 == "=" })!
                    let after = String(token[token.index(after: delimIdx)...]).trimmingCharacters(in: .whitespaces)
                    if !after.isEmpty {
                        attributes["columns"] = cleanQuotes(after)
                    } else if i + 1 < tokens.count {
                        i += 1
                        attributes["columns"] = cleanQuotes(tokens[i])
                    }
                    i += 1
                } else if lower.hasPrefix("grid(") && token.hasSuffix(")") {
                    let cols = String(token.dropFirst(5).dropLast()).trimmingCharacters(in: .whitespaces)
                    rawStyle = "grid"
                    initialStyle = .grid
                    styleIdentifier = MarkdownStyleIdentifier("grid")
                    attributes["style"] = "grid"
                    if !cols.isEmpty { attributes["columns"] = cols }
                    i += 1
                } else if lower.hasPrefix("min-cell-width:") || lower.hasPrefix("min-width:") {
                    let colonIdx = token.firstIndex(of: ":")!
                    let afterColon = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                    if !afterColon.isEmpty {
                        attributes["min-cell-width"] = cleanQuotes(afterColon)
                    } else if i + 1 < tokens.count {
                        i += 1
                        attributes["min-cell-width"] = cleanQuotes(tokens[i])
                    }
                    i += 1
                // 6. Style modifiers like {plain}, {elevated}, {monochrome}, {same-color}
                } else if token.hasPrefix("{") && token.hasSuffix("}") && token.count >= 2 {
                    let inside = String(token.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                    let insideLower = inside.lowercased()
                    if insideLower == "same-color" || insideLower == "same" || insideLower == "monochrome" || insideLower == "mono" || insideLower == "shades" {
                        attributes["color"] = insideLower
                    } else if insideLower.hasPrefix("color:") || insideLower.hasPrefix("palette:") {
                        let colonIdx = inside.firstIndex(of: ":")!
                        let val = String(inside[inside.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                        if !val.isEmpty { attributes["color"] = cleanQuotes(val) }
                    } else {
                        rawStyle = inside
                        initialStyle = .style(for: inside, attributes: [:])
                        styleIdentifier = MarkdownStyleIdentifier(inside)
                        attributes["style"] = inside
                    }
                    i += 1
                // 7. style:name
                } else if lower.hasPrefix("style:") {
                    let sName = String(token.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                    rawStyle = sName
                    initialStyle = .style(for: sName, attributes: [:])
                    styleIdentifier = MarkdownStyleIdentifier(sName)
                    attributes["style"] = sName
                    i += 1
                // 7.1 color:name, palette:name, or standalone chart color modifiers (monochrome, same-color)
                } else if lower.hasPrefix("color:") || lower.hasPrefix("palette:") {
                    let colonIdx = token.firstIndex(of: ":")!
                    let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                    if !val.isEmpty {
                        attributes["color"] = cleanQuotes(val)
                    } else if i + 1 < tokens.count {
                        i += 1
                        attributes["color"] = cleanQuotes(tokens[i])
                    }
                    i += 1
                } else if initialStyle.isChart && (lower == "monochrome" || lower == "mono" || lower == "same-color" || lower == "same" || lower == "shades") {
                    attributes["color"] = lower
                    i += 1
                // 7.2 selection: @var or bind: @var
                } else if lower.hasPrefix("selection:") || lower.hasPrefix("bind:") {
                    let colonIdx = token.firstIndex(of: ":")!
                    let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                    if !val.isEmpty {
                        attributes["selection"] = cleanQuotes(val)
                    } else if i + 1 < tokens.count {
                        i += 1
                        attributes["selection"] = cleanQuotes(tokens[i])
                    }
                    i += 1
                // 7.3 onSelect: trigger or on-select: trigger
                } else if lower.hasPrefix("onselect:") || lower.hasPrefix("on-select:") {
                    let colonIdx = token.firstIndex(of: ":")!
                    let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                    if !val.isEmpty {
                        let existing = attributes["onSelect"]
                        attributes["onSelect"] = existing != nil ? "\(existing!);\(cleanQuotes(val))" : cleanQuotes(val)
                    } else if i + 1 < tokens.count {
                        i += 1
                        let val2 = cleanQuotes(tokens[i])
                        let existing = attributes["onSelect"]
                        attributes["onSelect"] = existing != nil ? "\(existing!);\(val2)" : val2
                    }
                    i += 1
                // 7.4 trigger: action
                } else if lower.hasPrefix("trigger:") {
                    let colonIdx = token.firstIndex(of: ":")!
                    let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                    if !val.isEmpty {
                        let existing = attributes["trigger"]
                        attributes["trigger"] = existing != nil ? "\(existing!);\(cleanQuotes(val))" : cleanQuotes(val)
                    } else if i + 1 < tokens.count {
                        i += 1
                        let val2 = cleanQuotes(tokens[i])
                        let existing = attributes["trigger"]
                        attributes["trigger"] = existing != nil ? "\(existing!);\(val2)" : val2
                    }
                    i += 1
                // 7.5 interactive or interactive: true/false
                } else if lower.hasPrefix("interactive:") {
                    let colonIdx = token.firstIndex(of: ":")!
                    let val = String(token[token.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                    attributes["interactive"] = cleanQuotes(val).lowercased()
                    i += 1
                } else if lower == "interactive" {
                    attributes["interactive"] = "true"
                    i += 1
                // 8. Compound archetypes (card+row, neutralCard+row, etc.) or known archetypes (card, row, auto, etc.)
                } else if let compound = Self.resolveCompoundArchetype(token) {
                    applyCompound(compound)
                    i += 1
                } else if i + 2 < tokens.count && (tokens[i + 1] == "+" || tokens[i + 1] == ",") {
                    var combined = tokens[i]
                    var step = 1
                    while i + step + 1 < tokens.count && (tokens[i + step] == "+" || tokens[i + step] == ",") {
                        combined += "+\(tokens[i + step + 1])"
                        step += 2
                    }
                    if let compound = Self.resolveCompoundArchetype(combined) {
                        applyCompound(compound)
                        i += step
                    } else if id.isEmpty {
                        id = token
                        i += 1
                    } else {
                        i += 1
                    }
                } else if Self.knownArchetypes.contains(lower) {
                    rawStyle = token
                    initialStyle = .style(for: token, attributes: [:])
                    styleIdentifier = MarkdownStyleIdentifier(token)
                    attributes["style"] = token
                    i += 1
                // 9. Identifier or custom archetype
                } else if id.isEmpty {
                    id = token
                    i += 1
                } else {
                    i += 1
                }
            }
        }

        groupStack.append(MGroupFrame(
            id: id,
            rawStyle: rawStyle,
            style: initialStyle,
            styleIdentifier: styleIdentifier,
            bgImage: nil,
            attributes: attributes,
            bodyLines: [],
            inHeader: true,
            conditionalId: conditionalId,
            conditionalExpr: conditionalExpr
        ))
        return true
    }

    private func handleHeader(trimmed: String) -> Bool {
        if trimmed.isEmpty {
            groupStack[groupStack.count - 1].inHeader = false
            emitGroupStart(&groupStack[groupStack.count - 1])
            return false
        }
        if trimmed.lowercased().hasPrefix("if:") {
            let expr = cleanQuotes(String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces))
            if !expr.isEmpty {
                nextConditionalId += 1
                groupStack[groupStack.count - 1].conditionalId = "group-cond-\(nextConditionalId)"
                groupStack[groupStack.count - 1].conditionalExpr = expr
                groupStack[groupStack.count - 1].attributes["if"] = expr
            }
            return true
        }
        if trimmed.lowercased().hasPrefix("unless:") {
            let expr = cleanQuotes(String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespaces))
            if !expr.isEmpty {
                nextConditionalId += 1
                groupStack[groupStack.count - 1].conditionalId = "group-cond-\(nextConditionalId)"
                groupStack[groupStack.count - 1].conditionalExpr = "!(\(expr))"
                groupStack[groupStack.count - 1].attributes["unless"] = expr
            }
            return true
        }
        if trimmed.lowercased().hasPrefix("style:") {
            let name = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            groupStack[groupStack.count - 1].rawStyle = name
            groupStack[groupStack.count - 1].style = name.isEmpty ? .plain : .style(for: name)
            groupStack[groupStack.count - 1].styleIdentifier = MarkdownStyleIdentifier(name)
            groupStack[groupStack.count - 1].attributes["style"] = name
            return true
        }
        if trimmed.lowercased().hasPrefix("bg-image:") {
            var value = String(trimmed.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            if (value.hasPrefix("\"") && value.hasSuffix("\"")) || (value.hasPrefix("'") && value.hasSuffix("'")) {
                value = String(value.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
            }
            groupStack[groupStack.count - 1].bgImage = value.isEmpty ? nil : value
            groupStack[groupStack.count - 1].attributes["bg-image"] = value
            return true
        }
        if trimmed == "---" {
            groupStack[groupStack.count - 1].inHeader = false
            emitGroupStart(&groupStack[groupStack.count - 1])
            return true
        }

        // Dynamic attribute extraction: any `key: value` pair in header
        if let colonIndex = trimmed.firstIndex(of: ":") {
            let key = String(trimmed[..<colonIndex]).trimmingCharacters(in: .whitespaces)
            let value = String(trimmed[trimmed.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
            let isValidKey = !key.isEmpty &&
                !trimmed.hasPrefix("[") &&
                !trimmed.hasPrefix("?") &&
                !trimmed.hasPrefix("#") &&
                !trimmed.hasPrefix(">") &&
                !trimmed.hasPrefix("|") &&
                !trimmed.hasPrefix("~") &&
                !trimmed.hasPrefix("!") &&
                !trimmed.hasPrefix("+") &&
                !trimmed.hasPrefix("^") &&
                !trimmed.hasPrefix("`") &&
                !trimmed.hasPrefix("@") &&
                !trimmed.hasPrefix("*") &&
                !trimmed.hasPrefix("-") &&
                key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
            if isValidKey {
                groupStack[groupStack.count - 1].attributes[key] = value
                if key.lowercased() == "id" && groupStack[groupStack.count - 1].id.isEmpty {
                    groupStack[groupStack.count - 1].id = value
                }
                return true
            }
        }

        // Implicit header end: emit start, fall through so this line is parsed as block content.
        groupStack[groupStack.count - 1].inHeader = false
        emitGroupStart(&groupStack[groupStack.count - 1])
        return false
    }

    private func emitGroupStart(_ frame: inout MGroupFrame) {
        if frame.attributes["layout"]?.lowercased() == "skeleton" && frame.conditionalExpr != nil {
            frame.attributes["skeleton-fallback"] = "true"
            frame.attributes.removeValue(forKey: "layout")
        }
        if let condId = frame.conditionalId, let expr = frame.conditionalExpr {
            parser.emitStart(.conditional(id: condId, exprString: expr))
            parser.emitStart(.conditionalTrue(id: condId))
        }
        let type = makeGroup(from: frame)
        parser.emitStart(.group(type: type))
    }

    private func emitGroupEnd(_ frame: MGroupFrame) {
        let type = makeGroup(from: frame)
        if type.style.isChart {
            let hasTable = frame.bodyLines.contains(where: { line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                return trimmed.hasPrefix("|") && trimmed.hasSuffix("|")
            })
            if !hasTable {
                parser.reportDiagnostic(
                    MarkdownParserDiagnostic(
                        severity: .warning,
                        message: "Chart group '\(type.id.isEmpty ? type.style.rawValue : type.id)' (style: \(type.style.rawValue)) contains no markdown pipe table."
                    )
                )
            }
        }
        parser.emitEnd(.group(type: type))
        if let condId = frame.conditionalId, let expr = frame.conditionalExpr {
            parser.emitEnd(.conditionalTrue(id: condId))
            parser.emitEnd(.conditional(id: condId, exprString: expr))
        }
    }

    private func makeGroup(from frame: MGroupFrame) -> MarkdownGroup {
        let style = MarkdownGroup.Style.style(
            for: frame.rawStyle.isEmpty ? frame.style.rawValue : frame.rawStyle,
            attributes: frame.attributes
        )
        return MarkdownGroup(
            style: style,
            bgImage: frame.bgImage,
            id: frame.id,
            attributes: frame.attributes,
            rawBody: frame.bodyLines.joined(separator: "\n"),
            styleIdentifier: frame.styleIdentifier
        )
    }

    private static func isNextAttributeToken(_ token: String) -> Bool {
        if token.hasPrefix("{") { return true }
        if token.hasSuffix(":") { return true }
        let lower = token.lowercased()
        let attrPrefixes = [
            "if:", "if=", "(if:", "unless:", "unless=", "(unless:",
            "id:", "id=", "columns:", "columns=", "min-cell-width:", "min-width:",
            "selection:", "bind:", "onselect:", "on-select:", "trigger:",
            "interactive:", "style:", "color:", "palette:", "grid("
        ]
        if attrPrefixes.contains(where: { lower.hasPrefix($0) }) { return true }
        if lower == "interactive" || lower == "monochrome" || lower == "mono" || lower == "same-color" || lower == "same" || lower == "shades" {
            return true
        }
        return false
    }

    private static func cleanQuotes(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if ((t.hasPrefix("\"") && t.hasSuffix("\"")) || (t.hasPrefix("'") && t.hasSuffix("'"))), t.count >= 2 {
            let quote = t.first!
            let inner = String(t.dropFirst().dropLast())
            if !inner.contains(quote) {
                return inner
            }
        }
        return t
    }

    private func cleanQuotes(_ s: String) -> String {
        Self.cleanQuotes(s)
    }

    private static func parseTokens(from remainder: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var inQuotes = false
        var quoteChar: Character = "\""
        var braceDepth = 0
        for char in remainder {
            if char == "\"" || char == "'" {
                if inQuotes && char == quoteChar {
                    inQuotes = false
                    current.append(char)
                } else if !inQuotes {
                    inQuotes = true
                    quoteChar = char
                    current.append(char)
                } else {
                    current.append(char)
                }
            } else if char == "{" && !inQuotes {
                braceDepth += 1
                current.append(char)
            } else if char == "}" && !inQuotes {
                braceDepth = max(0, braceDepth - 1)
                current.append(char)
            } else if char == " " && !inQuotes && braceDepth == 0 {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
            } else {
                current.append(char)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    private func parseTokens(from remainder: String) -> [String] {
        Self.parseTokens(from: remainder)
    }
}
