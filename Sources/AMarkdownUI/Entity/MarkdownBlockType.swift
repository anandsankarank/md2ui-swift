//
//  MarkdownBlockType.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/9/26.
//
import Foundation
import SwiftUI

public enum MarkdownBlockType: Sendable {
    case header(level: Int)
    case paragraph
    case unorderedList
    case orderedList
    case listItem(depth: Int, index: Int?)
    case listBlock(MarkdownListBlockType)
    case table
    case tableRow(isHeader: Bool, row: Int)
    case tableCell(isHeader: Bool, row: Int, column: Int, totalRows: Int, totalColumns: Int, alignment: TextAlignment)
    case codeBlock(language: String?)
    case group(MarkdownGroup)
    case panel(MarkdownPanel)
    case button(style: MarkdownAction.ActionStyle, full: Bool)
    case selections(
        style: MarkdownInput.SelectionsStyle,
        full: Bool,
    )
    case singleSelection(
        style: MarkdownInput.SingleSelectionStyle,
        full: Bool,
    )
    case inputField(style: MarkdownInput.InputStyle, full: Bool)
    case inputArea(
        placeHolder: String?,
        full: Bool,
        style: MarkdownInput.InputStyle,
    )
    case toggle(style: MarkdownInput.InputStyle, full: Bool)
    case slider(style: MarkdownInput.InputStyle, full: Bool, config: SliderConfig)
    case datePicker(style: MarkdownInput.InputStyle, config: DatePickerConfig, full: Bool)
    case segmented(style: MarkdownInput.InputStyle, full: Bool, config: SegmentedConfig)
    case progress(style: MarkdownInput.InputStyle, full: Bool, config: ProgressConfig)
    case searchablePicker(style: MarkdownInput.InputStyle, full: Bool, config: SearchablePickerConfig)
    case content
    case divider
    case dividerFull
    case blockquote
    case footnote(title: String)
    case image(alt: String, url: String, attributes: MarkdownImageAttributes)
    case media(MarkdownMedia)
    case accordion(style: MarkdownAccordion.Style)
    case chart(MarkdownChartData)
}

public enum MarkdownListBlockType: Sendable {
    case unordered
    case ordered
}

// MARK: - MarkdownBlockKind

/// High-level block classification used for targeted styling in `markdownBlockStyle`.
public enum MarkdownBlockKind: String, Hashable, Sendable, CaseIterable {
    case header
    case paragraph
    case unorderedList
    case orderedList
    case listItem
    case listBlock
    case table
    case tableRow
    case tableCell
    case codeBlock
    case group
    case panel
    case button
    case selections
    case singleSelection
    case inputField
    case inputArea
    case toggle
    case slider
    case datePicker
    case segmented
    case progress
    case searchablePicker
    case content
    case divider
    case dividerFull
    case blockquote
    case footnote
    case image
    case media
    case accordion
    case chart
}

extension MarkdownBlockType {
    /// The high-level block kind for targeted styling.
    public var kind: MarkdownBlockKind {
        switch self {
        case .header: return .header
        case .paragraph: return .paragraph
        case .unorderedList: return .unorderedList
        case .orderedList: return .orderedList
        case .listItem: return .listItem
        case .listBlock: return .listBlock
        case .table: return .table
        case .tableRow: return .tableRow
        case .tableCell: return .tableCell
        case .codeBlock: return .codeBlock
        case .group: return .group
        case .panel: return .panel
        case .button: return .button
        case .selections: return .selections
        case .singleSelection: return .singleSelection
        case .inputField: return .inputField
        case .inputArea: return .inputArea
        case .toggle: return .toggle
        case .slider: return .slider
        case .datePicker: return .datePicker
        case .segmented: return .segmented
        case .progress: return .progress
        case .searchablePicker: return .searchablePicker
        case .content: return .content
        case .divider: return .divider
        case .dividerFull: return .dividerFull
        case .blockquote: return .blockquote
        case .footnote: return .footnote
        case .image: return .image
        case .media: return .media
        case .accordion: return .accordion
        case .chart: return .chart
        }
    }

    /// The style identifier associated with this block, if any.
    public var styleName: String? {
        switch self {
        case .group(let group):
            switch group.style {
            case .custom(let name, _): return name
            case .card: return "card"
            case .positiveCard: return "positiveCard"
            case .negativeCard: return "negativeCard"
            case .neutralCard: return "neutralCard"
            case .hero: return "hero"
            case .carousel: return "carousel"
            case .grid: return "grid"
            case .row: return "row"
            case .column: return "column"
            case .flow: return "flow"
            case .auto: return "auto"
            case .skeleton: return "skeleton"
            case .plain: return "plain"
            case .spacer: return "spacer"
            case .liveContent: return "liveContent"
            case .tableview: return "tableview"
            case .chart: return "chart"
            case .barChart: return "barChart"
            case .horizontalBarChart: return "horizontalBarChart"
            case .lineChart: return "lineChart"
            case .areaChart: return "areaChart"
            case .pointChart: return "pointChart"
            case .pieChart: return "pieChart"
            case .progressChart: return "progressChart"
            }
        case .button(let style, _):
            switch style {
            case .custom(let name, _): return name
            case .primary: return "primary"
            case .secondary: return "secondary"
            case .ghost: return "ghost"
            case .destructive: return "destructive"
            case .plain: return "plain"
            case .processing: return "processing"
            case .chevron: return "chevron"
            }
        case .accordion(let style):
            switch style {
            case .custom(let name): return name
            case .chevron: return "chevron"
            case .showMore: return "showMore"
            }
        case .inputField(let style, _):
            switch style {
            case .custom(let name, _): return name
            case .default: return "default"
            }
        case .inputArea(_, _, let style):
            switch style {
            case .custom(let name, _): return name
            case .default: return "default"
            }
        case .toggle(let style, _):
            switch style {
            case .custom(let name, _): return name
            case .default: return "default"
            }
        case .slider(let style, _, _):
            switch style {
            case .custom(let name, _): return name
            case .default: return "default"
            }
        case .datePicker(let style, _, _):
            switch style {
            case .custom(let name, _): return name
            case .default: return "default"
            }
        case .segmented(let style, _, _):
            switch style {
            case .custom(let name, _): return name
            case .default: return "default"
            }
        case .progress(let style, _, _):
            switch style {
            case .custom(let name, _): return name
            case .default: return "default"
            }
        case .searchablePicker(let style, _, _):
            switch style {
            case .custom(let name, _): return name
            case .default: return "default"
            }
        case .selections(let style, _):
            switch style {
            case .custom(let name): return name
            case .card: return "card"
            case .default: return "default"
            }
        case .singleSelection(let style, _):
            switch style {
            case .custom(let name): return name
            case .card: return "card"
            case .default: return "default"
            }
        case .media(let media):
            return media.style
        case .chart(let data):
            return data.type.rawValue
        default:
            return nil
        }
    }

    /// The style target associated with this block, if any.
    public var styleTarget: MarkdownBlockStyleTarget? {
        switch self {
        case .group(let group):
            return MarkdownBlockStyleTarget(group.style)
        case .button(let style, _):
            return MarkdownBlockStyleTarget(style)
        case .accordion(let style):
            return MarkdownBlockStyleTarget(style)
        case .inputField(let style, _):
            return MarkdownBlockStyleTarget(style)
        case .inputArea(_, _, let style):
            return MarkdownBlockStyleTarget(style)
        case .toggle(let style, _):
            return MarkdownBlockStyleTarget(style)
        case .slider(let style, _, _):
            return MarkdownBlockStyleTarget(style)
        case .datePicker(let style, _, _):
            return MarkdownBlockStyleTarget(style)
        case .segmented(let style, _, _):
            return MarkdownBlockStyleTarget(style)
        case .progress(let style, _, _):
            return MarkdownBlockStyleTarget(style)
        case .selections(let style, _):
            return MarkdownBlockStyleTarget(style)
        case .singleSelection(let style, _):
            return MarkdownBlockStyleTarget(style)
        case .chart(let data):
            switch data.type {
            case .bar: return .barChart
            case .horizontalBar: return .horizontalBarChart
            case .line: return .lineChart
            case .area: return .areaChart
            case .point: return .pointChart
            case .pie: return .pieChart
            case .progress: return .progressChart
            }
        default:
            return nil
        }
    }
}

// MARK: - MarkdownBlockStyleTarget

/// Target style classification used for selective block overriding in `markdownBlockStyle`.
///
/// Supports built-in style archetypes (e.g. `.card`, `.hero`, `.primary`), custom string identifiers
/// (e.g. `.custom("promoCard")`), and direct string literals (`style: "promoCard"`).
public enum MarkdownBlockStyleTarget: Equatable, Hashable, Sendable, ExpressibleByStringLiteral {
    // Custom style defined in markdown
    case custom(String)

    // Group style archetypes
    case card
    case positiveCard
    case negativeCard
    case neutralCard
    case hero
    case carousel
    case grid
    case row
    case column
    case flow
    case auto
    case skeleton
    case plain
    case spacer
    case liveContent
    case tableview

    // Chart style archetypes
    case chart
    case barChart
    case horizontalBarChart
    case lineChart
    case areaChart
    case pointChart
    case pieChart
    case progressChart

    // Button style archetypes
    case primary
    case secondary
    case ghost
    case destructive
    case processing

    // Accordion style archetypes
    case chevron
    case showMore

    // General default style
    case `default`

    /// The canonical style identifier string for this target.
    public var styleName: String {
        switch self {
        case .custom(let name): return name
        case .card: return "card"
        case .positiveCard: return "positiveCard"
        case .negativeCard: return "negativeCard"
        case .neutralCard: return "neutralCard"
        case .hero: return "hero"
        case .carousel: return "carousel"
        case .grid: return "grid"
        case .row: return "row"
        case .column: return "column"
        case .flow: return "flow"
        case .auto: return "auto"
        case .skeleton: return "skeleton"
        case .plain: return "plain"
        case .spacer: return "spacer"
        case .liveContent: return "liveContent"
        case .tableview: return "tableview"
        case .chart: return "chart"
        case .barChart: return "barChart"
        case .horizontalBarChart: return "horizontalBarChart"
        case .lineChart: return "lineChart"
        case .areaChart: return "areaChart"
        case .pointChart: return "pointChart"
        case .pieChart: return "pieChart"
        case .progressChart: return "progressChart"
        case .primary: return "primary"
        case .secondary: return "secondary"
        case .ghost: return "ghost"
        case .destructive: return "destructive"
        case .processing: return "processing"
        case .chevron: return "chevron"
        case .showMore: return "showMore"
        case .default: return "default"
        }
    }

    public init(stringLiteral value: String) {
        self = .custom(value)
    }

    public init(_ groupStyle: MarkdownGroup.Style) {
        switch groupStyle {
        case .card: self = .card
        case .positiveCard: self = .positiveCard
        case .negativeCard: self = .negativeCard
        case .neutralCard: self = .neutralCard
        case .hero: self = .hero
        case .carousel: self = .carousel
        case .grid: self = .grid
        case .row: self = .row
        case .column: self = .column
        case .flow: self = .flow
        case .auto: self = .auto
        case .skeleton: self = .skeleton
        case .plain: self = .plain
        case .spacer: self = .spacer
        case .liveContent: self = .liveContent
        case .tableview: self = .tableview
        case .chart: self = .chart
        case .barChart: self = .barChart
        case .horizontalBarChart: self = .horizontalBarChart
        case .lineChart: self = .lineChart
        case .areaChart: self = .areaChart
        case .pointChart: self = .pointChart
        case .pieChart: self = .pieChart
        case .progressChart: self = .progressChart
        case .custom(let name, _): self = .custom(name)
        }
    }

    public init(_ actionStyle: MarkdownAction.ActionStyle) {
        switch actionStyle {
        case .primary: self = .primary
        case .secondary: self = .secondary
        case .ghost: self = .ghost
        case .destructive: self = .destructive
        case .plain: self = .plain
        case .processing: self = .processing
        case .chevron: self = .chevron
        case .custom(let name, _): self = .custom(name)
        }
    }

    public init(_ accordionStyle: MarkdownAccordion.Style) {
        switch accordionStyle {
        case .chevron: self = .chevron
        case .showMore: self = .showMore
        case .custom(let name): self = .custom(name)
        }
    }

    public init(_ inputStyle: MarkdownInput.InputStyle) {
        switch inputStyle {
        case .default: self = .default
        case .custom(let name, _): self = .custom(name)
        }
    }

    public init(_ selectionsStyle: MarkdownInput.SelectionsStyle) {
        switch selectionsStyle {
        case .default: self = .default
        case .card: self = .card
        case .custom(let name): self = .custom(name)
        }
    }

    public init(_ singleSelectionStyle: MarkdownInput.SingleSelectionStyle) {
        switch singleSelectionStyle {
        case .default: self = .default
        case .card: self = .card
        case .custom(let name): self = .custom(name)
        }
    }
}

