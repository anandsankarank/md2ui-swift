//
//  MarkdownTableStyle.swift
//  MarkdownUI
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Table container style modifier

struct MarkdownTableStyle: ViewModifier {
    @Environment(\.markdownMaxParagraphWidth) private var maxParagraphWidth
    let columns: Int?
    let rows: Int?

    init(columns: Int? = nil, rows: Int? = nil) {
        self.columns = columns
        self.rows = rows
    }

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
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityDescription)
        .markdownIgnoreInContainerSizing(true)
    }

    private var accessibilityDescription: String {
        if let columns, let rows {
            return "Data table, \(columns) columns, \(rows) rows"
        }
        return "Data table"
    }
}

extension View {
    /// Applies the default table container decoration (border, corner radius, and accessibility).
    public func markdownTable(columns: Int? = nil, rows: Int? = nil) -> some View {
        self.modifier(MarkdownTableStyle(columns: columns, rows: rows))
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
    @Environment(\.markdownTableCellPadding) private var envCellPadding
    let isHeader: Bool
    let row: Int
    let column: Int
    let totalRows: Int
    let totalColumns: Int
    let alignment: TextAlignment

    func body(content: Content) -> some View {
        let isLastColumn = column == totalColumns - 1
        let isLastRow = row == totalRows - 1
        let hPadding = envCellPadding ?? 8.0
        return content
            .font(isHeader ? .body.bold() : .body)
            .multilineTextAlignment(alignment)
            .accessibilityAddTraits(isHeader ? .isHeader : [])
            .markdownPadding(.vertical, 8)
            .markdownPadding(.horizontal, hPadding)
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

    /// Applies the adaptive card decoration for compact mobile table reflow with VoiceOver accessibility.
    public func markdownAdaptiveTableCard(index: Int? = nil, total: Int? = nil, cornerRadius: CGFloat = 12, padding: CGFloat = 14, itemSpacing: CGFloat = 8) -> some View {
        self.modifier(MarkdownAdaptiveTableCardModifier(index: index, total: total, cornerRadius: cornerRadius, padding: padding, itemSpacing: itemSpacing))
    }

    /// Applies the adaptive table stack layout and accessibility grouping for mobile card reflow.
    public func markdownAdaptiveTableStack(entriesCount: Int, spacing: CGFloat = 12) -> some View {
        self.modifier(MarkdownAdaptiveTableStackModifier(entriesCount: entriesCount, spacing: spacing))
    }

    /// Applies the adaptive table card title section (badge, emphasized font, spacing, and separator).
    public func markdownAdaptiveTableTitle(header: AttributedString, spacing: CGFloat = 4) -> some View {
        self.modifier(MarkdownAdaptiveTableTitleModifier(header: header, spacing: spacing))
    }

    /// Applies the adaptive column badge decoration.
    public func markdownAdaptiveTableBadge() -> some View {
        self.modifier(MarkdownAdaptiveTableBadgeModifier())
    }

    /// Applies the adaptive key-value cell decoration with uppercase label, natural line wrapping, and unified VoiceOver element.
    public func markdownAdaptiveTableCell(header: String, isLast: Bool = false) -> some View {
        self.modifier(MarkdownAdaptiveTableCellModifier(header: header, isLast: isLast))
    }
}

// MARK: - Adaptive Table Stack Style Modifier (Compact Mobile Viewports)

public struct MarkdownAdaptiveTableStackModifier: ViewModifier {
    public let entriesCount: Int
    public let spacing: CGFloat

    public init(entriesCount: Int, spacing: CGFloat = 12) {
        self.entriesCount = entriesCount
        self.spacing = spacing
    }

    public func body(content: Content) -> some View {
        VStack(spacing: spacing) {
            content
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Data table, \(entriesCount) entries")
    }
}

// MARK: - Adaptive Table Card Style Modifier (Compact Mobile Viewports)

public struct MarkdownAdaptiveTableCardModifier: ViewModifier {
    public let index: Int?
    public let total: Int?
    public let cornerRadius: CGFloat
    public let padding: CGFloat
    public let itemSpacing: CGFloat

    public init(index: Int? = nil, total: Int? = nil, cornerRadius: CGFloat = 12, padding: CGFloat = 14, itemSpacing: CGFloat = 8) {
        self.index = index
        self.total = total
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.itemSpacing = itemSpacing
    }

    public func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: itemSpacing) {
            content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
        .cornerRadius(cornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityDescription)
    }

    private var accessibilityDescription: String {
        if let index, let total {
            return "Table entry \(index) of \(total)"
        }
        return "Table entry"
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
}

// MARK: - Adaptive Table Card Title Section Modifier

public struct MarkdownAdaptiveTableTitleModifier: ViewModifier {
    public let header: AttributedString
    public let spacing: CGFloat

    public init(header: AttributedString, spacing: CGFloat = 4) {
        self.header = header
        self.spacing = spacing
    }

    public func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            Text(header)
                .markdownAdaptiveTableBadge()
            content
                .font(.system(size: 15, weight: .bold))
            Divider()
                .padding(.vertical, 2)
        }
    }
}

// MARK: - Adaptive Table Badge Style Modifier

public struct MarkdownAdaptiveTableBadgeModifier: ViewModifier {
    public init() {}

    public func body(content: Content) -> some View {
        content
            .font(.system(size: 10, weight: .bold))
            .textCase(.uppercase)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.accentColor.opacity(0.12))
            .foregroundColor(.accentColor)
            .cornerRadius(4)
    }
}

// MARK: - Adaptive Table Cell Style Modifier

public struct MarkdownAdaptiveTableCellModifier: ViewModifier {
    public let header: String
    public let isLast: Bool

    public init(header: String, isLast: Bool = false) {
        self.header = header
        self.isLast = isLast
    }

    public func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(header)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
                .textCase(.uppercase)
            content
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(.primary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .overlay(alignment: .bottom) {
            if !isLast {
                Divider().opacity(0.3)
            }
        }
    }
}

