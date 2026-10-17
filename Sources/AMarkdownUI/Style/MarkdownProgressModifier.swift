//
//  MarkdownProgressModifier.swift
//  MarkdownUI
//
import SwiftUI

@MainActor
public struct MarkdownProgressModifier<Notes: View>: ViewModifier {
    let config: ProgressConfig
    let full: Bool
    let style: MarkdownInput.InputStyle
    private let notes: Notes

    @Environment(\.markdownInputError) private var error
    @Environment(\.markdownInputLabel) private var label
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownSizePalette) private var sizePalette
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownMaxInputWidth) private var maxInputWidth
    @Environment(\.markdownValueById) private var values

    public init(
        config: ProgressConfig,
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) {
        self.config = config
        self.full = full
        self.style = style
        self.notes = notes()
    }

    private var resolvedValue: Double {
        if let expr = config.valueExpr, !expr.isEmpty {
            return resolveDouble(expr, fallback: config.value)
        }
        return config.value
    }

    private var resolvedTotal: Double {
        let totalVal: Double
        if let expr = config.totalExpr, !expr.isEmpty {
            totalVal = resolveDouble(expr, fallback: config.total)
        } else {
            totalVal = config.total
        }
        return totalVal > 0 ? totalVal : 100.0
    }

    private func resolveDouble(_ raw: String, fallback: Double) -> Double {
        let clean = raw.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "{{", with: "")
            .replacingOccurrences(of: "}}", with: "")
            .trimmingCharacters(in: .whitespaces)
        if let d = MarkdownArithmeticEvaluator.evaluate(clean, state: values.wrappedValue) {
            return d
        }
        if let variable = values.wrappedValue[clean] ?? values.wrappedValue.first(where: { $0.key.caseInsensitiveCompare(clean) == .orderedSame })?.value,
           let d = variable.doubleValue {
            return d
        }
        return Double(clean) ?? fallback
    }

    private var fraction: Double {
        let total = resolvedTotal
        guard total > 0 else { return 0.0 }
        return Swift.max(0.0, Swift.min(1.0, resolvedValue / total))
    }

    private var readoutText: String {
        let pct = Int(round(fraction * 100))
        if let unit = config.unit, !unit.isEmpty {
            if unit == "%" {
                return "\(pct)%"
            }
            let valStr = resolvedValue.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(resolvedValue))" : String(format: "%.1f", resolvedValue)
            let totStr = resolvedTotal.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(resolvedTotal))" : String(format: "%.1f", resolvedTotal)
            return "\(valStr) / \(totStr) \(unit)"
        }
        return "\(pct)%"
    }

    private var trackTintColor: Color {
        let name = style.rawValue.lowercased()
        switch name {
        case "positive", "success", "green":
            return .green
        case "negative", "danger", "error", "red":
            return .red
        case "warning", "orange":
            return .orange
        case "info", "blue":
            return .blue
        default:
            return .accentColor
        }
    }

    private var hasError: Bool {
        error != nil
    }

    private var resolvedMaxWidth: CGFloat? {
        if full { return .infinity }
        switch layoutContext {
        case .vertical, .auto:
            guard let limit = maxInputWidth, !limit.isInfinite, limit > 0 else { return nil }
            return limit
        case .horizontal, .grid, .flex, .carousel:
            return nil
        }
    }

    public func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header Row: Label & Readout
            HStack(alignment: .firstTextBaseline) {
                if let label, !label.isEmpty {
                    Text(label)
                        .font(fontPalette.font(for: .subheadline))
                        .foregroundStyle(colorPalette.color(for: .primary))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                }
                Spacer(minLength: 8)
                Text(readoutText)
                    .font(fontPalette.font(for: .caption))
                    .foregroundStyle(colorPalette.color(for: .secondary))
                    .monospacedDigit()
                    .lineLimit(1)
            }

            // Custom Styled Capsule Track (Visual Decoration)
            GeometryReader { proxy in
                let trackWidth = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.18))
                        .frame(height: 8)

                    Capsule()
                        .fill(trackTintColor)
                        .frame(width: max(0, trackWidth * CGFloat(fraction)), height: 8)
                        .animation(.easeInOut(duration: 0.25), value: fraction)
                }
            }
            .frame(height: 8)

            // Error
            if let error {
                Text(error)
                    .font(fontPalette.font(for: .caption))
                    .foregroundColor(colorPalette.color(for: .red))
            }

            // Helper Notes (e.g. "72 GB of 100 GB used")
            notes
                .font(fontPalette.font(for: .caption))
                .foregroundColor(colorPalette.color(for: .secondary))
                .lineSpacing(2)
                .padding(.top, 2)
        }
        .frame(maxWidth: resolvedMaxWidth, alignment: .leading)
        .animation(.easeInOut(duration: 0.15), value: hasError)
    }
}

extension View {
    public func markdownProgressStyle<Notes: View>(
        config: ProgressConfig,
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) -> some View {
        self.modifier(
            MarkdownProgressModifier(
                config: config,
                full: full,
                style: style,
                notes: notes
            )
        )
    }
}
