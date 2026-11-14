//
//  MarkdownTableView.swift
//  MarkdownUI
//
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Native Adaptive Table View

struct MarkdownTableView: View {
    let headers: [AttributedString]
    let rows: [[AttributedString]]
    let alignments: [TextAlignment]
    @Environment(\.markdownBlockStyle) private var blockStyle
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if sizeClass == .compact && headers.count > 2 {
            compactCardStackView
        } else {
            ViewThatFits(in: .horizontal) {
                wideTableView
                compactCardStackView
            }
        }
    }

    private func alignment(for column: Int) -> TextAlignment {
        guard column < alignments.count else { return .leading }
        return alignments[column]
    }

    // MARK: - Compact Mobile Card Stack
    @ViewBuilder
    private var compactCardStackView: some View {
        VStack(spacing: 12) {
            ForEach(0..<rows.count, id: \.self) { rowIndex in
                let row = rows[rowIndex]
                VStack(alignment: .leading, spacing: 8) {
                    // Category badge & Title (First Column)
                    if let firstCol = row.first, let firstHeader = headers.first {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(firstHeader)
                                .markdownAdaptiveTableBadge()
                            MarkdownTextView(text: firstCol)
                                .font(.system(size: 15, weight: .bold))
                        }
                        Divider().padding(.vertical, 2)
                    }

                    // Key-Value rows
                    ForEach(1..<headers.count, id: \.self) { colIndex in
                        let header = headers[colIndex]
                        let val = colIndex < row.count ? row[colIndex] : AttributedString("—")
                        MarkdownTextView(text: val)
                            .markdownAdaptiveTableCell(header: String(header.characters), isLast: colIndex == headers.count - 1)
                    }
                }
                .markdownAdaptiveTableCard()
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Wide Multi-Column Table View
    @ViewBuilder
    private var wideTableView: some View {
        let totalRows = 1 + rows.count
        let totalColumns = headers.count

        VStack(alignment: .leading, spacing: 0) {
            rowView(texts: headers, isHeader: true, row: 0, totalRows: totalRows, totalColumns: totalColumns)
            ForEach(0..<rows.count, id: \.self) { row in
                rowView(texts: rows[row], isHeader: false, row: row + 1, totalRows: totalRows, totalColumns: totalColumns)
            }
        }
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
