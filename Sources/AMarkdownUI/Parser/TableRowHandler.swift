//
//  TableRowHandler.swift
//  MarkdownUI
//
import SwiftUI

// MARK: - Table Row Handler (| Cell | Cell |)
// Owns: isInsideTable.
final class TableRowHandler: MarkdownLineHandler, MarkdownResettableHandler, MarkdownImplicitCloseHandler {
    unowned let parser: any MarkdownParserContext
    private var isInsideTable = false

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() { isInsideTable = false }

    func close() {
        if isInsideTable {
            parser.emitEnd(.table)
            isInsideTable = false
        }
    }

    func handle(line: String, trimmed: String) -> Bool {
        guard trimmed.hasPrefix("|"), trimmed.hasSuffix("|") else { return false }
        parser.closeImplicitBlocks(excluding: self)
        // Separator row — parse alignment and emit, then skip rendering
        if trimmed.replacingOccurrences(of: " ", with: "").allSatisfy({ $0 == "|" || $0 == "-" || $0 == ":" }) {
            let alignments = parseAlignments(from: trimmed)
            parser.emitStart(.tableAlignments(alignments))
            parser.emitEnd(.tableAlignments(alignments))
            return true
        }
        let isHeaderRow = !isInsideTable
        if !isInsideTable {
            isInsideTable = true
            parser.emitStart(.table)
        }
        parser.emitStart(.tableRow(isHeader: isHeaderRow))
        let cells = splitTableCells(trimmed).map { $0.trimmingCharacters(in: .whitespaces) }
        for cellContent in cells.dropFirst().dropLast() {
            parser.emitStart(.tableCell)
            parser.parseInlineContent(cellContent)
            parser.emitEnd(.tableCell)
        }
        parser.emitEnd(.tableRow(isHeader: isHeaderRow))
        return true
    }

    // Splits a table row on "|" while ignoring "|" inside {{...}} interpolations,
    // escaped pipes \|, and backtick code spans `...`.
    private func splitTableCells(_ row: String) -> [String] {
        var cells: [String] = []
        var current = ""
        var insideInterpolation = false
        var insideCode = false
        var codeTickCount = 0
        var escaped = false

        var i = row.startIndex
        while i < row.endIndex {
            let c = row[i]
            let next = row.index(after: i)

            if escaped {
                if c == "|" {
                    current.append("|")
                } else {
                    current.append("\\")
                    current.append(c)
                }
                escaped = false
                i = next
                continue
            }

            if c == "\\" {
                escaped = true
                i = next
                continue
            }

            // Check for interpolation braces {{ ... }}
            if !insideCode, !insideInterpolation, c == "{", next < row.endIndex, row[next] == "{" {
                insideInterpolation = true
                current.append("{")
                current.append("{")
                i = row.index(after: next)
                continue
            } else if !insideCode, insideInterpolation, c == "}", next < row.endIndex, row[next] == "}" {
                insideInterpolation = false
                current.append("}")
                current.append("}")
                i = row.index(after: next)
                continue
            }

            // Check for code span backticks
            if !insideInterpolation, c == "`" {
                var count = 1
                var scan = next
                while scan < row.endIndex && row[scan] == "`" {
                    count += 1
                    scan = row.index(after: scan)
                }
                current.append(contentsOf: repeatElement("`", count: count))
                if !insideCode {
                    insideCode = true
                    codeTickCount = count
                } else if codeTickCount == count {
                    insideCode = false
                    codeTickCount = 0
                }
                i = scan
                continue
            }

            // Unescaped, un-nested pipe separates cells
            if !insideInterpolation, !insideCode, c == "|" {
                cells.append(current)
                current = ""
                i = next
                continue
            }

            current.append(c)
            i = next
        }

        if escaped { current.append("\\") }
        cells.append(current)
        return cells
    }

    private func parseAlignments(from separator: String) -> [TextAlignment] {
        separator.components(separatedBy: "|")
            .dropFirst().dropLast()
            .map { cell in
                let t = cell.trimmingCharacters(in: .whitespaces)
                switch (t.hasPrefix(":"), t.hasSuffix(":")) {
                case (true, true):  return .center
                case (false, true): return .trailing
                default:            return .leading
                }
            }
    }
}
