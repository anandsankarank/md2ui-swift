//
//  AccordionAccumulatorHandler.swift
//  MarkdownUI
//

// Handles ^^^ accordion elements — two content zones:
//   accordionItemDefault  → always-visible trigger row
//   accordionItemExpanded → revealed on tap
//
// Each accordion tag wraps exactly one item (single-element, two-zone model).
// Uses class (reference type) so mutable state persists across SAX callbacks
// without needing the protocol methods to take inout self.
final class AccordionAccumulatorHandler: MarkdownAccumulatorHandler {
    private struct PendingItem {
        let id: String
        let initiallyOpen: Bool
        let style: MarkdownAccordion.Style
        var defaultBlocks: [ParsedBlockType] = []
    }

    private var pendingItems: [PendingItem] = []
    // LIFO stack — bridges the gap between accordionItemExpanded end and accordion end.
    // A stack handles accordions nested inside groups inside other accordions correctly.
    private var completedItems: [MarkdownAccordion] = []

    func canHandle(_ tag: MarkdownTag) -> Bool {
        switch tag {
        case .accordion, .accordionItemDefault, .accordionItemExpanded:
            return true
        default:
            return false
        }
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .accordion:
            break
        case .accordionItemDefault(let id, let initiallyOpen, let style):
            pendingItems.append(PendingItem(id: id, initiallyOpen: initiallyOpen, style: style))
            context.blockStack.append([])
        case .accordionItemExpanded:
            context.blockStack.append([])
        default: break
        }
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .accordionItemDefault:
            let blocks = context.blockStack.count > 1 ? context.blockStack.removeLast() : []
            if !pendingItems.isEmpty {
                pendingItems[pendingItems.count - 1].defaultBlocks = blocks
            }

        case .accordionItemExpanded(let id):
            let expandedBlocks = context.blockStack.count > 1 ? context.blockStack.removeLast() : []
            guard !pendingItems.isEmpty else { return }
            let pending = pendingItems.removeLast()
            let item = MarkdownAccordion(
                id: id,
                initiallyOpen: pending.initiallyOpen,
                style: pending.style,
                defaultView: pending.defaultBlocks,
                expandedView: expandedBlocks
            )
            completedItems.append(item)

        case .accordion(let id):
            let item = completedItems.isEmpty
                ? MarkdownAccordion(id: id, initiallyOpen: false, style: .chevron, defaultView: [], expandedView: [])
                : completedItems.removeLast()
            context.pushBlock(.accordion(id: id, item: item))

        default: break
        }
    }
}
