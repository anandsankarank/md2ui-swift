//
//  ActionLinkHandler.swift
//  MarkdownUI
//
import Foundation

// MARK: - Standalone Action Link & Multi-Action Row Handler
// Adheres strictly to The 3 Golden Rules:
// 1. Standalone Lines Only: Activates only on lines consisting entirely of actions, spacers, and operators.
// 2. Tiny Symbol Set: '...' for flexible spacer, '=' for equal flex-grow.
// 3. Shorthand Attributes: {primary}, {ghost}, etc. without 'style:' prefix.
//
// Supports:
// - Standalone single action: [Label](action:...){primary}
// - Split / Space-Between: [Cancel](action:cancel){ghost} ... [Confirm](action:confirm){primary}
// - Centered: ... [Yes] [No] ... or ... [Yes] = [No] ...
// - Trailing: ... [Submit]{primary}
// - Leading cluster: [Save]{secondary} [Publish]{primary}
// - Equal Flex-Grow: [Decline] = [Accept]
struct ActionLinkHandler: MarkdownLineHandler {
    unowned let parser: any MarkdownParserContext

    private struct ParsedActionToken {
        let label: String
        let url: String
        let attributes: [String: String]
        let isPanelRef: Bool
        let hasExplicitURL: Bool
    }

    private enum RowToken {
        case spacer
        case equal
        case action(ParsedActionToken)
    }

    func handle(line: String, trimmed: String) -> Bool {
        // Rule 1: Quick rejection for lines that cannot possibly be an action row
        guard trimmed.hasPrefix("[") || trimmed.hasPrefix("...") else { return false }

        // Tokenize line into action items, spacers, and equal operators
        guard let tokens = tokenize(line: trimmed), !tokens.isEmpty else { return false }

        let actionTokens: [ParsedActionToken] = tokens.compactMap {
            if case .action(let act) = $0 { return act }
            return nil
        }
        guard !actionTokens.isEmpty else { return false }

        let hasSpacer = tokens.contains { if case .spacer = $0 { return true }; return false }
        let hasEqual = tokens.contains { if case .equal = $0 { return true }; return false }

        // Single action without spacers or equals
        if tokens.count == 1, case .action(let token) = tokens[0] {
            let hasActionScheme = isActionScheme(token.url)
            let hasActionStyle = token.attributes["style"] != nil
            guard hasActionScheme || hasActionStyle || token.isPanelRef else { return false }

            let action = makeAction(from: token, line: trimmed)
            parser.closeImplicitBlocks()
            parser.emitStart(.action(type: action))
            if !token.isPanelRef {
                parser.emitStart(.paragraph)
                parser.parseInlineContent(token.label)
                parser.emitEnd(.paragraph)
            }
            parser.emitEnd(.action(type: action))
            return true
        }

        // Multi-token action row (with spacers, equals, or multiple buttons)
        // If there are no spacers and no equals, verify at least one button qualifies as an action
        if !hasSpacer && !hasEqual {
            let qualifies = actionTokens.contains {
                !$0.hasExplicitURL || isActionScheme($0.url) || $0.attributes["style"] != nil || $0.isPanelRef
            }
            guard qualifies else { return false }
        }

        parser.closeImplicitBlocks()

        let groupStyle: MarkdownGroup.Style = (hasSpacer ? .row : (hasEqual ? .auto : .row))
        let group = MarkdownGroup(style: groupStyle)

        parser.emitStart(.group(type: group))

        for token in tokens {
            switch token {
            case .spacer:
                let spacerGroup = MarkdownGroup(style: .spacer)
                parser.emitStart(.group(type: spacerGroup))
                parser.emitEnd(.group(type: spacerGroup))
            case .equal:
                // Operator handled by layout container (e.g. .auto)
                break
            case .action(let actToken):
                let action = makeAction(from: actToken, line: trimmed)
                parser.emitStart(.action(type: action))
                if !actToken.isPanelRef {
                    parser.emitStart(.paragraph)
                    parser.parseInlineContent(actToken.label)
                    parser.emitEnd(.paragraph)
                }
                parser.emitEnd(.action(type: action))
            }
        }

        parser.emitEnd(.group(type: group))
        return true
    }

    private func tokenize(line: String) -> [RowToken]? {
        var tokens: [RowToken] = []
        var cursor = line.startIndex

        while cursor < line.endIndex {
            // Skip whitespace
            while cursor < line.endIndex && line[cursor].isWhitespace {
                cursor = line.index(after: cursor)
            }
            if cursor >= line.endIndex { break }

            // Check for spacer: "..."
            if line[cursor...].hasPrefix("...") {
                var dotEnd = cursor
                while dotEnd < line.endIndex && line[dotEnd] == "." {
                    dotEnd = line.index(after: dotEnd)
                }
                let dotCount = line.distance(from: cursor, to: dotEnd)
                if dotCount >= 3 {
                    if case .spacer = tokens.last {
                        // Collapse consecutive spacers
                    } else {
                        tokens.append(.spacer)
                    }
                    cursor = dotEnd
                    continue
                } else {
                    return nil
                }
            }

            // Check for equal: "="
            if line[cursor] == "=" {
                tokens.append(.equal)
                cursor = line.index(after: cursor)
                continue
            }

            // Check for action bracket: "["
            if line[cursor] == "[" {
                let afterOpen = line.index(after: cursor)
                if afterOpen < line.endIndex && line[afterOpen] == "^" {
                    return nil // Footnote reference, not action row
                }

                guard let closeBracket = line[afterOpen...].firstIndex(of: "]") else {
                    return nil
                }

                let label = String(line[afterOpen..<closeBracket])
                var nextIdx = line.index(after: closeBracket)

                // Optional URL: (url)
                var parsedURL: String? = nil
                var hasExplicitURL = false
                var lookahead = nextIdx
                while lookahead < line.endIndex && line[lookahead].isWhitespace {
                    lookahead = line.index(after: lookahead)
                }
                if lookahead < line.endIndex && line[lookahead] == "(" {
                    let parenStart = line.index(after: lookahead)
                    var depth = 1
                    var scan = parenStart
                    var parenClose: String.Index? = nil
                    while scan < line.endIndex {
                        if line[scan] == "(" {
                            depth += 1
                        } else if line[scan] == ")" {
                            depth -= 1
                            if depth == 0 {
                                parenClose = scan
                                break
                            }
                        }
                        scan = line.index(after: scan)
                    }
                    guard let parenClose else { return nil }
                    let rawURL = String(line[parenStart..<parenClose]).trimmingCharacters(in: .whitespaces)
                    if !rawURL.isEmpty {
                        parsedURL = rawURL
                        hasExplicitURL = true
                    }
                    nextIdx = line.index(after: parenClose)
                }

                // Optional Attributes: {attrs}
                var attributes: [String: String] = [:]
                lookahead = nextIdx
                while lookahead < line.endIndex && line[lookahead].isWhitespace {
                    lookahead = line.index(after: lookahead)
                }
                if lookahead < line.endIndex && line[lookahead] == "{" {
                    let attrStart = line.index(after: lookahead)
                    var attrEnd: String.Index? = nil
                    var inQuotes = false
                    var scan = attrStart
                    while scan < line.endIndex {
                        if line[scan] == "\"" {
                            inQuotes.toggle()
                        } else if line[scan] == "}" && !inQuotes {
                            attrEnd = scan
                            break
                        }
                        scan = line.index(after: scan)
                    }
                    guard let matchedEnd = attrEnd else {
                        return nil
                    }
                    let rawAttrs = String(line[attrStart..<matchedEnd])
                    attributes = parseAttributes(rawAttrs)
                    nextIdx = line.index(after: matchedEnd)
                }

                let isPanelRef = label.hasPrefix(">>>")
                let finalURL: String
                if let u = parsedURL {
                    finalURL = u
                } else {
                    let slug = label.trimmingCharacters(in: .whitespaces)
                        .lowercased()
                        .replacingOccurrences(of: " ", with: "_")
                    finalURL = "action:\(slug)"
                }

                tokens.append(.action(ParsedActionToken(
                    label: label,
                    url: finalURL,
                    attributes: attributes,
                    isPanelRef: isPanelRef,
                    hasExplicitURL: hasExplicitURL
                )))

                cursor = nextIdx
                continue
            }

            // Any other character means this is not a dedicated action row
            return nil
        }

        return tokens
    }

    private func makeAction(from token: ParsedActionToken, line: String) -> MarkdownAction {
        let triggers = ActionHandler.parseTriggers(token.url)

        let rawStyle = token.attributes["style"] ?? "secondary"
        let actionStyle = MarkdownAction.ActionStyle.style(for: rawStyle, attributes: token.attributes)
        let isFull = (actionStyle == .chevron) || token.attributes["full"]?.lowercased() == "true" || token.attributes["full"] != nil

        let panelId: String? = {
            if token.isPanelRef {
                return String(token.label.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            }
            if let content = token.attributes["content"] ?? token.attributes["view"], content.hasPrefix(">>>") {
                return String(content.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            }
            return nil
        }()

        let hashVal = (line + token.label).hashValue
        let id = token.attributes["id"] ?? "action_\(hashVal == .min ? 0 : abs(hashVal))"

        let disabledRaw = token.attributes["disabled"]
        let isStaticDisabled = disabledRaw?.lowercased() == "true"
        let disabledCondition: MarkdownRuleExpr? = {
            guard let disabledRaw, !disabledRaw.isEmpty,
                  disabledRaw.lowercased() != "true",
                  disabledRaw.lowercased() != "false" else {
                return nil
            }
            return MarkdownRuleExprParser.parse(disabledRaw)
        }()

        return MarkdownAction(
            id: id,
            triggers: triggers,
            style: actionStyle,
            full: isFull,
            isDisabled: isStaticDisabled,
            disabledCondition: disabledCondition,
            attributes: token.attributes,
            rawBody: token.label,
            referencedPanelId: panelId,
            styleIdentifier: MarkdownStyleIdentifier(rawStyle)
        )
    }

    private func isActionScheme(_ url: String) -> Bool {
        var lower = url.lowercased()
        if lower.hasPrefix("<") && lower.hasSuffix(">") && lower.count >= 2 {
            lower = String(lower.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
        }
        return lower.hasPrefix("action:") ||
               lower.hasPrefix("event:") ||
               lower.hasPrefix("open-panel:") ||
               lower.hasPrefix("panel:") ||
               lower.hasPrefix("open-url:") ||
               lower.hasPrefix("url:") ||
               lower.hasPrefix("set:") ||
               lower.hasPrefix("toggle:") ||
               lower.hasPrefix("clear:") ||
               lower.hasPrefix("insert:") ||
               lower.hasPrefix("push:") ||
               lower.hasPrefix("remove:") ||
               lower.hasPrefix("delete:") ||
               lower.hasPrefix("submit:") ||
               lower == "submit" ||
               lower.hasPrefix("submit(") ||
               lower.hasPrefix("submit/") ||
               lower == "continue" ||
               lower.hasPrefix("continue(") ||
               lower.hasPrefix("continue/") ||
               lower == "next" ||
               lower == "#" ||
               lower == "#submit" ||
               lower == "#continue" ||
               lower.hasPrefix(">>>")
    }

    private func parseAttributes(_ raw: String) -> [String: String] {
        var dict: [String: String] = [:]

        // First split into comma-separated items (respecting quotes)
        var items: [String] = []
        var current = ""
        var inQuotes = false
        for char in raw {
            if char == "\"" {
                inQuotes.toggle()
                current.append(char)
            } else if char == "," && !inQuotes {
                if !current.trimmingCharacters(in: .whitespaces).isEmpty {
                    items.append(current.trimmingCharacters(in: .whitespaces))
                }
                current = ""
            } else {
                current.append(char)
            }
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty {
            items.append(current.trimmingCharacters(in: .whitespaces))
        }

        // If there were no commas, fall back to space-separated tokenization (respecting quotes)
        if items.count <= 1 && !raw.contains(",") {
            var spaceTokens: [String] = []
            var token = ""
            inQuotes = false
            for char in raw {
                if char == "\"" {
                    inQuotes.toggle()
                    token.append(char)
                } else if char.isWhitespace && !inQuotes {
                    if !token.isEmpty {
                        spaceTokens.append(token)
                        token = ""
                    }
                } else {
                    token.append(char)
                }
            }
            if !token.isEmpty { spaceTokens.append(token) }
            items = spaceTokens
        }

        for item in items {
            let part = item.trimmingCharacters(in: .whitespaces)
            guard !part.isEmpty else { continue }

            var key: String? = nil
            var val: String? = nil
            if let colonIdx = part.firstIndex(of: ":") {
                key = String(part[..<colonIdx]).trimmingCharacters(in: .whitespaces).lowercased()
                val = String(part[part.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
            }

            if let k = key, var v = val {
                if v.hasPrefix("\"") && v.hasSuffix("\"") && v.count >= 2 {
                    v = String(v.dropFirst().dropLast())
                }
                dict[k] = v
            } else {
                let subTokens = part.split(separator: " ").map(String.init)
                for sub in subTokens {
                    let lower = sub.lowercased()
                    if lower == "full" {
                        dict["full"] = "true"
                    } else if ["primary", "secondary", "ghost", "destructive", "plain", "processing", "chevron", "list", "cell", "tableview", "tableviewcell"].contains(lower) {
                        dict["style"] = (lower == "list" || lower == "cell" || lower == "tableview" || lower == "tableviewcell") ? "chevron" : lower
                    } else {
                        dict[sub] = "true"
                    }
                }
            }
        }
        return dict
    }
}
