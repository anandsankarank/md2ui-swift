//
//  MarkdownAccordionStyle.swift
//  MarkdownUI
//
import SwiftUI

struct MarkdownAccordionStyle<ExpandedContent: View>: ViewModifier {

    @Environment(\.markdownIsAccordionExpanded) private var isExpanded
    @Environment(\.markdownSizePalette) private var sizePalette

    let style: MarkdownAccordion.Style
    let expandedContent: ExpandedContent

    var isOpen: Bool { isExpanded.wrappedValue }

    func body(content: Content) -> some View {
        switch style {
        case .showMore:
            showMoreStyle(content: content)
        default :
            chevronStyle(content: content)
        }
    }


    @ViewBuilder
    func showMoreStyle(content: Content) -> some View {
        VStack(alignment: .leading, spacing: sizePalette.size(for: .defaultVerticalSpacing)) {
            content
            if isOpen {
                expandedContentView()
            }
            Button {
                isExpanded.wrappedValue.toggle()
            } label: {
                HStack(spacing: 4) {
                    Spacer()
                    Text(isOpen ? "Show less" : "Show more")
                        .font(.subheadline.weight(.medium))
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                    Spacer()
                }
                .foregroundStyle(.tint)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen ? "expanded" : "collapsed")
            .accessibilityHint(isOpen ? "Double tap to collapse" : "Double tap to expand")
        }
    }

    @ViewBuilder
    func chevronStyle(content: Content) -> some View {
        VStack(alignment: .leading, spacing: sizePalette.size(for: .defaultVerticalSpacing)) {
            Button { isExpanded.wrappedValue.toggle() } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: sizePalette.size(for: .defaultVerticalSpacing)) {
                        content
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .animation(.easeInOut(duration: 0.2), value: isOpen)
                        .padding(.trailing, 16)
                        .accessibilityHidden(true)

                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen ? "expanded" : "collapsed")
            .accessibilityHint(isOpen ? "Double tap to collapse" : "Double tap to expand")

            if isOpen {
                expandedContentView()
            }
        }
    }

    @ViewBuilder
    func expandedContentView() -> some View {
        expandedContent
            .padding(.bottom, 12)
            .transition(.opacity.combined(with: .move(edge: .top)))
    }
}
