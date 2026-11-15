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

// MARK: - Table Width Preference Key for Non-Destructive Measurement

private struct TableWidthPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 {
            value = next
        }
    }
}

// MARK: - Native Adaptive Table View

struct MarkdownTableView: View {
    let headers: [AttributedString]
    let rows: [[AttributedString]]
    let alignments: [TextAlignment]
    @Environment(\.markdownBlockStyle) private var blockStyle
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var availableWidth: CGFloat = 0

    var body: some View {
        let weights = calculateColumnWeights()
        let canFitHorizontally = (availableWidth > 0)
            ? isFeasibleHorizontally(availableWidth: availableWidth, weights: weights)
            : (sizeClass != .compact || headers.count <= 2)

        Group {
            if canFitHorizontally {
                wideTableView(weights: weights, totalWidth: availableWidth)
            } else {
                compactCardStackView
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: TableWidthPreferenceKey.self, value: proxy.size.width)
            }
        )
        .onPreferenceChange(TableWidthPreferenceKey.self) { width in
            if width > 0 && abs(self.availableWidth - width) > 1 {
                self.availableWidth = width
            }
        }
    }

    private func alignment(for column: Int) -> TextAlignment {
        guard column < alignments.count else { return .leading }
        return alignments[column]
    }

    // MARK: - Dynamic Type & Mode Weight Calculation

    private func plainText(from attrString: AttributedString) -> String {
        String(attrString.characters)
            .replacingOccurrences(of: "\\[([^\\]]+)\\]\\([^\\)]+\\)", with: "$1", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func calculateColumnWeights() -> [CGFloat] {
        let colCount = max(headers.count, rows.map(\.count).max() ?? 0, 1)
        var columnModes: [CGFloat] = []
        let binSize = 4
        let minCharFloor: CGFloat = 8

        for c in 0..<colCount {
            let headerText = c < headers.count ? plainText(from: headers[c]) : ""
            let headerLen = CGFloat(headerText.count)

            var bins: [Int: Int] = [:]
            for row in rows {
                let cellText = c < row.count ? plainText(from: row[c]) : ""
                let bin = (cellText.count / binSize) * binSize
                bins[bin, default: 0] += 1
            }

            var maxCount = 0
            var modeVal = headerLen
            for (bin, count) in bins {
                if count > maxCount {
                    maxCount = count
                    modeVal = CGFloat(bin) + CGFloat(binSize) / 2.0
                }
            }

            let effectiveMetric = max(headerLen, modeVal, minCharFloor)
            columnModes.append(effectiveMetric)
        }

        let total = columnModes.reduce(0, +)
        guard total > 0 else { return Array(repeating: 1.0 / CGFloat(colCount), count: colCount) }
        return columnModes.map { $0 / total }
    }

    #if canImport(UIKit)
    private var dynamicCharWidth: CGFloat {
        let font = UIFont.preferredFont(forTextStyle: .body)
        let size = ("0" as NSString).size(withAttributes: [.font: font])
        return max(size.width, 7.0)
    }
    #elseif canImport(AppKit)
    private var dynamicCharWidth: CGFloat {
        let font = NSFont.preferredFont(forTextStyle: .body)
        let size = ("0" as NSString).size(withAttributes: [.font: font])
        return max(size.width, 7.0)
    }
    #else
    private var dynamicCharWidth: CGFloat { 7.8 }
    #endif

    private func isFeasibleHorizontally(availableWidth: CGFloat, weights: [CGFloat]) -> Bool {
        guard availableWidth > 0, !weights.isEmpty else { return true }
        let cellPadding: CGFloat = 24.0 // 12pt horizontal padding on each side
        let charWidth = dynamicCharWidth

        for w in weights {
            let allocatedColWidth = availableWidth * w
            let usableWidth = allocatedColWidth - cellPadding
            let visibleChars = usableWidth / charWidth

            // If ANY column has fewer than 10 single-line characters without wrapping:
            if visibleChars < 10.0 {
                return false
            }
        }
        return true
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
    private func wideTableView(weights: [CGFloat], totalWidth: CGFloat) -> some View {
        let totalRows = 1 + rows.count
        let totalColumns = headers.count

        VStack(alignment: .leading, spacing: 0) {
            rowView(texts: headers, isHeader: true, row: 0, totalRows: totalRows, totalColumns: totalColumns, weights: weights, totalWidth: totalWidth)
            ForEach(0..<rows.count, id: \.self) { row in
                rowView(texts: rows[row], isHeader: false, row: row + 1, totalRows: totalRows, totalColumns: totalColumns, weights: weights, totalWidth: totalWidth)
            }
        }
    }

    @ViewBuilder
    private func cellView(text: AttributedString, isHeader: Bool, row: Int, column: Int, totalRows: Int, totalColumns: Int, width: CGFloat?) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                MarkdownTextView(text: text)
                    .frame(maxWidth: .infinity, alignment: alignment(for: column).tableCellAlignment)
            ),
            type: .tableCell(isHeader: isHeader, row: row, column: column, totalRows: totalRows, totalColumns: totalColumns, alignment: alignment(for: column))
        )
        let rendered = blockStyle.render(config, fallback: .defaultStyle)
        if let width = width, width > 0 {
            rendered.frame(width: width)
        } else {
            rendered.frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func rowView(texts: [AttributedString], isHeader: Bool, row: Int, totalRows: Int, totalColumns: Int, weights: [CGFloat], totalWidth: CGFloat) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                HStack(alignment: .top, spacing: 0) {
                    ForEach(0..<texts.count, id: \.self) { col in
                        let colWidth = (col < weights.count && totalWidth > 0) ? (totalWidth * weights[col]) : nil
                        cellView(text: texts[col], isHeader: isHeader, row: row, column: col, totalRows: totalRows, totalColumns: totalColumns, width: colWidth)
                    }
                }
            ),
            type: .tableRow(isHeader: isHeader, row: row)
        )
        blockStyle.render(config, fallback: .defaultStyle)
    }
}

