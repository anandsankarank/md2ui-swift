//
//  DataVariableHandler.swift
//  MarkdownUI
//
import Foundation

// Handles @key(value) data variable lines embedded in the markdown string,
// including multi-line JSON objects @user({ ... }) and JSON arrays @albums([ ... ]).
// Single-primitive variables are emitted as .variable tags.
// JSON objects are flattened with dot notation and emitted as .variable tags (e.g. user.name).
// JSON arrays of objects are stored in parser.parsedRecords for loop expansion (~~~ key as item).
final class DataVariableHandler: MarkdownLineHandler, MarkdownResettableHandler, MarkdownFinalizableHandler {
    unowned let parser: any MarkdownParserContext
    private var activeKey: String? = nil
    private var buffer: String = ""
    private var parenDepth: Int = 0
    private var activeQuote: Character? = nil

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() {
        activeKey = nil
        buffer = ""
        parenDepth = 0
        activeQuote = nil
    }

    func finalize() {
        guard let key = activeKey else { return }
        commitPayload(key: key, payloadString: buffer)
        reset()
    }

    func handle(line: String, trimmed: String) -> Bool {
        // If we are buffering a multi-line @key( ... )
        if let key = activeKey {
            buffer.append("\n" + line)
            updateDepth(in: line)
            if parenDepth <= 0 {
                // Outer parenthesis closed
                if let lastParen = buffer.lastIndex(of: ")") {
                    buffer = String(buffer[..<lastParen])
                }
                commitPayload(key: key, payloadString: buffer)
                reset()
            }
            return true
        }

        guard trimmed.hasPrefix("@"),
              let parenOpen = trimmed.firstIndex(of: "(")
        else { return false }

        let key = String(trimmed[trimmed.index(after: trimmed.startIndex)..<parenOpen])
            .trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return false }

        let afterParen = String(trimmed[trimmed.index(after: parenOpen)...])
        parenDepth = 1
        activeQuote = nil
        updateDepth(in: afterParen)

        if parenDepth <= 0 {
            // Closed on the same line
            var payloadStr = afterParen
            if let lastParen = payloadStr.lastIndex(of: ")") {
                payloadStr = String(payloadStr[..<lastParen])
            }
            commitPayload(key: key, payloadString: payloadStr)
            reset()
            return true
        } else {
            // Multi-line: start buffering
            activeKey = key
            buffer = afterParen
            return true
        }
    }

    private func updateDepth(in text: String) {
        var isEscaped = false
        for ch in text {
            if isEscaped {
                isEscaped = false
                continue
            }
            if ch == "\\" {
                isEscaped = true
                continue
            }
            if ch == "\"" || ch == "'" {
                if activeQuote == ch {
                    activeQuote = nil
                } else if activeQuote == nil {
                    activeQuote = ch
                }
                continue
            }
            if activeQuote == nil {
                if ch == "(" { parenDepth += 1 }
                else if ch == ")" { parenDepth -= 1 }
            }
        }
    }

    private func commitPayload(key: String, payloadString: String) {
        let isExternallyProvided = parser.parsedRecords[key] != nil || parser.parsedVariables[key] != nil
        let variable = MarkdownDataParser.parsePayload(payloadString)
        if !isExternallyProvided {
            parser.parsedVariables[key] = variable
        }
        parser.emitStart(.variable(key: key, value: variable))
        parser.emitEnd(.variable(key: key, value: variable))

        switch variable {
        case .object:
            let flattened = variable.flatten(prefix: key)
            for (fullKey, v) in flattened where fullKey != key {
                if parser.parsedVariables[fullKey] == nil {
                    parser.parsedVariables[fullKey] = v
                }
                parser.emitStart(.variable(key: fullKey, value: v))
                parser.emitEnd(.variable(key: fullKey, value: v))
            }
            if !isExternallyProvided {
                parser.parsedRecords[key] = [variable.flatten()]
            }
        case .array(let items):
            if !isExternallyProvided {
                var records: [[String: MarkdownVariable]] = []
                for item in items {
                    if case .object = item {
                        records.append(item.flatten())
                    } else {
                        records.append(["": item, "value": item])
                    }
                }
                parser.parsedRecords[key] = records
            }
        default:
            break
        }
    }
}
