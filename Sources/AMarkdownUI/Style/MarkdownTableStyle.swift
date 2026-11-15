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

    /// Applies the adaptive card decoration for compact mobile table reflow.
    public func markdownAdaptiveTableCard(cornerRadius: CGFloat = 12, padding: CGFloat = 14) -> some View {
        self.modifier(MarkdownAdaptiveTableCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    /// Applies the adaptive column badge decoration.
    public func markdownAdaptiveTableBadge() -> some View {
        self.modifier(MarkdownAdaptiveTableBadgeModifier())
    }

    /// Applies the adaptive key-value cell decoration with uppercase label and natural line wrapping.
    public func markdownAdaptiveTableCell(header: String, isLast: Bool = false) -> some View {
        self.modifier(MarkdownAdaptiveTableCellModifier(header: header, isLast: isLast))
    }
}

// MARK: - Adaptive Table Card Style Modifier (Compact Mobile Viewports)

public struct MarkdownAdaptiveTableCardModifier: ViewModifier {
    public let cornerRadius: CGFloat
    public let padding: CGFloat

    public init(cornerRadius: CGFloat = 12, padding: CGFloat = 14) {
        self.cornerRadius = cornerRadius
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground)
            .cornerRadius(cornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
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
        .overlay(alignment: .bottom) {
            if !isLast {
                Divider().opacity(0.3)
            }
        }
    }
}

