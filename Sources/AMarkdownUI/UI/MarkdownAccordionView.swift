//
//  MarkdownAccordionView.swift
//  MarkdownUI
//
import SwiftUI

struct MarkdownAccordionView: View {
    let id: String
    let item: MarkdownAccordion

    @State private var isOpen: Bool
    @Environment(\.markdownBlockStyle) private var blockStyle
    @Environment(\.markdownTelemetricEventHandler) private var telemetricHandler
    @AccessibilityFocusState private var isExpandedFocused: Bool

    init(id: String, item: MarkdownAccordion) {
        self.id = id
        self.item = item
        self._isOpen = State(initialValue: item.initiallyOpen)
    }

    var body: some View {
        let defaultBlocks: [ParsedBlockType] = item.defaultView.isEmpty
            ? [.paragraph(text: AttributedString(item.id.isEmpty ? "Details" : item.id))]
            : item.defaultView
        let config = MarkdownBlockConfiguration(
            content: AnyView(
                MarkdownBlockView(block: defaultBlocks)
            ),
            type: .accordion(style: item.style),
            children: AnyView(
                    MarkdownBlockView(block: item.expandedView)
                        .accessibilityFocused($isExpandedFocused)
                )
        )
        blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
            .onChange(of: isOpen) { _ in
                handleIsOpenChange()
            }
            .markdownAccordionState($isOpen)
    }

    func handleIsOpenChange(handler: (@MainActor (MarkdownTelemetricEvent) -> Void)? = nil) {
        let activeHandler = handler ?? telemetricHandler
        activeHandler?(.accordionToggled(id: id, itemId: item.id, isExpanded: !isOpen))
        if isOpen {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                isExpandedFocused = true
            }
        }
    }
}

// MARK: - Accordion Environment Values
private struct MarkdownAccordionExpandedKey: EnvironmentKey {
    static let defaultValue: Binding<Bool> = .constant(false)
}

extension EnvironmentValues {
    public var markdownIsAccordionExpanded: Binding<Bool> {
        get { self[MarkdownAccordionExpandedKey.self] }
        set { self[MarkdownAccordionExpandedKey.self] = newValue }
    }

    @available(*, deprecated, renamed: "markdownIsAccordionExpanded")
    public var isMarkdownAccordionExpanded: Binding<Bool> {
        get { self.markdownIsAccordionExpanded }
        set { self.markdownIsAccordionExpanded = newValue }
    }
}

extension View {

    // Optional helper to make injecting the state look cleaner
    func markdownAccordionState(_ isExpanded: Binding<Bool>) -> some View {
        self.environment(\.markdownIsAccordionExpanded, isExpanded)
    }

    func markdownAccordion<ExpandedContent: View>(
        style: MarkdownAccordion.Style,
        @ViewBuilder content: () -> ExpandedContent
    ) -> some View {
        self.modifier(
            MarkdownAccordionStyle(
                style: style,
                expandedContent: content(),
            )
        )
    }
}
