//
//  TableAccumulatorHandler.swift
//  MarkdownUI
//

// Handles table, tableRow, and tableCell tags.
struct TableAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        switch tag { case .table, .tableAlignments, .tableRow, .tableCell: return true; default: return false }
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .table:
            context.accumulatedTableHeaders.removeAll()
            context.accumulatedTableRows.removeAll()
            context.columnAlignments.removeAll()
        case .tableRow(let isHeader):
            context.currentTableRowCells.removeAll()
            context.processingHeaderRow = isHeader
        case .tableCell:
            context.beginTextScope()
        default: break
        }
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .tableCell:
            context.currentTableRowCells.append(context.currentBlockText)
        case .tableRow(let isHeader):
            if isHeader || context.processingHeaderRow {
                context.accumulatedTableHeaders = context.currentTableRowCells
            } else {
                context.accumulatedTableRows.append(context.currentTableRowCells)
            }
        case .tableAlignments(let alignments):
            context.columnAlignments = alignments
        case .table:
            context.pushBlock(.table(headers: context.accumulatedTableHeaders, rows: context.accumulatedTableRows, alignments: context.columnAlignments))
        default: break
        }
    }
}
