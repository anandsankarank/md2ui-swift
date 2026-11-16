//
//  MarkdownSegmentedModifier.swift
//  MarkdownUI
//
import SwiftUI

// MARK: - Configuration

public struct MarkdownSegmentedConfiguration: Sendable {
    public let options: [String]
    public let selection: Binding<String>
    public let style: MarkdownInput.InputStyle

    public init(options: [String], selection: Binding<String>, style: MarkdownInput.InputStyle = .default) {
        self.options = options
        self.selection = selection
        self.style = style
    }
}

// MARK: - Custom Renderer for Consuming Apps

public typealias MarkdownSegmentedCustomRenderer = @MainActor (MarkdownSegmentedConfiguration) -> AnyView

public struct MarkdownSegmentedCustomRendererKey: EnvironmentKey {
    public static let defaultValue: MarkdownSegmentedCustomRenderer? = nil
}

extension EnvironmentValues {
    public var markdownSegmentedCustomRenderer: MarkdownSegmentedCustomRenderer? {
        get { self[MarkdownSegmentedCustomRendererKey.self] }
        set { self[MarkdownSegmentedCustomRendererKey.self] = newValue }
    }
}

// MARK: - Presentation View (Style Layer)

@MainActor
public struct MarkdownSegmentedPresentationView: View {
    public let configuration: MarkdownSegmentedConfiguration

    @Environment(\.markdownSegmentedCustomRenderer) private var customRenderer
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette

    public init(configuration: MarkdownSegmentedConfiguration) {
        self.configuration = configuration
    }

    public var body: some View {
        if let customRenderer {
            customRenderer(configuration)
        } else {
            defaultPresentation
        }
    }

    @ViewBuilder
    private var defaultPresentation: some View {
        let styleName = configuration.style.rawValue.lowercased()
        switch styleName {
        case "chip", "chips", "pill", "pills", "capsule":
            chipPresentation
        case "menu", "dropdown", "pulldown":
            menuPresentation
        default:
            segmentedPresentation
        }
    }

    // An adaptive replacement for `.pickerStyle(.segmented)`: supports Dynamic Type scaling,
    // multi-line text wrapping within each segment, and automatically wraps segment items
    // into multiple lines/rows when container width is constrained or Dynamic Type is large.
    @ViewBuilder
    private var segmentedPresentation: some View {
        MarkdownSegmentedLayout(spacing: 3, verticalSpacing: 3) {
            ForEach(configuration.options, id: \.self) { option in
                let isSelected = configuration.selection.wrappedValue == option
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        configuration.selection.wrappedValue = option
                    }
                } label: {
                    Text(option)
                        .font((fontPalette.font(for: .subheadline) ?? .subheadline).weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.80)
                        .truncationMode(.tail)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isSelected ? colorPalette.color(for: .cardBackground) : Color.clear)
                                .shadow(color: isSelected ? Color.black.opacity(0.08) : Color.clear, radius: 2, y: 1)
                        )
                        .foregroundColor(isSelected ? colorPalette.color(for: .primary) : colorPalette.color(for: .secondary))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                .accessibilityAction(named: "Select \(option)") {
                    configuration.selection.wrappedValue = option
                }
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.12))
        )
    }

    @ViewBuilder
    private var chipPresentation: some View {
        MarkdownFlowLayout(spacing: 8) {
            ForEach(configuration.options, id: \.self) { option in
                let isSelected = configuration.selection.wrappedValue == option
                Button {
                    configuration.selection.wrappedValue = option
                } label: {
                    HStack(spacing: 5) {
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                        }
                        Text(option)
                            .font(fontPalette.font(for: .subheadline))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(isSelected ? colorPalette.color(for: .accent).opacity(0.18) : colorPalette.color(for: .cardBackground))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isSelected ? colorPalette.color(for: .accent) : Color.secondary.opacity(0.25),
                                lineWidth: isSelected ? 1.5 : 1
                            )
                    )
                    .foregroundColor(isSelected ? colorPalette.color(for: .accent) : colorPalette.color(for: .primary))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                .accessibilityAction(named: "Select \(option)") {
                    configuration.selection.wrappedValue = option
                }
            }
        }
    }

    @ViewBuilder
    private var menuPresentation: some View {
        let current = configuration.selection.wrappedValue.isEmpty ? (configuration.options.first ?? "") : configuration.selection.wrappedValue
        Menu {
            ForEach(configuration.options, id: \.self) { option in
                Button {
                    configuration.selection.wrappedValue = option
                } label: {
                    if configuration.selection.wrappedValue == option {
                        Label(option, systemImage: "checkmark")
                    } else {
                        Text(option)
                    }
                }
            }
        } label: {
            HStack {
                Text(current)
                    .font(fontPalette.font(for: .body))
                    .foregroundStyle(colorPalette.color(for: .primary))
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(colorPalette.color(for: .secondary))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(colorPalette.color(for: .cardBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
            )
        }
    }
}

// MARK: - Container Modifier (Label, Error, Notes Chrome)

@MainActor
public struct MarkdownSegmentedModifier<Notes: View>: ViewModifier {
    let config: SegmentedConfig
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

    public init(
        config: SegmentedConfig,
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) {
        self.config = config
        self.full = full
        self.style = style
        self.notes = notes()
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
            // Label
            if let label, !label.isEmpty {
                Text(label)
                    .font(fontPalette.font(for: .subheadline))
                    .foregroundStyle(colorPalette.color(for: .primary))
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Functional Content (Delegates presentation to Style Layer)
            content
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
}

extension View {
    public func markdownSegmentedStyle<Notes: View>(
        config: SegmentedConfig,
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) -> some View {
        self.modifier(
            MarkdownSegmentedModifier(
                config: config,
                full: full,
                style: style,
                notes: notes
            )
        )
    }

    /// Allows consuming applications to completely customize how segmented/option inputs render across the document.
    public func markdownSegmentedCustomStyle(
        @ViewBuilder renderer: @escaping @MainActor (MarkdownSegmentedConfiguration) -> some View
    ) -> some View {
        self.environment(\.markdownSegmentedCustomRenderer) { config in
            AnyView(renderer(config))
        }
    }
}

// MARK: - Adaptive Multi-Row Segmented Layout

/// A Layout that lays out segmented options horizontally with equal distribution when space permits,
/// and automatically wraps options across multiple justified rows when container width is constrained
/// or when Dynamic Type font scaling increases label sizes.
struct MarkdownSegmentedLayout: Layout {
    var spacing: CGFloat = 3
    var verticalSpacing: CGFloat = 3

    struct RowInfo {
        var subviews: [LayoutSubviews.Element]
        var rowHeight: CGFloat
    }

    private func computeRows(in containerWidth: CGFloat, subviews: Subviews) -> [RowInfo] {
        guard !subviews.isEmpty else { return [] }
        guard containerWidth.isFinite && containerWidth > 0 else {
            let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 32
            return [RowInfo(subviews: Array(subviews), rowHeight: max(32, height))]
        }

        let idealSizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: nil)) }
        let totalSpacing = CGFloat(subviews.count - 1) * spacing
        let totalNaturalWidth = idealSizes.map(\.width).reduce(0, +) + totalSpacing

        // If all subviews fit on a single row, distribute across one row
        if totalNaturalWidth <= containerWidth {
            let shareWidth = max(0, (containerWidth - totalSpacing) / CGFloat(subviews.count))
            let maxHeight = subviews.map { $0.sizeThatFits(ProposedViewSize(width: shareWidth, height: nil)).height }.max() ?? 32
            return [RowInfo(subviews: Array(subviews), rowHeight: max(32, maxHeight))]
        }

        // Otherwise, wrap into multiple justified rows
        var rows: [RowInfo] = []
        var currentRowSubviews: [LayoutSubviews.Element] = []
        var currentRowWidth: CGFloat = 0

        for (index, subview) in subviews.enumerated() {
            let idealSize = idealSizes[index]
            let itemSpacing = currentRowSubviews.isEmpty ? 0 : spacing

            if !currentRowSubviews.isEmpty && (currentRowWidth + itemSpacing + idealSize.width > containerWidth) {
                let count = currentRowSubviews.count
                let shareWidth = max(0, (containerWidth - CGFloat(count - 1) * spacing) / CGFloat(count))
                let rowHeight = currentRowSubviews.map { $0.sizeThatFits(ProposedViewSize(width: shareWidth, height: nil)).height }.max() ?? 32
                rows.append(RowInfo(subviews: currentRowSubviews, rowHeight: max(32, rowHeight)))

                currentRowSubviews = [subview]
                currentRowWidth = idealSize.width
            } else {
                currentRowSubviews.append(subview)
                currentRowWidth += itemSpacing + idealSize.width
            }
        }

        if !currentRowSubviews.isEmpty {
            let count = currentRowSubviews.count
            let shareWidth = max(0, (containerWidth - CGFloat(count - 1) * spacing) / CGFloat(count))
            let rowHeight = currentRowSubviews.map { $0.sizeThatFits(ProposedViewSize(width: shareWidth, height: nil)).height }.max() ?? 32
            rows.append(RowInfo(subviews: currentRowSubviews, rowHeight: max(32, rowHeight)))
        }

        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let naturalWidth = subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: nil)).width }.reduce(0, +) + CGFloat(subviews.count - 1) * spacing
        let containerWidth: CGFloat
        if let proposedWidth = proposal.width, proposedWidth.isFinite, proposedWidth > 0 {
            containerWidth = proposedWidth
        } else {
            containerWidth = naturalWidth
        }
        let rows = computeRows(in: containerWidth, subviews: subviews)
        let totalHeight = rows.map(\.rowHeight).reduce(0, +) + CGFloat(max(0, rows.count - 1)) * verticalSpacing
        return CGSize(width: containerWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let containerWidth = bounds.width
        let rows = computeRows(in: containerWidth, subviews: subviews)

        var curY = bounds.minY

        for row in rows {
            let countInRow = row.subviews.count
            let totalSpacing = CGFloat(countInRow - 1) * spacing
            let itemWidth = max(0, (containerWidth - totalSpacing) / CGFloat(countInRow))

            var curX = bounds.minX
            for subview in row.subviews {
                let itemSize = CGSize(width: itemWidth, height: row.rowHeight)
                subview.place(
                    at: CGPoint(x: curX, y: curY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(itemSize)
                )
                curX += itemWidth + spacing
            }

            curY += row.rowHeight + verticalSpacing
        }
    }
}
