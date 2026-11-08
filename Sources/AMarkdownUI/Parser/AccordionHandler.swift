//
//  AccordionHandler.swift
//  MarkdownUI
//
import Foundation

private enum ItemPhase {
    case properties  // initial phase: collects key:value lines until --- or first content line
    case defaultView
    case expandedView
}

private struct ActiveItem {
    let id: String
    let initiallyOpen: Bool
    var phase: ItemPhase
    var style: MarkdownAccordion.Style
}

// Line handler for ^^^ accordion fences (single-element, two-zone syntax).
//
// ^^^ item-id [open]  — opens a new accordion element
//   [style: chevron]  — optional property block (key: value lines)
//   ---               — ends property block, starts default view content
//   [default view]    — always visible trigger row
//   vvv               — separator: opens expanded view
//   [expanded view]   — revealed on tap
// ^^^                 — closes the accordion element
//
// The property block and --- are optional. If the first line after ^^^
// is not a recognised property, it is treated as default view content.
// Append " open" to the item id to pre-expand it.
// Opening a new ^^^ while one is already open implicitly closes the previous one.
final class AccordionHandler: MarkdownLineHandler, MarkdownFinalizableHandler, MarkdownResettableHandler {
    unowned let parser: any MarkdownParserContext
    private var currentItem: ActiveItem? = nil

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() {
        currentItem = nil
    }

    func finalize() {
        guard let item = currentItem else { return }
        let accordionId = item.id
        closeCurrentItem()
        parser.emitEnd(.accordion(id: accordionId))
    }

    func handle(line: String, trimmed: String) -> Bool {
        if trimmed == "^^^" {
            if let item = currentItem {
                let accordionId = item.id
                closeCurrentItem()
                parser.emitEnd(.accordion(id: accordionId))
                return true
            } else {
                return handleOpen(label: "Details")
            }
        }

        if trimmed.hasPrefix("^^^"), trimmed.count > 3 {
            let label = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            guard !label.isEmpty else { return false }
            return handleOpen(label: label)
        }

        if currentItem != nil { return handleInFence(trimmed: trimmed) }
        return false
    }

    private func handleOpen(label: String) -> Bool {
        let (itemId, initiallyOpen) = parseItemLabel(label)

        if let item = currentItem {
            let prevId = item.id
            closeCurrentItem()
            parser.emitEnd(.accordion(id: prevId))
        }

        parser.closeImplicitBlocks()
        parser.emitStart(.accordion(id: itemId))
        currentItem = ActiveItem(id: itemId, initiallyOpen: initiallyOpen, phase: .properties, style: .chevron)
        return true
    }

    private func handleInFence(trimmed: String) -> Bool {
        guard var item = currentItem else { return false }

        switch item.phase {
        case .properties:
            if trimmed == "---" {
                // --- ends the property block and starts the default view zone
                emitDefaultViewStart(for: item)
                item.phase = .defaultView
                currentItem = item
                return true
            }
            if trimmed == "vvv" {
                // vvv skips straight to expanded (no default-view content)
                emitDefaultViewStart(for: item)
                parser.emitEnd(.accordionItemDefault(id: item.id, initiallyOpen: item.initiallyOpen, style: item.style))
                parser.emitStart(.accordionItemExpanded(id: item.id))
                item.phase = .expandedView
                currentItem = item
                return true
            }
            if let parsed = parseStyleProperty(trimmed) {
                item.style = parsed
                currentItem = item
                return true
            }
            // Unrecognised line → treat as start of default view content (backwards compatible)
            emitDefaultViewStart(for: item)
            item.phase = .defaultView
            currentItem = item
            return false  // let other handlers parse this line as content

        case .defaultView:
            // vvv is the accordion-specific zone separator (default → expanded).
            // --- is left untouched so DividerHandler can render it normally inside either zone.
            if trimmed == "vvv" {
                parser.closeImplicitBlocks()
                parser.emitEnd(.accordionItemDefault(id: item.id, initiallyOpen: item.initiallyOpen, style: item.style))
                parser.emitStart(.accordionItemExpanded(id: item.id))
                item.phase = .expandedView
                currentItem = item
                return true
            }
            return false

        case .expandedView:
            return false
        }
    }

    private func emitDefaultViewStart(for item: ActiveItem) {
        parser.closeImplicitBlocks()
        parser.emitStart(.accordionItemDefault(id: item.id, initiallyOpen: item.initiallyOpen, style: item.style))
    }

    private func parseStyleProperty(_ trimmed: String) -> MarkdownAccordion.Style? {
        guard trimmed.hasPrefix("style:") else { return nil }
        let value = trimmed.dropFirst("style:".count).trimmingCharacters(in: .whitespaces)
        return MarkdownAccordion.Style.markdownAccorditionStyle(from: value)
    }

    private func closeCurrentItem() {
        guard let item = currentItem else { return }
        currentItem = nil

        switch item.phase {
        case .properties:
            emitDefaultViewStart(for: item)
            parser.emitEnd(.accordionItemDefault(id: item.id, initiallyOpen: item.initiallyOpen, style: item.style))
            parser.emitStart(.accordionItemExpanded(id: item.id))
            parser.emitEnd(.accordionItemExpanded(id: item.id))
        case .defaultView:
            parser.closeImplicitBlocks()
            parser.emitEnd(.accordionItemDefault(id: item.id, initiallyOpen: item.initiallyOpen, style: item.style))
            parser.emitStart(.accordionItemExpanded(id: item.id))
            parser.emitEnd(.accordionItemExpanded(id: item.id))
        case .expandedView:
            parser.closeImplicitBlocks()
            parser.emitEnd(.accordionItemExpanded(id: item.id))
        }
    }

    // Strips trailing " open" (case-insensitive) to set initiallyOpen = true.
    private func parseItemLabel(_ label: String) -> (id: String, initiallyOpen: Bool) {
        var cleaned = label.trimmingCharacters(in: .whitespaces)
        var isOpen = false
        if cleaned.lowercased().hasSuffix(" open"), cleaned.count > 5 {
            let candidate = String(cleaned.dropLast(5)).trimmingCharacters(in: .whitespaces)
            if !candidate.isEmpty {
                cleaned = candidate
                isOpen = true
            }
        }
        if ((cleaned.hasPrefix("\"") && cleaned.hasSuffix("\"")) ||
            (cleaned.hasPrefix("'") && cleaned.hasSuffix("'"))) && cleaned.count >= 2 {
            cleaned = String(cleaned.dropFirst().dropLast())
        }
        return (cleaned, isOpen)
    }
}
