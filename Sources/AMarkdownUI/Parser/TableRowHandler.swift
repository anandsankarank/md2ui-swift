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

    // Splits a table row on "|" while ignoring "|" inside {{...}} interpolation tokens.
    private func splitTableCells(_ row: String) -> [String] {
        var cells: [String] = []
        var current = ""
        var insideInterpolation = false
        var i = row.startIndex
        while i < row.endIndex {
            let c = row[i]
            let next = row.index(after: i)
            if !insideInterpolation, c == "{", next < row.endIndex, row[next] == "{" {
                insideInterpolation = true
                current.append("{")
                current.append("{")
                i = row.index(after: next)
            } else if insideInterpolation, c == "}", next < row.endIndex, row[next] == "}" {
                insideInterpolation = false
                current.append("}")
                current.append("}")
                i = row.index(after: next)
            } else if !insideInterpolation, c == "|" {
                cells.append(current)
                current = ""
                i = next
            } else {
                current.append(c)
                i = next
            }
        }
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
