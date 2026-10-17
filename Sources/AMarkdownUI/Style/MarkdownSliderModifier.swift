//
//  MarkdownSliderModifier.swift
//  MarkdownUI
//
import SwiftUI

@MainActor
public struct MarkdownSliderModifier<Notes: View>: ViewModifier {
    let config: SliderConfig
    let full: Bool
    private let notes: Notes

    // Read the existing environment variable
    @Environment(\.markdownValue) private var rawValue
    @Environment(\.markdownInputError) private var error
    @Environment(\.markdownInputLabel) private var label
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownSizePalette) private var sizePalette
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownMaxInputWidth) private var maxInputWidth

    public init(
        config: SliderConfig,
        full: Bool = false,
        @ViewBuilder notes: () -> Notes
    ) {
        self.config = config
        self.full = full
        self.notes = notes()
    }

    private var numericValue: Double {
        if let parsed = rawValue?.wrappedValue.doubleValue {
            return parsed
        }
        return config.min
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

    private var sliderTintColor: Color {
        let range = config.max - config.min
        guard range > 0 else { return .accentColor }
        let fraction = Swift.max(0.0, Swift.min(1.0, (numericValue - config.min) / range))

        switch fraction {
        case ..<0.25:
            return .blue
        case 0.25..<0.6:
            return .teal
        case 0.6..<0.8:
            return .orange
        default:
            return .red
        }
    }

    public func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // Label
            if let label {
                Text(label)
                    .font(fontPalette.font(for: .subheadline))
                    .foregroundStyle(colorPalette.color(for: .primary))
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Slider Container
            VStack(spacing: 8) {
                content
                    .tint(sliderTintColor)
                    .animation(.easeInOut(duration: 0.15), value: numericValue)

                if let labels = config.labels, !labels.isEmpty {
                    sliderLabels(labels)
                }
            }
            .markdownPadding(.horizontal, sizePalette.size(for: .defaultHorizontalPadding))
            .markdownPadding(.vertical, sizePalette.size(for: .defaultVerticalPadding))
            .frame(maxWidth: resolvedMaxWidth ?? (full ? .infinity : nil))

            // Error
            if let error {
                Text(error)
                    .font(fontPalette.font(for: .caption))
                    .foregroundColor(colorPalette.color(for: .red))
            }

            // Notes
            notes
                .font(fontPalette.font(for: .caption))
                .foregroundColor(colorPalette.color(for: .secondary))
                .lineSpacing(2)
                .padding(.top, 2)
        }
        .frame(maxWidth: resolvedMaxWidth, alignment: .leading)
        .animation(.easeInOut(duration: 0.15), value: hasError)
    }

    @ViewBuilder
    private func sliderLabels(_ labels: [SliderLabel]) -> some View {
        let range = config.max - config.min
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                ForEach(Array(labels.enumerated()), id: \.offset) { idx, sliderLabel in
                    let fraction: Double = {
                        if let pos = sliderLabel.position, range > 0 {
                            return (pos - config.min) / range
                        }
                        let total = labels.count
                        return total > 1 ? Double(idx) / Double(total - 1) : 0
                    }()

                    Text(sliderLabel.text)
                        .font(fontPalette.font(for: .caption2))
                        .foregroundStyle(colorPalette.color(for: .secondary))
                        .fixedSize()
                        .position(
                            x: clampedPosition(fraction: fraction, width: geo.size.width),
                            y: geo.size.height / 2
                        )
                }
            }
        }
        .frame(height: 16)
    }

    private func clampedPosition(fraction: Double, width: CGFloat) -> CGFloat {
        let trackInset: CGFloat = 12
        return trackInset + (CGFloat(fraction) * (width - (trackInset * 2)))
    }
}


extension View {
    public func markdownSliderStyle<Notes: View>(
        config: SliderConfig,
        full: Bool = false,
        @ViewBuilder notes: () -> Notes
    ) -> some View {
        self.modifier(
            MarkdownSliderModifier(
                config: config,
                full: full,
                notes: notes
            )
        )
    }
}

