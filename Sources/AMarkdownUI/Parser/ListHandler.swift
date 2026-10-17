//
//  ListHandler.swift
//  MarkdownUI
//

// MARK: - List State Types
enum MListType: Equatable { case unordered, ordered }

struct MListEntry {
    var type: MListType
    var depth: Int       // leading-space count of the marker
    var itemOpen: Bool   // an unclosed listItem exists at this level
    var lastIndex: Int   // most recent item number (ordered lists)
}

// MARK: - List Handler (- / * / 1.)
// Owns: listStack.
final class ListHandler: MarkdownLineHandler, MarkdownResettableHandler, MarkdownImplicitCloseHandler {
    unowned let parser: any MarkdownParserContext
    private var listStack: [MListEntry] = []

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() { listStack = [] }

    func close() {
        while let top = listStack.last {
            if top.itemOpen {
                let tag: MarkdownTag = top.type == .unordered ? .listItem(index: nil) : .listItem(index: top.lastIndex)
                parser.emitEnd(tag)
            }
            parser.emitEnd(top.type == .unordered ? .unorderedList : .orderedList)
            listStack.removeLast()
        }
    }

    func handle(line: String, trimmed: String) -> Bool {
        if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
            parser.closeImplicitBlocks(excluding: self)
            let depth = parser.countLeadingSpaces(line)
            let contentText = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            openListItem(type: .unordered, depth: depth, contentText: contentText, index: nil)
            return true
        }
        if let (number, contentText) = parser.checkOrderedListPrefix(trimmed) {
            parser.closeImplicitBlocks(excluding: self)
            let depth = parser.countLeadingSpaces(line)
            openListItem(type: .ordered, depth: depth, contentText: contentText, index: number)
            return true
        }
        return false
    }

    private func openListItem(type: MListType, depth: Int, contentText: String, index: Int?) {
        // Step 1 – close any levels deeper than the current line
        while let top = listStack.last, top.depth > depth {
            if top.itemOpen {
                let tag: MarkdownTag = top.type == .unordered ? .listItem(index: nil) : .listItem(index: top.lastIndex)
                parser.emitEnd(tag)
            }
            parser.emitEnd(top.type == .unordered ? .unorderedList : .orderedList)
            listStack.removeLast()
        }

        // Step 2 – start a fresh list level, or close/reopen for same-depth type transitions
        if listStack.isEmpty || listStack.last!.depth < depth {
            parser.emitStart(type == .unordered ? .unorderedList : .orderedList)
            listStack.append(MListEntry(type: type, depth: depth, itemOpen: false, lastIndex: index ?? 1))
        } else {
            if listStack.last!.itemOpen {
                let prev = listStack.last!
                let tag: MarkdownTag = prev.type == .unordered ? .listItem(index: nil) : .listItem(index: prev.lastIndex)
                parser.emitEnd(tag)
                listStack[listStack.count - 1].itemOpen = false
            }
            if listStack.last!.type != type {
                parser.emitEnd(listStack.last!.type == .unordered ? .unorderedList : .orderedList)
                listStack.removeLast()
                parser.emitStart(type == .unordered ? .unorderedList : .orderedList)
                listStack.append(MListEntry(type: type, depth: depth, itemOpen: false, lastIndex: index ?? 1))
            }
        }

        // Step 3 – open the new item and emit its inline content
        let itemTag: MarkdownTag = type == .unordered ? .listItem(index: nil) : .listItem(index: index ?? 1)
        parser.emitStart(itemTag)
        parser.parseInlineContent(contentText)
        listStack[listStack.count - 1].itemOpen = true
        listStack[listStack.count - 1].lastIndex = index ?? 1
    }
}
