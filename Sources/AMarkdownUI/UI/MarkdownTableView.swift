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

// MARK: - Weighted Table Row Layout (SwiftUI Layout Protocol)

@available(iOS 16.0, macOS 13.0, *)
struct WeightedTableRowLayout: Layout {
    let weights: [CGFloat]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        guard width > 0, !subviews.isEmpty else { return .zero }

        var maxHeight: CGFloat = 0
        for (index, subview) in subviews.enumerated() {
            let colWeight = index < weights.count ? weights[index] : (1.0 / CGFloat(subviews.count))
            let colWidth = width * colWeight
            let subviewSize = subview.sizeThatFits(ProposedViewSize(width: colWidth, height: nil))
            maxHeight = max(maxHeight, subviewSize.height)
        }
        return CGSize(width: width, height: maxHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard bounds.width > 0, !subviews.isEmpty else { return }
        var currentX = bounds.minX

        for (index, subview) in subviews.enumerated() {
            let colWeight = index < weights.count ? weights[index] : (1.0 / CGFloat(subviews.count))
            let colWidth = bounds.width * colWeight
            subview.place(
                at: CGPoint(x: currentX, y: bounds.minY),
                proposal: ProposedViewSize(width: colWidth, height: bounds.height)
            )
            currentX += colWidth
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

    var body: some View {
        let weights = calculateColumnWeights()
        let longestWords = calculateLongestWords()
        let minRequiredWidth = minimumFeasibleWidth(weights: weights, longestWords: longestWords)

        ViewThatFits(in: .horizontal) {
            wideTableView(weights: weights)
                .frame(minWidth: minRequiredWidth)
            compactCardStackView
        }
        .frame(maxWidth: .infinity)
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

    private func longestWordLength(in text: String) -> Int {
        let words = text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        return words.reduce(0) { max($0, $1.count) }
    }

    private func calculateLongestWords() -> [Int] {
        let colCount = max(headers.count, rows.map(\.count).max() ?? 0, 1)
        return (0..<colCount).map { c -> Int in
            var maxLen = c < headers.count ? longestWordLength(in: plainText(from: headers[c])) : 0
            for row in rows {
                if c < row.count {
                    maxLen = max(maxLen, longestWordLength(in: plainText(from: row[c])))
                }
            }
            return max(10, min(24, maxLen))
        }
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
        return max(size.width, 7.5)
    }
    #elseif canImport(AppKit)
    private var dynamicCharWidth: CGFloat {
        let font = NSFont.preferredFont(forTextStyle: .body)
        let size = ("0" as NSString).size(withAttributes: [.font: font])
        return max(size.width, 7.5)
    }
    #else
    private var dynamicCharWidth: CGFloat { 7.8 }
    #endif

    private func minimumFeasibleWidth(weights: [CGFloat], longestWords: [Int]) -> CGFloat {
        guard !weights.isEmpty else { return 0 }
        let cellPadding: CGFloat = 24.0 // 12pt horizontal padding on each side
        let charWidth = dynamicCharWidth

        var requiredTotalWidth: CGFloat = 0
        for (index, w) in weights.enumerated() {
            if w > 0 {
                let requiredChars = CGFloat(index < longestWords.count ? longestWords[index] : 10)
                let colRequired = ((requiredChars * charWidth) + cellPadding) / w
                requiredTotalWidth = max(requiredTotalWidth, colRequired)
            }
        }
        return requiredTotalWidth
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
    private func wideTableView(weights: [CGFloat]) -> some View {
        let totalRows = 1 + rows.count
        let totalColumns = headers.count

        VStack(alignment: .leading, spacing: 0) {
            rowView(texts: headers, isHeader: true, row: 0, totalRows: totalRows, totalColumns: totalColumns, weights: weights)
            ForEach(0..<rows.count, id: \.self) { row in
                rowView(texts: rows[row], isHeader: false, row: row + 1, totalRows: totalRows, totalColumns: totalColumns, weights: weights)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func cellView(text: AttributedString, isHeader: Bool, row: Int, column: Int, totalRows: Int, totalColumns: Int) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                MarkdownTextView(text: text)
                    .frame(maxWidth: .infinity, alignment: alignment(for: column).tableCellAlignment)
            ),
            type: .tableCell(isHeader: isHeader, row: row, column: column, totalRows: totalRows, totalColumns: totalColumns, alignment: alignment(for: column))
        )
        blockStyle.render(config, fallback: .defaultStyle)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func rowView(texts: [AttributedString], isHeader: Bool, row: Int, totalRows: Int, totalColumns: Int, weights: [CGFloat]) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                WeightedTableRowLayout(weights: weights) {
                    ForEach(0..<texts.count, id: \.self) { col in
                        cellView(text: texts[col], isHeader: isHeader, row: row, column: col, totalRows: totalRows, totalColumns: totalColumns)
                    }
                }
            ),
            type: .tableRow(isHeader: isHeader, row: row)
        )
        blockStyle.render(config, fallback: .defaultStyle)
            .frame(maxWidth: .infinity)
    }
}


