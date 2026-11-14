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

    private var cardBackground: Color {
        #if canImport(UIKit)
        return Color(uiColor: .secondarySystemBackground)
        #elseif canImport(AppKit)
        return Color(nsColor: .windowBackgroundColor)
        #else
        return Color.secondary.opacity(0.12)
        #endif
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
                            Text(firstHeader.uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.12))
                                .foregroundColor(.accentColor)
                                .cornerRadius(4)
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
                        VStack(alignment: .leading, spacing: 3) {
                            Text(header.uppercased())
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.secondary)
                            Text(val)
                                .font(.system(size: 14, weight: .regular, design: .monospaced))
                                .foregroundColor(.primary)
                        }
                        .padding(.vertical, 3)
                    }
                }
                .padding(14)
                .background(cardBackground)
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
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
        .background(cardBackground)
        .cornerRadius(12)
    }
}
