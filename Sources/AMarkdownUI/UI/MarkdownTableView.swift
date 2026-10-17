//
//  MarkdownTableView.swift
//  MarkdownUI
//
import SwiftUI

// MARK: - Native Grid-Based Table View

struct MarkdownTableView: View {
    let headers: [AttributedString]
    let rows: [[AttributedString]]
    let alignments: [TextAlignment]
    @Environment(\.markdownBlockStyle) private var blockStyle

    var body: some View {
        let totalRows = 1 + rows.count
        let totalColumns = headers.count

        rowView(texts: headers, isHeader: true, row: 0, totalRows: totalRows, totalColumns: totalColumns)
        ForEach(0..<rows.count, id: \.self) { row in
            rowView(texts: rows[row], isHeader: false, row: row + 1, totalRows: totalRows, totalColumns: totalColumns)
        }
    }

    private func alignment(for column: Int) -> TextAlignment {
        guard column < alignments.count else { return .leading }
        return alignments[column]
    }

    @ViewBuilder
    private func cellView(text: AttributedString, isHeader: Bool, row: Int, column: Int, totalRows: Int, totalColumns: Int) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                MarkdownTextView(text: text)
            ),
            type: .tableCell(isHeader: isHeader, row: row, column: column, totalRows: totalRows, totalColumns: totalColumns, alignment: alignment(for: column))
        )
        blockStyle.render(config, fallback: .defaultStyle)
    }

    @ViewBuilder
    private func rowView(texts: [AttributedString], isHeader: Bool, row: Int, totalRows: Int, totalColumns: Int) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                ForEach(0..<texts.count, id: \.self) { col in
                    cellView(text: texts[col], isHeader: isHeader, row: row, column: col, totalRows: totalRows, totalColumns: totalColumns)
                }
            ),
            type: .tableRow(isHeader: isHeader, row: row)
        )
        blockStyle.render(config, fallback: .defaultStyle)
    }
}
