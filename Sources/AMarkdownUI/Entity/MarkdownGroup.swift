//
//  MarkdownGroup.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/5/26.
//
import Foundation
import SwiftUI

public struct MarkdownGroup: Equatable, Hashable, Sendable {
    public let style: Style
    /// URL string for a background image rendered behind the group's content.
    public let bgImage: String?
    /// Optional group identifier (e.g. `::: revenueChart`).
    public let id: String
    /// All dynamic key-value properties defined in the group header before `---`.
    public let attributes: [String: String]
    /// Raw markdown body content contained inside the group.
    public let rawBody: String
    /// Structured inner body container.
    public var body: MarkdownCustomBody {
        MarkdownCustomBody(rawBody)
    }
    /// Parsed style identifier for namespaced style resolution.
    public let styleIdentifier: MarkdownStyleIdentifier

    public init(
        style: Style = .plain,
        bgImage: String? = nil,
        id: String = "",
        attributes: [String: String] = [:],
        rawBody: String = "",
        styleIdentifier: MarkdownStyleIdentifier? = nil
    ) {
        self.bgImage = bgImage
        self.id = id
        self.rawBody = rawBody
        if case .custom(let name, let customAttrs) = style {
            let merged = customAttrs.isEmpty ? attributes : customAttrs
            self.attributes = merged
            self.style = .custom(name: name, attributes: merged)
            self.styleIdentifier = styleIdentifier ?? MarkdownStyleIdentifier(name)
        } else {
            self.style = style
            self.attributes = attributes
            self.styleIdentifier = styleIdentifier ?? MarkdownStyleIdentifier(style.rawValue)
        }
    }

    public static func == (lhs: MarkdownGroup, rhs: MarkdownGroup) -> Bool {
        guard lhs.style == rhs.style && lhs.bgImage == rhs.bgImage else { return false }
        if !lhs.id.isEmpty && !rhs.id.isEmpty && lhs.id != rhs.id { return false }
        if !lhs.attributes.isEmpty && !rhs.attributes.isEmpty && lhs.attributes != rhs.attributes { return false }
        if !lhs.rawBody.isEmpty && !rhs.rawBody.isEmpty && lhs.rawBody != rhs.rawBody { return false }
        return true
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(style)
        hasher.combine(bgImage)
        if !id.isEmpty { hasher.combine(id) }
    }

    public enum Layout: Equatable, Hashable, Sendable {
        case column
        case row
        case flow
        case grid
        case carousel
        case auto
        case skeleton
        case custom(String)

        public static func layout(for name: String?) -> Layout {
            guard let name else { return .column }
            switch name {
            case "column":
                return .column
            case "row":
                return .row
            case "flow":
                return .flow
            case "grid":
                return .grid
            case "carousel":
                return .carousel
            case "auto":
                return .auto
            case "skeleton":
                return .skeleton
            default:
                return .custom(name)
            }
        }
    }

    public enum Style: Equatable, Hashable, Sendable {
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
        case liveContent
        case skeleton
        case plain
        case spacer
        case tableview
        case chart
        case barChart
        case horizontalBarChart
        case lineChart
        case areaChart
        case pointChart
        case pieChart
        case progressChart
        case custom(name: String, attributes: [String: String])

        public static func custom(_ name: String, attributes: [String: String] = [:]) -> Style {
            .custom(name: name, attributes: attributes)
        }

        public var rawValue: String {
            switch self {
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
            case .liveContent: return "liveContent"
            case .skeleton: return "skeleton"
            case .plain: return "plain"
            case .spacer: return "spacer"
            case .tableview: return "tableview"
            case .chart: return "chart"
            case .barChart: return "barChart"
            case .horizontalBarChart: return "horizontalBarChart"
            case .lineChart: return "lineChart"
            case .areaChart: return "areaChart"
            case .pointChart: return "pointChart"
            case .pieChart: return "pieChart"
            case .progressChart: return "progressChart"
            case .custom(let name, _): return name
            }
        }

        public static func == (lhs: Style, rhs: Style) -> Bool {
            switch (lhs, rhs) {
            case (.card, .card), (.positiveCard, .positiveCard), (.negativeCard, .negativeCard),
                 (.neutralCard, .neutralCard), (.hero, .hero), (.carousel, .carousel),
                 (.grid, .grid), (.row, .row), (.column, .column), (.flow, .flow),
                 (.auto, .auto), (.liveContent, .liveContent), (.skeleton, .skeleton),
                 (.plain, .plain), (.spacer, .spacer),
                 (.tableview, .tableview), (.chart, .chart), (.barChart, .barChart),
                 (.chart, .barChart), (.barChart, .chart),
                 (.horizontalBarChart, .horizontalBarChart), (.lineChart, .lineChart),
                 (.areaChart, .areaChart), (.pointChart, .pointChart), (.pieChart, .pieChart),
                 (.progressChart, .progressChart):
                return true
            case (.custom(let lName, let lAttrs), .custom(let rName, let rAttrs)):
                guard lName.lowercased() == rName.lowercased() else { return false }
                return lAttrs == rAttrs
            default:
                return false
            }
        }

        public func hash(into hasher: inout Hasher) {
            switch self {
            case .custom(let name, let attrs):
                hasher.combine(name.lowercased())
                hasher.combine(attrs)
            case .chart, .barChart:
                hasher.combine("barChart")
            default:
                hasher.combine(rawValue)
            }
        }

        public var defaultLayout: Layout {
            switch self {
            case .carousel:
                return .carousel
            case .grid:
                return .grid
            case .row:
                return .row
            case .column:
                return .column
            case .flow:
                return .flow
            case .auto:
                return .auto
            case .skeleton:
                return .skeleton
            default:
                return .column
            }
        }

        /// Canonical registry of standard built-in archetype keyword mappings (including aliases).
        /// Serves as the single source of truth for both `style(for:)` resolution and parser archetype recognition.
        public static let archetypeKeywordMap: [String: Style] = [
            "card": .card,
            "positivecard": .positiveCard,
            "negativecard": .negativeCard,
            "neutralcard": .neutralCard,
            "hero": .hero,
            "carousel": .carousel,
            "grid": .grid,
            "row": .row,
            "column": .column,
            "flow": .flow,
            "auto": .auto,
            "livecontent": .liveContent,
            "live": .liveContent,
            "skeleton": .skeleton,
            "spacer": .spacer,
            "plain": .plain,
            "tableview": .tableview,
            "list": .tableview,
            "chart": .chart,
            "barchart": .barChart,
            "horizontalbarchart": .horizontalBarChart,
            "linechart": .lineChart,
            "areachart": .areaChart,
            "pointchart": .pointChart,
            "scatterchart": .pointChart,
            "piechart": .pieChart,
            "donutchart": .pieChart,
            "progresschart": .progressChart,
            "progress": .progressChart
        ]

        /// The canonical set of all recognized built-in archetype keywords, derived directly from `archetypeKeywordMap`.
        public static var knownArchetypes: Set<String> {
            Set(archetypeKeywordMap.keys)
        }

        /// Returns true if the token matches a known built-in style archetype or alias.
        public static func isKnownArchetype(_ token: String) -> Bool {
            archetypeKeywordMap[token.lowercased()] != nil
        }

        public static func style(for name: String?, attributes: [String: String] = [:]) -> Style {
            guard let name else { return .plain }
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { return .plain }

            if trimmed.contains(":") {
                return .custom(name: trimmed, attributes: attributes)
            }

            if let standard = archetypeKeywordMap[trimmed.lowercased()] {
                return standard
            }

            return .custom(name: trimmed, attributes: attributes)
        }

        public var isChart: Bool {
            switch self {
            case .chart, .barChart, .horizontalBarChart, .lineChart, .areaChart, .pointChart, .pieChart, .progressChart:
                return true
            default:
                return false
            }
        }

        public var chartType: MarkdownChartType {
            switch self {
            case .chart, .barChart:
                return .bar
            case .horizontalBarChart:
                return .horizontalBar
            case .lineChart:
                return .line
            case .areaChart:
                return .area
            case .pointChart:
                return .point
            case .pieChart:
                return .pie
            case .progressChart:
                return .progress
            default:
                return .bar
            }
        }
    }

    /// Controls the accessibility contrast scrim applied over a `bg-image:` background.
    public enum BgOverlay: Equatable, Hashable, Sendable {
        /// Semi-transparent black scrim (opacity 0.45). Forces content text to white for WCAG contrast.
        case dark
        /// Semi-transparent white scrim (opacity 0.55). Keeps content text at system primary color.
        case light
        /// No scrim. Author is responsible for ensuring text contrast.
        case none

        public static func overlay(for name: String) -> BgOverlay {
            switch name.lowercased() {
            case "dark":  return .dark
            case "light": return .light
            case "none":  return .none
            default:      return .dark
            }
        }
    }
}
