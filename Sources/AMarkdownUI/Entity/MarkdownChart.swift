//
//  MarkdownChart.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import Foundation
import SwiftUI

public enum MarkdownChartType: String, Sendable, Equatable, Hashable {
    case bar
    case horizontalBar
    case line
    case area
    case point
    case pie
    case progress
}

public enum MarkdownChartColorMode: String, Sendable, Equatable, Hashable {
    case standard
    case sameColor
    case monochrome
}

public struct MarkdownChartPoint: Identifiable, Sendable, Equatable, Hashable {
    public let id: String
    public let x: String
    public let y: Double
    public let total: Double

    public init(id: String = "", x: String, y: Double, total: Double = 100.0) {
        self.id = id.isEmpty ? "point-\(x)-\(y)-\(total)" : id
        self.x = x
        self.y = y
        self.total = total
    }
}

public struct MarkdownChartSeries: Identifiable, Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let points: [MarkdownChartPoint]

    public init(id: String = "", name: String, points: [MarkdownChartPoint]) {
        self.id = id.isEmpty ? "series-\(name)" : id
        self.name = name
        self.points = points
    }
}

public struct MarkdownChartData: Identifiable, Sendable, Equatable, Hashable {
    public let id: String
    public let type: MarkdownChartType
    public let colorMode: MarkdownChartColorMode
    public let xLabel: String
    public let series: [MarkdownChartSeries]
    public let rawHeaders: [AttributedString]
    public let rawRows: [[AttributedString]]
    public let rawAlignments: [TextAlignment]
    public let selectionVariable: String?
    public let triggers: [String]
    public let isInteractive: Bool

    public init(
        id: String = "",
        type: MarkdownChartType = .bar,
        colorMode: MarkdownChartColorMode = .standard,
        xLabel: String = "",
        series: [MarkdownChartSeries] = [],
        rawHeaders: [AttributedString] = [],
        rawRows: [[AttributedString]] = [],
        rawAlignments: [TextAlignment] = [],
        selectionVariable: String? = nil,
        triggers: [String] = [],
        isInteractive: Bool = false
    ) {
        self.id = id.isEmpty ? "chart-\(type.rawValue)-\(xLabel)" : id
        self.type = type
        self.colorMode = colorMode
        self.xLabel = xLabel
        self.series = series
        self.rawHeaders = rawHeaders
        self.rawRows = rawRows
        self.rawAlignments = rawAlignments
        self.selectionVariable = selectionVariable
        self.triggers = triggers
        self.isInteractive = isInteractive || selectionVariable != nil || !triggers.isEmpty
    }

    /// Color mapping generator adapting to the active MarkdownColorPalette and colorMode.
    @MainActor
    public func seriesColors(palette: MarkdownColorPalette) -> [Color] {
        let accent = palette.color(for: .accent)
        switch colorMode {
        case .sameColor:
            return (0..<max(1, series.count)).map { _ in accent }

        case .monochrome:
            guard series.count > 1 else { return [accent] }
            let minOpacity = 0.4
            let step = (1.0 - minOpacity) / Double(series.count - 1)
            return (0..<series.count).map { idx in
                accent.opacity(minOpacity + Double(idx) * step)
            }

        case .standard:
            // Slot 0 is always `accent`. Slots 1+ default to this fixed fallback ramp, but a
            // host can override any individual slot by naming it "series1", "series2", … in its
            // `.markdownColorPalette` — without that, multi-series `.standard` charts would only
            // ever be host-recolorable in their first series, with every other series stuck on
            // these literals regardless of what palette the host supplies.
            let fallback: [Color] = [
                accent,
                Color.purple,
                Color.teal,
                Color.orange,
                Color.green,
                Color.pink,
                Color.indigo,
                Color.cyan
            ]
            return series.indices.map { idx in
                guard idx > 0 else { return accent }
                return palette.colors["series\(idx)"] ?? fallback[idx % fallback.count]
            }
        }
    }

    /// Color mapping generator for categorical pie/donut slices adapting to colorMode.
    @MainActor
    public func sliceColors(palette: MarkdownColorPalette) -> [Color] {
        let sliceCount = series.first?.points.count ?? 1
        let accent = palette.color(for: .accent)
        switch colorMode {
        case .sameColor:
            return (0..<max(1, sliceCount)).map { _ in accent }

        case .monochrome:
            guard sliceCount > 1 else { return [accent] }
            let minOpacity = 0.3
            let step = (1.0 - minOpacity) / Double(sliceCount - 1)
            return (0..<sliceCount).map { idx in
                accent.opacity(minOpacity + Double(idx) * step)
            }

        case .standard:
            // See the matching comment in `seriesColors` — slots 1+ are host-overridable via
            // "series1", "series2", … in the palette, falling back to this fixed ramp otherwise.
            let fallback: [Color] = [
                accent,
                Color.purple,
                Color.teal,
                Color.orange,
                Color.green,
                Color.pink,
                Color.indigo,
                Color.cyan
            ]
            return (0..<max(1, sliceCount)).map { idx in
                guard idx > 0 else { return accent }
                return palette.colors["series\(idx)"] ?? fallback[idx % fallback.count]
            }
        }
    }
}

// MARK: - Table-to-Chart Parser Utility

public enum MarkdownChartParser {
    /// Cleans and extracts a numeric value from string content, supporting:
    /// - Currency symbols: "$45,000", "€120.50", "£99"
    /// - Percentages: "45%", "12.5%"
    /// - Thousand separators: "1,200,000"
    /// - Multipliers: "1.2k" (1,200), "3.5M" (3,500,000), "10B"
    /// - Negative signs: "-18.4", "(50)"
    public static func cleanNumber(_ text: String) -> Double? {
        var str = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !str.isEmpty else { return nil }

        var isNegative = false
        if str.hasPrefix("(") && str.hasSuffix(")") {
            isNegative = true
            str = String(str.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
        } else if str.hasPrefix("-") {
            isNegative = true
            str = String(str.dropFirst()).trimmingCharacters(in: .whitespaces)
        } else if str.hasPrefix("+") {
            str = String(str.dropFirst()).trimmingCharacters(in: .whitespaces)
        }

        // Multipliers check
        var multiplier: Double = 1.0
        let lower = str.lowercased()
        if lower.hasSuffix("k") {
            multiplier = 1_000.0
            str = String(str.dropLast()).trimmingCharacters(in: .whitespaces)
        } else if lower.hasSuffix("m") {
            multiplier = 1_000_000.0
            str = String(str.dropLast()).trimmingCharacters(in: .whitespaces)
        } else if lower.hasSuffix("b") {
            multiplier = 1_000_000_000.0
            str = String(str.dropLast()).trimmingCharacters(in: .whitespaces)
        }

        // Remove currency symbols, commas, percent signs, and spaces
        let allowed = CharacterSet(charactersIn: "0123456789.")
        let filtered = str.unicodeScalars.filter { allowed.contains($0) }
        guard !filtered.isEmpty, let val = Double(String(String.UnicodeScalarView(filtered))) else {
            return nil
        }

        let result = val * multiplier
        return isNegative ? -result : result
    }

    /// Converts tabular headers and rows into structured `MarkdownChartData`.
    /// Column 0 is treated as the X-axis category dimension.
    /// Columns 1 through N are evaluated; any column containing numeric values is extracted as a series.
    public static func buildChartData(
        type: MarkdownChartType,
        colorMode: MarkdownChartColorMode = .standard,
        headers: [AttributedString],
        rows: [[AttributedString]],
        alignments: [TextAlignment],
        selectionVariable: String? = nil,
        triggers: [String] = [],
        isInteractive: Bool = false
    ) -> MarkdownChartData? {
        guard !headers.isEmpty, !rows.isEmpty else { return nil }

        let headerStrings = headers.map { String($0.characters).trimmingCharacters(in: .whitespaces) }
        let xLabel = headerStrings.first ?? "Category"

        var seriesList: [MarkdownChartSeries] = []

        if type == .progress {
            var points: [MarkdownChartPoint] = []
            let seriesName = headerStrings.indices.contains(1) ? headerStrings[1] : "Progress"
            for row in rows {
                guard row.count >= 2 else { continue }
                let xVal = row.indices.contains(0) ? String(row[0].characters).trimmingCharacters(in: .whitespaces) : ""
                let currentStr = String(row[1].characters).trimmingCharacters(in: .whitespaces)
                var currentVal = cleanNumber(currentStr) ?? 0.0

                var totalVal = 100.0
                if row.count >= 3 {
                    let totalStr = String(row[2].characters).trimmingCharacters(in: .whitespaces)
                    if let parsedTotal = cleanNumber(totalStr), parsedTotal > 0 {
                        totalVal = parsedTotal
                    }
                } else if currentVal > 0 && currentVal <= 1.0 && currentStr.hasPrefix("0.") {
                    currentVal *= 100.0
                }
                points.append(MarkdownChartPoint(x: xVal, y: currentVal, total: totalVal))
            }
            if !points.isEmpty {
                seriesList.append(MarkdownChartSeries(name: seriesName, points: points))
            }
        } else {
            // Inspect columns 1 ..< headers.count
            for colIdx in 1..<headers.count {
                let seriesName = headerStrings[colIdx]
                var points: [MarkdownChartPoint] = []
                var hasValidNumber = false

                for row in rows {
                    guard colIdx < row.count else { continue }
                    let xVal = row.indices.contains(0) ? String(row[0].characters).trimmingCharacters(in: .whitespaces) : ""
                    let cellStr = String(row[colIdx].characters).trimmingCharacters(in: .whitespaces)

                    if let num = cleanNumber(cellStr) {
                        points.append(MarkdownChartPoint(x: xVal, y: num))
                        hasValidNumber = true
                    } else {
                        points.append(MarkdownChartPoint(x: xVal, y: 0.0))
                    }
                }

                if hasValidNumber {
                    seriesList.append(MarkdownChartSeries(name: seriesName, points: points))
                }
            }
        }

        guard !seriesList.isEmpty else { return nil }

        return MarkdownChartData(
            type: type,
            colorMode: colorMode,
            xLabel: xLabel,
            series: seriesList,
            rawHeaders: headers,
            rawRows: rows,
            rawAlignments: alignments,
            selectionVariable: selectionVariable,
            triggers: triggers,
            isInteractive: isInteractive
        )
    }
}
