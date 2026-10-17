//
//  MarkdownTableStyle.swift
//  MarkdownUI
//

import SwiftUI

// MARK: - Table container style modifier

struct MarkdownTableStyle: ViewModifier {
    @Environment(\.markdownMaxParagraphWidth) private var maxParagraphWidth
    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: maxParagraphWidth)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
        )
        .markdownIgnoreInContainerSizing(true)
    }
}

extension View {
    /// Applies the default table container decoration (border and corner radius).
    public func markdownTable() -> some View {
        self.modifier(MarkdownTableStyle())
    }
}

// MARK: - Table Row style modifier

struct MarkdownTableRowStyle: ViewModifier {
    let isHeader: Bool
    let row: Int

    func body(content: Content) -> some View {
        HStack(alignment: .top, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Table cell style modifier

extension TextAlignment {
    var tableCellAlignment: Alignment {
        switch self {
        case .leading:  return .topLeading
        case .center:   return .top
        case .trailing: return .topTrailing
        }
    }
}

struct MarkdownTableCellStyle: ViewModifier {
    let isHeader: Bool
    let row: Int
    let column: Int
    let totalRows: Int
    let totalColumns: Int
    let alignment: TextAlignment

    func body(content: Content) -> some View {
        let isLastColumn = column == totalColumns - 1
        let isLastRow = row == totalRows - 1
        return content
            .font(isHeader ? .body.bold() : .body)
            .multilineTextAlignment(alignment)
            .accessibilityAddTraits(isHeader ? .isHeader : [])
            .markdownPadding(.vertical, 8)
            .markdownPadding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment.tableCellAlignment)
            .background(isHeader ? Color.secondary.opacity(0.15) : .clear)
            .overlay(alignment: .trailing) {
                if !isLastColumn {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.3))
                        .frame(width: 1)
                }
            }
            .overlay(alignment: .bottom) {
                if !isLastRow {
                    Rectangle()
                        .fill(Color.secondary.opacity(isHeader ? 0.3 : 0.15))
                        .frame(height: isHeader ? 1 : 0.5)
                }
            }
    }
}

extension View {
    /// Applies the default table cell decoration (font, padding, header background, dividers).
    /// `totalRows` and `totalColumns` let the style know whether to draw trailing/bottom dividers.
    /// Override `.tableCell` in `.markdownBlockStyle` for full control,
    /// or call this inside a custom override to build on top of the defaults.
    public func markdownTableCell(isHeader: Bool, row: Int, column: Int, totalRows: Int, totalColumns: Int, alignment: TextAlignment = .leading) -> some View {
        self.modifier(MarkdownTableCellStyle(isHeader: isHeader, row: row, column: column, totalRows: totalRows, totalColumns: totalColumns, alignment: alignment))
    }

    public func markdownTableRow(isHeader: Bool, row: Int) -> some View {
        self.modifier(MarkdownTableRowStyle(isHeader: isHeader, row: row))
    }
}

