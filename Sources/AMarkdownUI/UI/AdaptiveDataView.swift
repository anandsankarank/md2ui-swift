//
//  AdaptiveDataView.swift
//  AMarkdownUI
//
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Data Models
public struct AdaptiveTableData: Identifiable {
    public let id: String
    public let headers: [String]
    public let rows: [[String]]

    public init(id: String = UUID().uuidString, headers: [String], rows: [[String]]) {
        self.id = id
        self.headers = headers
        self.rows = rows
    }
}

// MARK: - Adaptive Component
public struct AdaptiveDataView: View {
    public let data: AdaptiveTableData
    public var compactThreshold: CGFloat = 540

    @Environment(\.horizontalSizeClass) private var sizeClass

    public init(data: AdaptiveTableData, compactThreshold: CGFloat = 540) {
        self.data = data
        self.compactThreshold = compactThreshold
    }

    public var body: some View {
        GeometryReader { geometry in
            let isCompact = geometry.size.width < compactThreshold || sizeClass == .compact

            Group {
                if isCompact {
                    compactCardStackView
                } else {
                    wideTableView
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    // MARK: - Compact Mobile Card Stack
    @ViewBuilder
    private var compactCardStackView: some View {
        LazyVStack(spacing: 12) {
            ForEach(0..<data.rows.count, id: \.self) { rowIndex in
                let row = data.rows[rowIndex]
                VStack(alignment: .leading, spacing: 8) {
                    // Header row / primary identifier
                    if let firstCol = row.first, let firstHeader = data.headers.first {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(firstHeader)
                                .markdownAdaptiveTableBadge()
                            Text(firstCol)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.primary)
                        }
                        Divider().padding(.vertical, 4)
                    }

                    // Remaining key-value cells
                    ForEach(1..<data.headers.count, id: \.self) { colIndex in
                        let header = data.headers[colIndex]
                        let val = colIndex < row.count ? row[colIndex] : "—"
                        Text(val)
                            .markdownAdaptiveTableCell(header: header, isLast: colIndex == data.headers.count - 1)
                    }
                }
                .markdownAdaptiveTableCard()
            }
        }
    }

    // MARK: - Wide Multi-Column Table
    @ViewBuilder
    private var wideTableView: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
            GridRow {
                ForEach(data.headers, id: \.self) { header in
                    Text(header)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.secondary)
                        .textCase(.uppercase)
                }
            }
            .padding(.bottom, 4)

            Divider()

            ForEach(0..<data.rows.count, id: \.self) { rowIndex in
                let row = data.rows[rowIndex]
                GridRow {
                    ForEach(0..<data.headers.count, id: \.self) { colIndex in
                        let val = colIndex < row.count ? row[colIndex] : "—"
                        Text(val)
                            .font(.system(size: 14, weight: colIndex == 0 ? .semibold : .regular))
                            .foregroundColor(.primary)
                    }
                }
                .padding(.vertical, 4)

                if rowIndex < data.rows.count - 1 {
                    Divider().opacity(0.5)
                }
            }
        }
        .padding(16)
        .markdownTable()
    }
}
