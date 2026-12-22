//
//  MarkdownParserTests.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//

import Testing
import XCTest
import SwiftUI
@testable import AMarkdownUI

// MARK: - SAX Event Recorder

private final class SAXEventRecorder: MarkdownSAXParserDelegate, @unchecked Sendable {
    enum Event: Equatable {
        case startDocument
        case endDocument
        case startElement(MarkdownTag)
        case endElement(MarkdownTag)
        case characters(String)
    }

    var events: [Event] = []

    func parserDidStartDocument() { events.append(.startDocument) }
    func parserDidEndDocument() { events.append(.endDocument) }
    func parserDidStartElement(_ tag: MarkdownTag) { events.append(.startElement(tag)) }
    func parserDidEndElement(_ tag: MarkdownTag) { events.append(.endElement(tag)) }
    func parserFoundCharacters(_ text: String) { events.append(.characters(text)) }
}

private func saxEvents(for markdown: String) -> [SAXEventRecorder.Event] {
    let recorder = SAXEventRecorder()
    let parser = MarkdownSAXParser(markdown: markdown)
    parser.delegate = recorder
    parser.parse()
    return recorder.events
}

// MARK: - Existing Inline Tests (XCTest)

@MainActor
final class MarkdownParserTests: XCTestCase {

    private func parseToAttributedStrings(markdown: String) -> [AttributedString] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks.map { block in
            switch block {
            case .header(_, let text): return text
            case .paragraph(let text): return text
            default: return AttributedString()
            }
        }
    }

    func testTripleAsteriskStartingWithNestedBold() {
        let strings = parseToAttributedStrings(markdown: "***bold** and italic*")
        XCTAssertEqual(strings.count, 1)
        let attStr = strings[0]
        let runs = Array(attStr.runs)
        XCTAssertEqual(runs.count, 2)
        let boldRun = runs[0]
        XCTAssertEqual(String(attStr[boldRun.range].characters), "bold")
        let boldIntent = boldRun.attributes.inlinePresentationIntent
        XCTAssertTrue(boldIntent?.contains(.stronglyEmphasized) ?? false)
        XCTAssertTrue(boldIntent?.contains(.emphasized) ?? false)
        let italicRun = runs[1]
        XCTAssertEqual(String(attStr[italicRun.range].characters), " and italic")
        let italicIntent = italicRun.attributes.inlinePresentationIntent
        XCTAssertFalse(italicIntent?.contains(.stronglyEmphasized) ?? true)
        XCTAssertTrue(italicIntent?.contains(.emphasized) ?? false)
    }

    func testTripleAsteriskStartingWithNestedItalic() {
        let strings = parseToAttributedStrings(markdown: "***italic* and bold**")
        XCTAssertEqual(strings.count, 1)
        let attStr = strings[0]
        let runs = Array(attStr.runs)
        XCTAssertEqual(runs.count, 2)
        let italicRun = runs[0]
        XCTAssertEqual(String(attStr[italicRun.range].characters), "italic")
        let italicIntent = italicRun.attributes.inlinePresentationIntent
        XCTAssertTrue(italicIntent?.contains(.stronglyEmphasized) ?? false)
        XCTAssertTrue(italicIntent?.contains(.emphasized) ?? false)
        let boldRun = runs[1]
        XCTAssertEqual(String(attStr[boldRun.range].characters), " and bold")
        let boldIntent = boldRun.attributes.inlinePresentationIntent
        XCTAssertTrue(boldIntent?.contains(.stronglyEmphasized) ?? false)
        XCTAssertFalse(boldIntent?.contains(.emphasized) ?? true)
    }

    func testSymmetricalTripleAsterisks() {
        let strings = parseToAttributedStrings(markdown: "***bold and italic***")
        XCTAssertEqual(strings.count, 1)
        let attStr = strings[0]
        let runs = Array(attStr.runs)
        XCTAssertEqual(runs.count, 1)
        let run = runs[0]
        XCTAssertEqual(String(attStr[run.range].characters), "bold and italic")
        let intent = run.attributes.inlinePresentationIntent
        XCTAssertTrue(intent?.contains(.stronglyEmphasized) ?? false)
        XCTAssertTrue(intent?.contains(.emphasized) ?? false)
    }

    func testItalicOuterWithBoldInner() {
        let strings = parseToAttributedStrings(markdown: "*italic and **bold***")
        XCTAssertEqual(strings.count, 1)
        let attStr = strings[0]
        let runs = Array(attStr.runs)
        XCTAssertEqual(runs.count, 2)
        let outerRun = runs[0]
        XCTAssertEqual(String(attStr[outerRun.range].characters), "italic and ")
        let outerIntent = outerRun.attributes.inlinePresentationIntent
        XCTAssertFalse(outerIntent?.contains(.stronglyEmphasized) ?? true)
        XCTAssertTrue(outerIntent?.contains(.emphasized) ?? false)
        let innerRun = runs[1]
        XCTAssertEqual(String(attStr[innerRun.range].characters), "bold")
        let innerIntent = innerRun.attributes.inlinePresentationIntent
        XCTAssertTrue(innerIntent?.contains(.stronglyEmphasized) ?? false)
        XCTAssertTrue(innerIntent?.contains(.emphasized) ?? false)
    }

    func testBoldOuterWithItalicInner() {
        let strings = parseToAttributedStrings(markdown: "**bold and *italic***")
        XCTAssertEqual(strings.count, 1)
        let attStr = strings[0]
        let runs = Array(attStr.runs)
        XCTAssertEqual(runs.count, 2)
        let outerRun = runs[0]
        XCTAssertEqual(String(attStr[outerRun.range].characters), "bold and ")
        let outerIntent = outerRun.attributes.inlinePresentationIntent
        XCTAssertTrue(outerIntent?.contains(.stronglyEmphasized) ?? false)
        XCTAssertFalse(outerIntent?.contains(.emphasized) ?? true)
        let innerRun = runs[1]
        XCTAssertEqual(String(attStr[innerRun.range].characters), "italic")
        let innerIntent = innerRun.attributes.inlinePresentationIntent
        XCTAssertTrue(innerIntent?.contains(.stronglyEmphasized) ?? false)
        XCTAssertTrue(innerIntent?.contains(.emphasized) ?? false)
    }

    func testStandaloneItalic() {
        let strings = parseToAttributedStrings(markdown: "*italic*")
        XCTAssertEqual(strings.count, 1)
        let attStr = strings[0]
        let runs = Array(attStr.runs)
        XCTAssertEqual(runs.count, 1)
        let intent = runs[0].attributes.inlinePresentationIntent
        XCTAssertFalse(intent?.contains(.stronglyEmphasized) ?? true)
        XCTAssertTrue(intent?.contains(.emphasized) ?? false)
    }

    func testStandaloneBold() {
        let strings = parseToAttributedStrings(markdown: "**bold**")
        XCTAssertEqual(strings.count, 1)
        let attStr = strings[0]
        let runs = Array(attStr.runs)
        XCTAssertEqual(runs.count, 1)
        let intent = runs[0].attributes.inlinePresentationIntent
        XCTAssertTrue(intent?.contains(.stronglyEmphasized) ?? false)
        XCTAssertFalse(intent?.contains(.emphasized) ?? true)
    }
}

// MARK: - Headers

@Suite("Headers")
struct HeaderTests {
    @Test func h1() {
        #expect(saxEvents(for: "# Hello") == [
            .startDocument,
            .startElement(.header(level: 1)), .characters("Hello"), .endElement(.header(level: 1)),
            .endDocument
        ])
    }

    @Test func h2() {
        #expect(saxEvents(for: "## World") == [
            .startDocument,
            .startElement(.header(level: 2)), .characters("World"), .endElement(.header(level: 2)),
            .endDocument
        ])
    }

    @Test func h6() {
        #expect(saxEvents(for: "###### Deep") == [
            .startDocument,
            .startElement(.header(level: 6)), .characters("Deep"), .endElement(.header(level: 6)),
            .endDocument
        ])
    }

    @Test func headerWithInlineBold() {
        #expect(saxEvents(for: "# **Bold** Title") == [
            .startDocument,
            .startElement(.header(level: 1)),
            .startElement(.bold), .characters("Bold"), .endElement(.bold),
            .characters(" Title"),
            .endElement(.header(level: 1)),
            .endDocument
        ])
    }
}

// MARK: - Paragraphs

@Suite("Paragraphs")
struct ParagraphTests {
    @Test func simpleParagraph() {
        #expect(saxEvents(for: "Hello world") == [
            .startDocument,
            .startElement(.paragraph), .characters("Hello world"), .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func multipleParagraphsSeparatedByBlankLine() {
        #expect(saxEvents(for: "First\n\nSecond") == [
            .startDocument,
            .startElement(.paragraph), .characters("First"), .endElement(.paragraph),
            .startElement(.paragraph), .characters("Second"), .endElement(.paragraph),
            .endDocument
        ])
    }
}

// MARK: - Inline Elements

@Suite("Inline Elements")
struct InlineTests {
    @Test func bold() {
        #expect(saxEvents(for: "**bold**") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.bold), .characters("bold"), .endElement(.bold),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func italic() {
        #expect(saxEvents(for: "*italic*") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.italic), .characters("italic"), .endElement(.italic),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func boldAndItalic() {
        // *** opens italic then bold; *** closes italic then bold
        #expect(saxEvents(for: "***both***") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.italic), .startElement(.bold),
            .characters("both"),
            .endElement(.italic), .endElement(.bold),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func inlineCode() {
        #expect(saxEvents(for: "`code`") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.inlineCode), .characters("code"), .endElement(.inlineCode),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func inlineCodeNotParsedForBold() {
        let events = saxEvents(for: "`**not bold**`")
        #expect(!events.contains(.startElement(.bold)))
        #expect(events.contains(.characters("**not bold**")))
    }

    @Test func link() {
        #expect(saxEvents(for: "[text](https://example.com)") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.link(url: "https://example.com")),
            .characters("text"),
            .endElement(.link(url: "https://example.com")),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func mixedInline() {
        #expect(saxEvents(for: "Hello **world** again") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("Hello "),
            .startElement(.bold), .characters("world"), .endElement(.bold),
            .characters(" again"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func footnoteReference() {
        #expect(saxEvents(for: "See [^1] here") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("See "),
            .startElement(.footnoteRef(id: "1")),
            .characters("1"),
            .endElement(.footnoteRef(id: "1")),
            .characters(" here"),
            .endElement(.paragraph),
            .endDocument
        ])
    }
}

// MARK: - Unordered Lists

@Suite("Unordered Lists")
struct UnorderedListTests {
    @Test func singleItem() {
        #expect(saxEvents(for: "- Item") == [
            .startDocument,
            .startElement(.unorderedList),
            .startElement(.listItem(index: nil)), .characters("Item"),
            .endElement(.listItem(index: nil)),
            .endElement(.unorderedList),
            .endDocument
        ])
    }

    @Test func asteriskMarkerEquivalent() {
        // * and - markers produce the same events
        #expect(saxEvents(for: "* Item") == saxEvents(for: "- Item"))
    }

    @Test func multipleItems() {
        #expect(saxEvents(for: "- A\n- B\n- C") == [
            .startDocument,
            .startElement(.unorderedList),
            .startElement(.listItem(index: nil)), .characters("A"),
            .endElement(.listItem(index: nil)),
            .startElement(.listItem(index: nil)), .characters("B"),
            .endElement(.listItem(index: nil)),
            .startElement(.listItem(index: nil)), .characters("C"),
            .endElement(.listItem(index: nil)),
            .endElement(.unorderedList),
            .endDocument
        ])
    }

    @Test func closedByEmptyLine() {
        #expect(saxEvents(for: "- Item\n\n") == [
            .startDocument,
            .startElement(.unorderedList),
            .startElement(.listItem(index: nil)), .characters("Item"),
            .endElement(.listItem(index: nil)),
            .endElement(.unorderedList),
            .endDocument
        ])
    }

    @Test func closedByHeader() {
        let events = saxEvents(for: "- Item\n# Title")
        let listEnd = events.firstIndex(of: .endElement(.unorderedList))
        let headerStart = events.firstIndex(of: .startElement(.header(level: 1)))
        #expect(listEnd != nil && headerStart != nil && listEnd! < headerStart!)
    }

    @Test func nestedList() {
        // Nested item opens while outer item is still open; closed when next top-level item arrives
        #expect(saxEvents(for: "- Item 1\n  - Nested\n- Item 2") == [
            .startDocument,
            .startElement(.unorderedList),
            .startElement(.listItem(index: nil)), .characters("Item 1"),
            .startElement(.unorderedList),
            .startElement(.listItem(index: nil)), .characters("Nested"),
            .endElement(.listItem(index: nil)),
            .endElement(.unorderedList),
            .endElement(.listItem(index: nil)),
            .startElement(.listItem(index: nil)), .characters("Item 2"),
            .endElement(.listItem(index: nil)),
            .endElement(.unorderedList),
            .endDocument
        ])
    }
}

// MARK: - Ordered Lists

@Suite("Ordered Lists")
struct OrderedListTests {
    @Test func singleItem() {
        #expect(saxEvents(for: "1. First") == [
            .startDocument,
            .startElement(.orderedList),
            .startElement(.listItem(index: 1)), .characters("First"),
            .endElement(.listItem(index: 1)),
            .endElement(.orderedList),
            .endDocument
        ])
    }

    @Test func multipleItems() {
        #expect(saxEvents(for: "1. First\n2. Second\n3. Third") == [
            .startDocument,
            .startElement(.orderedList),
            .startElement(.listItem(index: 1)), .characters("First"),
            .endElement(.listItem(index: 1)),
            .startElement(.listItem(index: 2)), .characters("Second"),
            .endElement(.listItem(index: 2)),
            .startElement(.listItem(index: 3)), .characters("Third"),
            .endElement(.listItem(index: 3)),
            .endElement(.orderedList),
            .endDocument
        ])
    }

    @Test func closedByEmptyLine() {
        let events = saxEvents(for: "1. Item\n\n")
        #expect(events.contains(.endElement(.orderedList)))
        // Ordered list is closed before end of document
        let listEnd = events.firstIndex(of: .endElement(.orderedList))!
        let docEnd = events.firstIndex(of: .endDocument)!
        #expect(listEnd < docEnd)
    }
}

// MARK: - Tables

@Suite("Tables")
struct TableTests {
    // The first tableRow starts with isHeader:true but ends with isHeader:false — current parser behavior
    @Test func basicTable() {
        let md = "| A | B |\n|---|---|\n| 1 | 2 |"
        #expect(saxEvents(for: md) == [
            .startDocument,
            .startElement(.table),
            .startElement(.tableRow(isHeader: true)),
            .startElement(.tableCell), .characters("A"), .endElement(.tableCell),
            .startElement(.tableCell), .characters("B"), .endElement(.tableCell),
            .endElement(.tableRow(isHeader: true)),
            .startElement(.tableAlignments([.leading, .leading])),
            .endElement(.tableAlignments([.leading, .leading])),
            .startElement(.tableRow(isHeader: false)),
            .startElement(.tableCell), .characters("1"), .endElement(.tableCell),
            .startElement(.tableCell), .characters("2"), .endElement(.tableCell),
            .endElement(.tableRow(isHeader: false)),
            .endElement(.table),
            .endDocument
        ])
    }

    @Test func separatorLineSkipped() {
        // The |---|---| line generates no events
        let events = saxEvents(for: "| A |\n|---|\n| 1 |")
        let tableRowCount = events.filter { $0 == .startElement(.tableRow(isHeader: true)) || $0 == .startElement(.tableRow(isHeader: false)) }.count
        #expect(tableRowCount == 2)
    }

    @Test func closedByEmptyLine() {
        let events = saxEvents(for: "| A | B |\n| 1 | 2 |\n\nText")
        let tableEnd = events.firstIndex(of: .endElement(.table))
        let paraStart = events.firstIndex(of: .startElement(.paragraph))
        #expect(tableEnd != nil && paraStart != nil && tableEnd! < paraStart!)
    }

    @Test func closedByParagraph() {
        let events = saxEvents(for: "| A | B |\n| 1 | 2 |\nText")
        let tableEnd = events.firstIndex(of: .endElement(.table))
        let paraStart = events.firstIndex(of: .startElement(.paragraph))
        #expect(tableEnd != nil && paraStart != nil && tableEnd! < paraStart!)
    }

    @Test func closedWhenListStarts() {
        // closeOpenTable() path: table closes, lists are NOT affected (none open)
        let events = saxEvents(for: "| A | B |\n| 1 | 2 |\n- Item")
        let tableEnd = events.firstIndex(of: .endElement(.table))
        let listStart = events.firstIndex(of: .startElement(.unorderedList))
        #expect(tableEnd != nil && listStart != nil && tableEnd! < listStart!)
    }

    @Test func listClosedWhenTableStarts() {
        // closeAllLists() path: list closes before table opens
        let events = saxEvents(for: "- Item\n| A | B |")
        let listEnd = events.firstIndex(of: .endElement(.unorderedList))
        let tableStart = events.firstIndex(of: .startElement(.table))
        #expect(listEnd != nil && tableStart != nil && listEnd! < tableStart!)
    }

    @Test func cellsWithInlineContent() {
        let events = saxEvents(for: "| **Bold** | plain |")
        #expect(events.contains(.startElement(.bold)))
        #expect(events.contains(.characters("Bold")))
    }
}

// MARK: - Code Blocks

@Suite("Code Blocks")
struct CodeBlockTests {
    @Test func withLanguage() {
        #expect(saxEvents(for: "```swift\nlet x = 1\n```") == [
            .startDocument,
            .startElement(.codeBlock(language: "swift")),
            .characters("let x = 1\n"),
            .endElement(.codeBlock(language: "swift")),
            .endDocument
        ])
    }

    @Test func withoutLanguage() {
        #expect(saxEvents(for: "```\ncode\n```") == [
            .startDocument,
            .startElement(.codeBlock(language: nil)),
            .characters("code\n"),
            .endElement(.codeBlock(language: nil)),
            .endDocument
        ])
    }

    @Test func listMarkerInsideIsRaw() {
        // List markers inside a code block must NOT produce list events
        let events = saxEvents(for: "```\n- not a list\n```")
        #expect(!events.contains(.startElement(.unorderedList)))
        #expect(events.contains(.characters("- not a list\n")))
    }

    @Test func boldMarkerInsideIsRaw() {
        let events = saxEvents(for: "```\n**not bold**\n```")
        #expect(!events.contains(.startElement(.bold)))
        #expect(events.contains(.characters("**not bold**\n")))
    }

    @Test func multiLineContent() {
        #expect(saxEvents(for: "```\nline1\nline2\n```") == [
            .startDocument,
            .startElement(.codeBlock(language: nil)),
            .characters("line1\n"),
            .characters("line2\n"),
            .endElement(.codeBlock(language: nil)),
            .endDocument
        ])
    }

    @Test func unclosedAtEOF() {
        let events = saxEvents(for: "```swift\ncode")
        #expect(events.contains(.startElement(.codeBlock(language: "swift"))))
        #expect(events.contains(.endElement(.codeBlock(language: "swift"))))
        #expect(events.last == .endDocument)
    }

    @Test func closesTableBeforeOpening() {
        let events = saxEvents(for: "| A |\n```swift\ncode\n```")
        let tableEnd = events.firstIndex(of: .endElement(.table))
        let codeStart = events.firstIndex(of: .startElement(.codeBlock(language: "swift")))
        #expect(tableEnd != nil && codeStart != nil && tableEnd! < codeStart!)
    }
}

// MARK: - Groups

@Suite("Groups")
struct GroupTests {
    @Test func withExplicitSeparatorNoAttributes() {
        // --- separator cleanly ends the attribute section without emitting an unintended divider
        #expect(saxEvents(for: ":::g\n---\nContent\n:::") == [
            .startDocument,
            .startElement(.group(type: MarkdownGroup())),
            .startElement(.paragraph), .characters("Content"), .endElement(.paragraph),
            .endElement(.group(type: MarkdownGroup())),
            .endDocument
        ])
    }

    @Test func withImplicitHeaderEnd() {
        // Content line before --- triggers implicit header end then falls through as paragraph
        #expect(saxEvents(for: ":::g\nContent\n:::") == [
            .startDocument,
            .startElement(.group(type: MarkdownGroup())),
            .startElement(.paragraph), .characters("Content"), .endElement(.paragraph),
            .endElement(.group(type: MarkdownGroup())),
            .endDocument
        ])
    }

    @Test func withStyleAttribute() {
        let group = MarkdownGroup(style: .positiveCard)
        #expect(saxEvents(for: ":::g\nstyle: positiveCard\n---\nContent\n:::") == [
            .startDocument,
            .startElement(.group(type: group)),
            .startElement(.paragraph), .characters("Content"), .endElement(.paragraph),
            .endElement(.group(type: group)),
            .endDocument
        ])
    }

    @Test func withSemanticRowStyle() {
        let group = MarkdownGroup(style: .row)
        #expect(saxEvents(for: ":::g\nstyle: row\n---\nContent\n:::") == [
            .startDocument,
            .startElement(.group(type: group)),
            .startElement(.paragraph), .characters("Content"), .endElement(.paragraph),
            .endElement(.group(type: group)),
            .endDocument
        ])
    }

    @Test func emptyGroupImmediate() {
        // ::: immediately after open emits both start and end
        let events = saxEvents(for: ":::g\n:::")
        #expect(events.contains(.startElement(.group(type: MarkdownGroup()))))
        #expect(events.contains(.endElement(.group(type: MarkdownGroup()))))
    }

    @Test func unclosedAtEOFAutoCloses() {
        // Unclosed group emits same start+end events as explicitly closed group
        let events = saxEvents(for: ":::g\n---\nContent")
        #expect(events.contains(.startElement(.group(type: MarkdownGroup()))))
        #expect(events.contains(.endElement(.group(type: MarkdownGroup()))))
    }

    @Test func closesListBeforeOpening() {
        let events = saxEvents(for: "- Item\n:::g\n:::")
        let listEnd = events.firstIndex(of: .endElement(.unorderedList))
        let groupStart = events.firstIndex(of: .startElement(.group(type: MarkdownGroup())))
        #expect(listEnd != nil && groupStart != nil && listEnd! < groupStart!)
    }
}

// MARK: - Panels

@Suite("Panels")
struct PanelTests {
    @Test func withTitleAndBody() {
        let panel = MarkdownPanel(id: "faq", title: "FAQ", displayMode: .sheet)
        #expect(saxEvents(for: ">>>faq\ntitle: FAQ\n---\nBody content\n>>>") == [
            .startDocument,
            .endElement(.panel(type: panel, rawMarkdown: "Body content")),
            .endDocument
        ])
    }

    @Test func empty() {
        let panel = MarkdownPanel(id: "empty")
        #expect(saxEvents(for: ">>>empty\n>>>") == [
            .startDocument,
            .endElement(.panel(type: panel, rawMarkdown: "")),
            .endDocument
        ])
    }

    @Test func withDisplayModePage() {
        let panel = MarkdownPanel(id: "pg", title: nil, displayMode: .page)
        #expect(saxEvents(for: ">>>pg\ndisplayMode: page\n---\nContent\n>>>") == [
            .startDocument,
            .endElement(.panel(type: panel, rawMarkdown: "Content")),
            .endDocument
        ])
    }

    @Test func bodyStoredAsRawMarkdown() {
        // Bold markers inside a panel body are NOT SAX-parsed
        let events = saxEvents(for: ">>>p\n---\n**bold**\n>>>")
        #expect(!events.contains(.startElement(.bold)))
        #expect(events.contains(.endElement(.panel(type: MarkdownPanel(id: "p"), rawMarkdown: "**bold**"))))
    }

    @Test func noStartElementEmitted() {
        // Panels emit only endElement, never startElement
        let events = saxEvents(for: ">>>p\n---\nContent\n>>>")
        let hasStartPanel = events.contains(where: {
            if case .startElement(let tag) = $0, case .panel = tag { return true }
            return false
        })
        #expect(!hasStartPanel)
    }

    @Test func unclosedAtEOFAutoCloses() {
        let panel = MarkdownPanel(id: "open")
        let events = saxEvents(for: ">>>open\n---\ncontent")
        #expect(events.contains(.endElement(.panel(type: panel, rawMarkdown: "content"))))
    }

    @Test func codeBlockInsideBodyIsRaw() {
        // A code fence inside a panel body is tracked (toggles isInsidePanelCodeBlock)
        // but the >>> inside the code block is NOT treated as a panel close
        let md = ">>>p\n---\n```\n>>>\n```\nafter\n>>>"
        let events = saxEvents(for: md)
        // The panel should close only at the final >>>
        let panelEndCount = events.filter {
            if case .endElement(.panel) = $0 { return true }
            return false
        }.count
        #expect(panelEndCount == 1)
    }
}

// MARK: - Footnotes

@Suite("Footnotes")
struct FootnoteTests {
    @Test func definition() {
        #expect(saxEvents(for: "[^1]: Footnote text") == [
            .startDocument,
            .startElement(.footnoteDefinition(id: "1")),
            .characters("Footnote text"),
            .endElement(.footnoteDefinition(id: "1")),
            .endDocument
        ])
    }

    @Test func definitionWithMultiCharID() {
        let events = saxEvents(for: "[^note]: Text")
        #expect(events.contains(.startElement(.footnoteDefinition(id: "note"))))
        #expect(events.contains(.endElement(.footnoteDefinition(id: "note"))))
    }

    @Test func referenceInline() {
        #expect(saxEvents(for: "See [^1] here") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("See "),
            .startElement(.footnoteRef(id: "1")),
            .characters("1"),
            .endElement(.footnoteRef(id: "1")),
            .characters(" here"),
            .endElement(.paragraph),
            .endDocument
        ])
    }
}

// MARK: - Implicit Close Interactions

@Suite("Implicit Close Interactions")
struct ImplicitCloseTests {
    @Test func tableAndListAreMutuallyExclusive() throws {
        // Table → list: table closes before list opens
        let events = saxEvents(for: "| A |\n| 1 |\n- Item")
        let tableEnd = try #require(events.firstIndex(of: .endElement(.table)))
        let listStart = try #require(events.firstIndex(of: .startElement(.unorderedList)))
        #expect(tableEnd < listStart)
    }

    @Test func listAndTableAreMutuallyExclusive() throws {
        // List → table: list closes before table opens
        let events = saxEvents(for: "- Item\n| A |")
        let listEnd = try #require(events.firstIndex(of: .endElement(.unorderedList)))
        let tableStart = try #require(events.firstIndex(of: .startElement(.table)))
        #expect(listEnd < tableStart)
    }

    @Test func tableClosedByCodeBlock() throws {
        let events = saxEvents(for: "| A |\n```\ncode\n```")
        let tableEnd = try #require(events.firstIndex(of: .endElement(.table)))
        let codeStart = try #require(events.firstIndex(of: .startElement(.codeBlock(language: nil))))
        #expect(tableEnd < codeStart)
    }

    @Test func listClosedByCodeBlock() throws {
        let events = saxEvents(for: "- Item\n```\ncode\n```")
        let listEnd = try #require(events.firstIndex(of: .endElement(.unorderedList)))
        let codeStart = try #require(events.firstIndex(of: .startElement(.codeBlock(language: nil))))
        #expect(listEnd < codeStart)
    }

    @Test func tableClosedByGroupOpen() throws {
        let events = saxEvents(for: "| A |\n:::g\n:::")
        let tableEnd = try #require(events.firstIndex(of: .endElement(.table)))
        let groupStart = try #require(events.firstIndex(of: .startElement(.group(type: MarkdownGroup()))))
        #expect(tableEnd < groupStart)
    }
}

// MARK: - Edge Cases

@Suite("Edge Cases")
struct EdgeCaseTests {
    @Test func emptyInput() {
        #expect(saxEvents(for: "") == [.startDocument, .endDocument])
    }

    @Test func onlyBlankLines() {
        #expect(saxEvents(for: "\n\n\n") == [.startDocument, .endDocument])
    }

    @Test func alwaysStartsAndEndsDocument() {
        let events = saxEvents(for: "anything")
        #expect(events.first == .startDocument)
        #expect(events.last == .endDocument)
    }

    @Test func mixedContentOrdering() {
        // Verify document order: header → list → paragraph
        let md = "# Title\n\n- Item 1\n- Item 2\n\nText"
        let events = saxEvents(for: md)
        let headerIdx = events.firstIndex(of: .startElement(.header(level: 1)))!
        let listIdx = events.firstIndex(of: .startElement(.unorderedList))!
        let paraIdx = events.firstIndex(of: .startElement(.paragraph))!
        #expect(headerIdx < listIdx && listIdx < paraIdx)
    }

    @Test func tableWithInlineBoldInCell() {
        let events = saxEvents(for: "| **header** |")
        #expect(events.contains(.startElement(.table)))
        #expect(events.contains(.startElement(.bold)))
        #expect(events.contains(.characters("header")))
    }
}

// MARK: - Character Escaping

@Suite("Character Escaping")
struct EscapeTests {
    @Test func escapedAsteriskSuppressesItalic() {
        // \* emits a literal * rather than opening/closing italic
        #expect(saxEvents(for: "\\*not italic\\*") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("*not italic*"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func escapedBackslashEmitsLiteralBackslash() {
        // \\ emits a single literal backslash character
        #expect(saxEvents(for: "\\\\") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("\\"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func escapedCharacterMidText() {
        // Escaped char in the middle of a line merges with surrounding plain text
        #expect(saxEvents(for: "hello \\* world") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("hello * world"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func escapedOpenBraceSuppressesCustomStyle() {
        // \{ emits { literally and does not open a custom-style span
        let events = saxEvents(for: "\\{plain text")
        let hasCustomStyleStart = events.contains(where: {
            if case .startElement(.customStyle) = $0 { return true }
            return false
        })
        #expect(!hasCustomStyleStart)
        #expect(events.contains(.characters("{plain text")))
    }

    @Test func nonEscapableCharacterPassesThrough() {
        // \a — backslash before a non-escapable char is emitted verbatim as \a
        #expect(saxEvents(for: "\\a") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("\\a"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func escapedAsteriskInsideBoldDoesNotCloseBold() {
        // **bold \* still bold** — the escaped * must not terminate the bold span
        let events = saxEvents(for: "**bold \\* still bold**")
        #expect(events.contains(.startElement(.bold)))
        #expect(events.contains(.endElement(.bold)))
        #expect(!events.contains(.startElement(.italic)))
    }
}

// MARK: - Soft Line Breaks

@Suite("Soft Line Breaks")
struct SoftLineBreakTests {
    @Test func trailingBackslashJoinsLines() {
        // A line ending with \ is joined to the next line inside one paragraph
        #expect(saxEvents(for: "Line one\\\nLine two") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("Line one"),
            .characters("\n"),
            .characters("Line two"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func trailingTwoSpacesJoinsLines() {
        // Two trailing spaces are also a soft-break marker
        #expect(saxEvents(for: "Line one  \nLine two") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("Line one"),
            .characters("\n"),
            .characters("Line two"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func consecutiveLinesJoinWithSpace() {
        // Without a soft-break marker, consecutive paragraph lines join into one paragraph
        // separated by a space — a blank line is required to start a new paragraph.
        #expect(saxEvents(for: "Line one\nLine two") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("Line one"), .characters(" "), .characters("Line two"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func chainedSoftBreaksAllInOneParagraph() {
        // Three soft-break lines collapse into a single paragraph with \n between each
        #expect(saxEvents(for: "A\\\nB\\\nC") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("A"), .characters("\n"),
            .characters("B"), .characters("\n"),
            .characters("C"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func doubleBackslashAtLineEndIsNotSoftBreak() {
        // \\ at end of line is an escaped backslash, not a soft break.
        // Without a blank line the two lines join into one paragraph with a space.
        #expect(saxEvents(for: "text\\\\\nNext") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("text\\"), .characters(" "), .characters("Next"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func softBreakPendingFlushedByFollowingList() {
        // A pending soft-break paragraph is flushed when a list starts
        let events = saxEvents(for: "Line one\\\n- Item")
        let paraEnd = events.firstIndex(of: .endElement(.paragraph))
        let listStart = events.firstIndex(of: .startElement(.unorderedList))
        #expect(paraEnd != nil && listStart != nil && paraEnd! < listStart!)
        #expect(events.contains(.characters("Line one")))
    }

    @Test func softBreakAtEndOfDocumentFlushesParagraph() {
        // A trailing \ on the last line in the document still produces a complete paragraph
        #expect(saxEvents(for: "Trailing\\") == [
            .startDocument,
            .startElement(.paragraph), .characters("Trailing"), .endElement(.paragraph),
            .endDocument
        ])
    }
}

// MARK: - Strikethrough

@Suite("Strikethrough")
struct StrikethroughTests {
    @Test func basic() {
        #expect(saxEvents(for: "~~strike~~") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.strikethrough), .characters("strike"), .endElement(.strikethrough),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func midSentence() {
        #expect(saxEvents(for: "This is ~~deleted~~ text") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("This is "),
            .startElement(.strikethrough), .characters("deleted"), .endElement(.strikethrough),
            .characters(" text"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func singleTildeIsSubscriptNotStrikethrough() {
        let events = saxEvents(for: "~text~")
        #expect(!events.contains(.startElement(.strikethrough)))
        #expect(events.contains(.startElement(.subscript)))
    }

    @Test func withInlineBold() {
        let events = saxEvents(for: "~~**bold strike**~~")
        #expect(events.contains(.startElement(.strikethrough)))
        #expect(events.contains(.startElement(.bold)))
    }
}

// MARK: - Underline

@Suite("Underline")
struct UnderlineTests {
    @Test func basic() {
        #expect(saxEvents(for: "++underline++") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.underline), .characters("underline"), .endElement(.underline),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func midSentence() {
        #expect(saxEvents(for: "Hello ++world++ there") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("Hello "),
            .startElement(.underline), .characters("world"), .endElement(.underline),
            .characters(" there"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func singlePlusIsLiteral() {
        let events = saxEvents(for: "1 + 2 = 3")
        #expect(!events.contains(.startElement(.underline)))
        #expect(events.contains(.characters("1 + 2 = 3")))
    }
}

// MARK: - Superscript and Subscript

@Suite("Superscript and Subscript")
struct SuperscriptSubscriptTests {
    @Test func basicSuperscript() {
        #expect(saxEvents(for: "x^2^") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("x"),
            .startElement(.superscript), .characters("2"), .endElement(.superscript),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func basicSubscript() {
        #expect(saxEvents(for: "H~2~O") == [
            .startDocument,
            .startElement(.paragraph),
            .characters("H"),
            .startElement(.subscript), .characters("2"), .endElement(.subscript),
            .characters("O"),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func doubleTildeIsStrikethroughNotSubscript() {
        let events = saxEvents(for: "~~strike~~")
        #expect(!events.contains(.startElement(.subscript)))
        #expect(events.contains(.startElement(.strikethrough)))
    }

    @Test func superscriptInFormula() {
        let events = saxEvents(for: "E = mc^2^")
        #expect(events.contains(.startElement(.superscript)))
        #expect(events.contains(.characters("2")))
        #expect(events.contains(.endElement(.superscript)))
    }

    @Test func subscriptInChemistry() {
        let events = saxEvents(for: "CO~2~")
        #expect(events.contains(.startElement(.subscript)))
        #expect(events.contains(.characters("2")))
        #expect(events.contains(.endElement(.subscript)))
    }
}

// MARK: - Autolinks

@Suite("Autolinks")
struct AutolinkTests {
    @Test func httpsURL() {
        #expect(saxEvents(for: "<https://example.com>") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.link(url: "https://example.com")),
            .characters("https://example.com"),
            .endElement(.link(url: "https://example.com")),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func httpURL() {
        let events = saxEvents(for: "<http://example.com>")
        #expect(events.contains(.startElement(.link(url: "http://example.com"))))
        #expect(events.contains(.endElement(.link(url: "http://example.com"))))
    }

    @Test func emailAutolink() {
        #expect(saxEvents(for: "<hello@example.com>") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.link(url: "mailto:hello@example.com")),
            .characters("hello@example.com"),
            .endElement(.link(url: "mailto:hello@example.com")),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func plainAngleBracketsAreNotAutolink() {
        let events = saxEvents(for: "<not a url>")
        let hasLink = events.contains(where: {
            if case .startElement(.link) = $0 { return true }
            return false
        })
        #expect(!hasLink)
    }

    @Test func autolinkInMixedText() {
        let events = saxEvents(for: "Visit <https://example.com> now")
        #expect(events.contains(.characters("Visit ")))
        #expect(events.contains(.startElement(.link(url: "https://example.com"))))
        #expect(events.contains(.characters(" now")))
    }
}

// MARK: - Blockquotes

@Suite("Blockquotes")
struct BlockquoteTests {
    @Test func singleLine() {
        #expect(saxEvents(for: "> Hello") == [
            .startDocument,
            .startElement(.blockquote(rawMarkdown: "Hello")),
            .endElement(.blockquote(rawMarkdown: "Hello")),
            .endDocument
        ])
    }

    @Test func singleLineWithoutSpace() {
        #expect(saxEvents(for: ">Hello") == [
            .startDocument,
            .startElement(.blockquote(rawMarkdown: "Hello")),
            .endElement(.blockquote(rawMarkdown: "Hello")),
            .endDocument
        ])
    }

    @Test func multipleLinesMergedIntoOne() {
        #expect(saxEvents(for: "> Line 1\n> Line 2") == [
            .startDocument,
            .startElement(.blockquote(rawMarkdown: "Line 1\nLine 2")),
            .endElement(.blockquote(rawMarkdown: "Line 1\nLine 2")),
            .endDocument
        ])
    }

    @Test func blankLineSeparatesBlockquotes() {
        let events = saxEvents(for: "> First\n\n> Second")
        let firstStart = events.firstIndex(of: .startElement(.blockquote(rawMarkdown: "First")))
        let secondStart = events.firstIndex(of: .startElement(.blockquote(rawMarkdown: "Second")))
        #expect(firstStart != nil && secondStart != nil && firstStart! < secondStart!)
    }

    @Test func inlineMarkdownStoredAsRaw() {
        // Bold inside a blockquote is NOT parsed at SAX level — deferred to render time
        let events = saxEvents(for: "> **bold**")
        #expect(!events.contains(.startElement(.bold)))
        #expect(events.contains(.startElement(.blockquote(rawMarkdown: "**bold**"))))
    }

    @Test func nestedBlockquoteStoredAsRaw() {
        // One level stripped; inner > prefix preserved as raw for deferred parse
        #expect(saxEvents(for: "> > nested") == [
            .startDocument,
            .startElement(.blockquote(rawMarkdown: "> nested")),
            .endElement(.blockquote(rawMarkdown: "> nested")),
            .endDocument
        ])
    }

    @Test func followedByParagraph() {
        let events = saxEvents(for: "> Quote\n\nParagraph")
        let quoteEnd = events.firstIndex(of: .endElement(.blockquote(rawMarkdown: "Quote")))
        let paraStart = events.firstIndex(of: .startElement(.paragraph))
        #expect(quoteEnd != nil && paraStart != nil && quoteEnd! < paraStart!)
    }

    @Test func panelFenceIsNotBlockquote() {
        let events = saxEvents(for: ">>>id\n>>>")
        let hasBlockquote = events.contains(where: {
            if case .startElement(.blockquote) = $0 { return true }
            return false
        })
        #expect(!hasBlockquote)
    }
}

// MARK: - Underscore Emphasis

@Suite("Underscore Emphasis")
struct UnderscoreEmphasisTests {
    @Test func doubleUnderscoreBold() {
        #expect(saxEvents(for: "__bold__") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.bold), .characters("bold"), .endElement(.bold),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func singleUnderscoreItalic() {
        #expect(saxEvents(for: "_italic_") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.italic), .characters("italic"), .endElement(.italic),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func tripleUnderscoreBoldAndItalic() {
        let events = saxEvents(for: "___both___")
        #expect(events.contains(.startElement(.bold)))
        #expect(events.contains(.startElement(.italic)))
        #expect(events.contains(.endElement(.bold)))
        #expect(events.contains(.endElement(.italic)))
    }

    @Test func snakeCaseUnderscoreIsLiteral() {
        // Word char on both sides of _ prevents emphasis
        let events = saxEvents(for: "snake_case_word")
        #expect(!events.contains(.startElement(.italic)))
        #expect(events.contains(.characters("snake_case_word")))
    }

    @Test func underscoreAtWordBoundaryOpensEmphasis() {
        let events = saxEvents(for: "text _italic_ more")
        #expect(events.contains(.startElement(.italic)))
        #expect(events.contains(.characters("italic")))
    }

    @Test func doubleUnderscoreEquivalentToAsteriskBold() {
        #expect(saxEvents(for: "__bold__") == saxEvents(for: "**bold**"))
    }

    @Test func singleUnderscoreEquivalentToAsteriskItalic() {
        #expect(saxEvents(for: "_italic_") == saxEvents(for: "*italic*"))
    }
}

// MARK: - Thematic Break Variants

@Suite("Thematic Break Variants")
struct ThematicBreakVariantTests {
    @Test func tripleDash() {
        #expect(saxEvents(for: "---") == [
            .startDocument,
            .startElement(.divider), .endElement(.divider),
            .endDocument
        ])
    }

    @Test func tripleAsterisk() {
        #expect(saxEvents(for: "***") == [
            .startDocument,
            .startElement(.divider), .endElement(.divider),
            .endDocument
        ])
    }

    @Test func tripleUnderscore() {
        #expect(saxEvents(for: "___") == [
            .startDocument,
            .startElement(.divider), .endElement(.divider),
            .endDocument
        ])
    }

    @Test func spacedUnderscores() {
        #expect(saxEvents(for: "_ _ _") == [
            .startDocument,
            .startElement(.divider), .endElement(.divider),
            .endDocument
        ])
    }

    @Test func fiveHyphens() {
        #expect(saxEvents(for: "-----") == [
            .startDocument,
            .startElement(.divider), .endElement(.divider),
            .endDocument
        ])
    }

    @Test func fullBleedDivider() {
        #expect(saxEvents(for: "===") == [
            .startDocument,
            .startElement(.dividerFull), .endElement(.dividerFull),
            .endDocument
        ])
    }

    @Test func twoCharactersNotABreak() {
        let events = saxEvents(for: "--")
        #expect(!events.contains(.startElement(.divider)))
    }
}

// MARK: - Multi-backtick Code Spans

@Suite("Multi-backtick Code Spans")
struct MultiBacktickCodeSpanTests {
    @Test func doubleBacktickCodeSpan() {
        #expect(saxEvents(for: "``code``") == [
            .startDocument,
            .startElement(.paragraph),
            .startElement(.inlineCode), .characters("code"), .endElement(.inlineCode),
            .endElement(.paragraph),
            .endDocument
        ])
    }

    @Test func doubleBacktickAllowsInternalSingleBacktick() {
        // ``code with `backtick` `` — inner single backtick is literal content
        let events = saxEvents(for: "``code with `backtick` ``")
        #expect(events.contains(.startElement(.inlineCode)))
        #expect(events.contains(.characters("code with `backtick` ")))
        let codeStartCount = events.filter { $0 == .startElement(.inlineCode) }.count
        #expect(codeStartCount == 1)
    }

    @Test func tripleBacktickSpanContainsDoubleBacktick() {
        // Triple-backtick must appear mid-sentence; a line-starting ``` is a code block fence
        let events = saxEvents(for: "text ``` `` ``` end")
        #expect(events.contains(.startElement(.inlineCode)))
        #expect(events.contains(.characters(" `` ")))
    }

    @Test func markdownInsideCodeSpanIsRaw() {
        let events = saxEvents(for: "`**not bold**`")
        #expect(!events.contains(.startElement(.bold)))
        #expect(events.contains(.characters("**not bold**")))
    }

    @Test func markdownInsideDoubleBacktickCodeSpanIsRaw() {
        let events = saxEvents(for: "``~~not strikethrough~~``")
        #expect(!events.contains(.startElement(.strikethrough)))
        #expect(events.contains(.characters("~~not strikethrough~~")))
    }
}

// MARK: - MarkdownRuleExpr Evaluate

@Suite("MarkdownRuleExpr — evaluate")
struct RuleExprEvaluateTests {

    // MARK: Truthy

    @Test func truthyMissingField() {
        #expect(MarkdownRuleExpr.truthy("x").evaluate(state: [:]) == false)
    }

    @Test func truthyEmptyString() {
        #expect(MarkdownRuleExpr.truthy("x").evaluate(state: ["x": .string("")]) == false)
    }

    @Test func truthyNonEmptyString() {
        #expect(MarkdownRuleExpr.truthy("x").evaluate(state: ["x": .string("hello")]) == true)
    }

    @Test func truthyBoolTrue() {
        #expect(MarkdownRuleExpr.truthy("x").evaluate(state: ["x": .bool(true)]) == true)
    }

    @Test func truthyBoolFalse() {
        #expect(MarkdownRuleExpr.truthy("x").evaluate(state: ["x": .bool(false)]) == false)
    }

    @Test func truthyNonEmptyArray() {
        #expect(MarkdownRuleExpr.truthy("x").evaluate(state: ["x": .array(["a"])]) == true)
    }

    @Test func truthyEmptyArray() {
        #expect(MarkdownRuleExpr.truthy("x").evaluate(state: ["x": .array([])]) == false)
    }

    @Test func truthyNumber() {
        #expect(MarkdownRuleExpr.truthy("x").evaluate(state: ["x": .number(0)]) == true)
    }

    // MARK: NOT — mirrors `fails-if: !field` usage

    @Test func notTruthyFlipsTrue() {
        #expect(MarkdownRuleExpr.not(.truthy("x")).evaluate(state: ["x": .string("yes")]) == false)
    }

    @Test func notTruthyFlipsFalse() {
        #expect(MarkdownRuleExpr.not(.truthy("x")).evaluate(state: [:]) == true)
    }

    // MARK: Equals

    @Test func equalsStringMatch() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "abc").evaluate(state: ["f": .string("abc")]) == true)
    }

    @Test func equalsStringMismatch() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "abc").evaluate(state: ["f": .string("xyz")]) == false)
    }

    @Test func equalsBoolTrue() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "true").evaluate(state: ["f": .bool(true)]) == true)
    }

    @Test func equalsBoolFalseMismatch() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "true").evaluate(state: ["f": .bool(false)]) == false)
    }

    @Test func equalsIntegerNumber() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "42").evaluate(state: ["f": .number(42)]) == true)
    }

    @Test func equalsMissingField() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "x").evaluate(state: [:]) == false)
    }

    // MARK: NotEquals

    @Test func notEqualsStringMismatch() {
        #expect(MarkdownRuleExpr.notEquals(field: "f", value: "abc").evaluate(state: ["f": .string("xyz")]) == true)
    }

    @Test func notEqualsStringMatch() {
        #expect(MarkdownRuleExpr.notEquals(field: "f", value: "abc").evaluate(state: ["f": .string("abc")]) == false)
    }

    @Test func notEqualsMissingField() {
        #expect(MarkdownRuleExpr.notEquals(field: "f", value: "x").evaluate(state: [:]) == true)
    }

    // MARK: InSet

    @Test func inSetContains() {
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["a", "b", "c"]).evaluate(state: ["f": .string("b")]) == true)
    }

    @Test func inSetNotContains() {
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["a", "b"]).evaluate(state: ["f": .string("z")]) == false)
    }

    @Test func inSetNonString() {
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["a"]).evaluate(state: ["f": .bool(true)]) == false)
    }

    // MARK: NotInSet

    @Test func notInSetNotContains() {
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["a", "b"]).evaluate(state: ["f": .string("z")]) == true)
    }

    @Test func notInSetContains() {
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["a", "b"]).evaluate(state: ["f": .string("a")]) == false)
    }

    @Test func notInSetMissing() {
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["a"]).evaluate(state: [:]) == true)
    }

    // MARK: Regex

    @Test func regexMatchHits() {
        #expect(MarkdownRuleExpr.regexMatch(field: "f", pattern: "^\\d+$").evaluate(state: ["f": .string("123")]) == true)
    }

    @Test func regexMatchMisses() {
        #expect(MarkdownRuleExpr.regexMatch(field: "f", pattern: "^\\d+$").evaluate(state: ["f": .string("abc")]) == false)
    }

    @Test func regexMatchNonString() {
        #expect(MarkdownRuleExpr.regexMatch(field: "f", pattern: ".").evaluate(state: ["f": .bool(true)]) == false)
    }

    @Test func regexNotMatchMisses() {
        #expect(MarkdownRuleExpr.regexNotMatch(field: "f", pattern: "^\\d+$").evaluate(state: ["f": .string("abc")]) == true)
    }

    @Test func regexNotMatchHits() {
        #expect(MarkdownRuleExpr.regexNotMatch(field: "f", pattern: "^\\d+$").evaluate(state: ["f": .string("123")]) == false)
    }

    @Test func regexNotMatchMissing() {
        // Missing field returns false — the required rule owns the nil/empty case.
        #expect(MarkdownRuleExpr.regexNotMatch(field: "f", pattern: ".").evaluate(state: [:]) == false)
    }

    // MARK: Numeric

    @Test func numericLTBelow() {
        #expect(MarkdownRuleExpr.numericLT(field: "n", rhs: "10").evaluate(state: ["n": .number(5)]) == true)
    }

    @Test func numericLTAbove() {
        #expect(MarkdownRuleExpr.numericLT(field: "n", rhs: "10").evaluate(state: ["n": .number(15)]) == false)
    }

    @Test func numericGTAbove() {
        #expect(MarkdownRuleExpr.numericGT(field: "n", rhs: "10").evaluate(state: ["n": .number(15)]) == true)
    }

    @Test func numericGTBelow() {
        #expect(MarkdownRuleExpr.numericGT(field: "n", rhs: "10").evaluate(state: ["n": .number(5)]) == false)
    }

    @Test func numericLTEExact() {
        #expect(MarkdownRuleExpr.numericLTE(field: "n", rhs: "10").evaluate(state: ["n": .number(10)]) == true)
    }

    @Test func numericGTEExact() {
        #expect(MarkdownRuleExpr.numericGTE(field: "n", rhs: "10").evaluate(state: ["n": .number(10)]) == true)
    }

    @Test func numericFromStringValue() {
        #expect(MarkdownRuleExpr.numericLT(field: "n", rhs: "5").evaluate(state: ["n": .string("3")]) == true)
    }

    @Test func numericMissingField() {
        #expect(MarkdownRuleExpr.numericGT(field: "n", rhs: "0").evaluate(state: [:]) == false)
    }

    // MARK: Count

    @Test func countEQArrayMatch() {
        #expect(MarkdownRuleExpr.countEQ(field: "c", value: 2).evaluate(state: ["c": .array(["x", "y"])]) == true)
    }

    @Test func countEQArrayMismatch() {
        #expect(MarkdownRuleExpr.countEQ(field: "c", value: 3).evaluate(state: ["c": .array(["x"])]) == false)
    }

    @Test func countNEQ() {
        #expect(MarkdownRuleExpr.countNEQ(field: "c", value: 1).evaluate(state: ["c": .array(["x", "y"])]) == true)
    }

    @Test func countLT() {
        #expect(MarkdownRuleExpr.countLT(field: "c", value: 3).evaluate(state: ["c": .array(["x"])]) == true)
    }

    @Test func countGT() {
        #expect(MarkdownRuleExpr.countGT(field: "c", value: 1).evaluate(state: ["c": .array(["x", "y"])]) == true)
    }

    @Test func countLTE() {
        #expect(MarkdownRuleExpr.countLTE(field: "c", value: 2).evaluate(state: ["c": .array(["x", "y"])]) == true)
    }

    @Test func countGTE() {
        #expect(MarkdownRuleExpr.countGTE(field: "c", value: 1).evaluate(state: ["c": .array(["x"])]) == true)
    }

    @Test func countMissingEqualsZero() {
        #expect(MarkdownRuleExpr.countEQ(field: "c", value: 0).evaluate(state: [:]) == true)
    }

    @Test func countBoolTrue() {
        #expect(MarkdownRuleExpr.countGTE(field: "c", value: 1).evaluate(state: ["c": .bool(true)]) == true)
    }

    @Test func countBoolFalse() {
        #expect(MarkdownRuleExpr.countEQ(field: "c", value: 0).evaluate(state: ["c": .bool(false)]) == true)
    }

    @Test func countNonEmptyString() {
        #expect(MarkdownRuleExpr.countEQ(field: "c", value: 5).evaluate(state: ["c": .string("hello")]) == true)
    }

    @Test func countEmptyString() {
        #expect(MarkdownRuleExpr.countEQ(field: "c", value: 0).evaluate(state: ["c": .string("")]) == true)
    }

    // MARK: AND / OR

    @Test func andBothTrue() {
        let expr = MarkdownRuleExpr.and(.truthy("a"), .truthy("b"))
        #expect(expr.evaluate(state: ["a": .string("x"), "b": .string("y")]) == true)
    }

    @Test func andOneFalse() {
        let expr = MarkdownRuleExpr.and(.truthy("a"), .truthy("b"))
        #expect(expr.evaluate(state: ["a": .string("x"), "b": .string("")]) == false)
    }

    @Test func orOneTrue() {
        let expr = MarkdownRuleExpr.or(.truthy("a"), .truthy("b"))
        #expect(expr.evaluate(state: ["a": .string(""), "b": .string("y")]) == true)
    }

    @Test func orBothFalse() {
        let expr = MarkdownRuleExpr.or(.truthy("a"), .truthy("b"))
        #expect(expr.evaluate(state: [:]) == false)
    }
}

// MARK: - MarkdownRuleExprParser

@Suite("MarkdownRuleExprParser")
struct RuleExprParserTests {

    // MARK: Simple predicates

    @Test func parseTruthy() {
        #expect(MarkdownRuleExprParser.parse("field") == .truthy("field"))
    }

    @Test func parseEquals() {
        #expect(MarkdownRuleExprParser.parse("field=hello") == .equals(field: "field", value: "hello"))
    }

    @Test func parseNotEquals() {
        #expect(MarkdownRuleExprParser.parse("field!=hello") == .notEquals(field: "field", value: "hello"))
    }

    @Test func parseInSet() {
        #expect(MarkdownRuleExprParser.parse("field=[a,b,c]") == .inSet(field: "field", values: ["a", "b", "c"]))
    }

    @Test func parseNotInSet() {
        #expect(MarkdownRuleExprParser.parse("field!=[x,y]") == .notInSet(field: "field", values: ["x", "y"]))
    }

    @Test func parseRegexMatch() {
        #expect(MarkdownRuleExprParser.parse("code~=^\\d{5}$") == .regexMatch(field: "code", pattern: "^\\d{5}$"))
    }

    @Test func parseRegexNotMatch() {
        #expect(MarkdownRuleExprParser.parse("email~!=spam") == .regexNotMatch(field: "email", pattern: "spam"))
    }

    @Test func parseNumericLT() {
        #expect(MarkdownRuleExprParser.parse("age<18") == .numericLT(field: "age", rhs: "18"))
    }

    @Test func parseNumericGT() {
        #expect(MarkdownRuleExprParser.parse("age>65") == .numericGT(field: "age", rhs: "65"))
    }

    @Test func parseNumericLTE() {
        #expect(MarkdownRuleExprParser.parse("age<=17") == .numericLTE(field: "age", rhs: "17"))
    }

    @Test func parseNumericGTE() {
        #expect(MarkdownRuleExprParser.parse("age>=18") == .numericGTE(field: "age", rhs: "18"))
    }

    @Test func parseCountEQ() {
        #expect(MarkdownRuleExprParser.parse("items#=3") == .countEQ(field: "items", value: 3))
    }

    @Test func parseCountNEQ() {
        #expect(MarkdownRuleExprParser.parse("items#!=2") == .countNEQ(field: "items", value: 2))
    }

    @Test func parseCountLT() {
        #expect(MarkdownRuleExprParser.parse("items#<2") == .countLT(field: "items", value: 2))
    }

    @Test func parseCountGT() {
        #expect(MarkdownRuleExprParser.parse("items#>1") == .countGT(field: "items", value: 1))
    }

    @Test func parseCountLTE() {
        #expect(MarkdownRuleExprParser.parse("items#<=3") == .countLTE(field: "items", value: 3))
    }

    @Test func parseCountGTE() {
        #expect(MarkdownRuleExprParser.parse("items#>=2") == .countGTE(field: "items", value: 2))
    }

    // MARK: Unary NOT

    @Test func parseNotTruthy() {
        #expect(MarkdownRuleExprParser.parse("!field") == .not(.truthy("field")))
    }

    @Test func parseDoubleNot() {
        #expect(MarkdownRuleExprParser.parse("!!field") == .not(.not(.truthy("field"))))
    }

    @Test func parseNotWithPredicate() {
        #expect(MarkdownRuleExprParser.parse("!field=value") == .not(.equals(field: "field", value: "value")))
    }

    // MARK: Compound expressions and precedence

    @Test func parseAnd() {
        #expect(MarkdownRuleExprParser.parse("a && b") == .and(.truthy("a"), .truthy("b")))
    }

    @Test func parseOr() {
        #expect(MarkdownRuleExprParser.parse("a || b") == .or(.truthy("a"), .truthy("b")))
    }

    @Test func andBindsTighterThanOr() {
        // a || b && c  ≡  a || (b && c)
        #expect(MarkdownRuleExprParser.parse("a || b && c") == .or(.truthy("a"), .and(.truthy("b"), .truthy("c"))))
    }

    @Test func notBindsTighterThanAnd() {
        // !a && b  ≡  (!a) && b
        #expect(MarkdownRuleExprParser.parse("!a && b") == .and(.not(.truthy("a")), .truthy("b")))
    }

    @Test func parensOverridePrecedence() {
        // (a || b) && c
        #expect(MarkdownRuleExprParser.parse("(a || b) && c") == .and(.or(.truthy("a"), .truthy("b")), .truthy("c")))
    }

    @Test func chainedAndIsLeftAssociative() {
        // a && b && c  ≡  (a && b) && c
        #expect(MarkdownRuleExprParser.parse("a && b && c") == .and(.and(.truthy("a"), .truthy("b")), .truthy("c")))
    }

    @Test func emptyInputReturnsNil() {
        #expect(MarkdownRuleExprParser.parse("") == nil)
    }
}

// MARK: - Input Validation Parsing

@MainActor
private func parseInputsFromMarkdown(_ markdown: String) -> [MarkdownInput] {
    let parser = MarkdownSAXParser(markdown: markdown)
    let accumulator = MarkdownUIAccumulator()
    parser.delegate = accumulator
    parser.parse()
    var inputs: [MarkdownInput] = []
    for block in accumulator.UIBlocks {
        if case .input(let input, _) = block {
            inputs.append(input)
        }
    }
    return inputs
}

@Suite("Input Validation — parser integration")
@MainActor
struct InputValidationHandlerTests {

    @Test func singleRequiredRuleRegistered() {
        let inputs = parseInputsFromMarkdown("""
        ??? name
        required: Name is required.
        ???
        """)
        #expect(inputs.count == 1)
        #expect(inputs[0].id == "name")
        #expect(inputs[0].validationRules.count == 1)
        #expect(inputs[0].validationRules[0].errorMessage == "Name is required.")
        #expect(inputs[0].validationRules[0].failsIf == .not(.truthy("name")))
    }

    @Test func multipleRulesInDocumentOrder() {
        let inputs = parseInputsFromMarkdown("""
        ??? bio
        required: Bio is required.
        rule: length < 10 -> "Must be at least 10 characters."
        rule: length > 200 -> "Must be under 200 characters."
        ???
        """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 3)
        #expect(inputs[0].validationRules[0].errorMessage == "Bio is required.")
        #expect(inputs[0].validationRules[1].errorMessage == "Must be at least 10 characters.")
        #expect(inputs[0].validationRules[2].errorMessage == "Must be under 200 characters.")
    }

    @Test func shorthandRequiredAndRule() {
        let inputs = parseInputsFromMarkdown("""
        ??? email type:email required:"Email required" rule:"empty -> 'Empty'"
        """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 2)
        #expect(inputs[0].validationRules[0].errorMessage == "Email required")
    }

    @Test func crossFieldRuleParsed() {
        let inputs = parseInputsFromMarkdown("""
        ??? confirmPassword
        rule: confirmPassword != password -> "Passwords must match"
        ???
        """)
        #expect(inputs.count == 1)
        #expect(inputs[0].validationRules.count == 1)
        #expect(inputs[0].validationRules[0].errorMessage == "Passwords must match")
    }
}

// MARK: - Validate Logic

private func validateInputs(
    variables: [String],
    inputs: [MarkdownInput],
    values: [String: MarkdownVariable]
) -> [String: String] {
    let targetInputs: [MarkdownInput]
    if variables.isEmpty {
        targetInputs = inputs
    } else {
        let varSet = Set(variables)
        targetInputs = inputs.filter { varSet.contains($0.id) || varSet.contains($0.inputId) }
    }

    var errors: [String: String] = [:]
    for input in targetInputs {
        let errKey = input.inputId
        guard errors[errKey] == nil else { continue }
        for rule in input.validationRules {
            if rule.failsIf.evaluate(state: values) {
                errors[errKey] = rule.errorMessage
                break
            }
        }
    }
    return errors
}

@Suite("Input Validation Logic")
struct InputValidationLogicTests {

    private func makeInput(
        id: String,
        rules: [MarkdownInputValidationRule]
    ) -> MarkdownInput {
        MarkdownInput(
            id: id,
            typeOf: .text(TextConfig(widget: .text(valueType: .string, isSecure: false, inputMask: nil), placeholder: nil)),
            validationRules: rules
        )
    }

    @Test func emptyVariablesValidatesAllInputs() {
        let rule = MarkdownInputValidationRule(failsIf: .not(.truthy("name")), errorMessage: "Name required.")
        let input = makeInput(id: "name", rules: [rule])
        let errors = validateInputs(variables: [], inputs: [input], values: [:])
        #expect(errors["name"] == "Name required.")
    }

    @Test func singleRuleFailsWhenConditionMet() {
        let rule = MarkdownInputValidationRule(failsIf: .not(.truthy("name")), errorMessage: "Name required.")
        let input = makeInput(id: "name", rules: [rule])
        let errors = validateInputs(variables: ["name"], inputs: [input], values: [:])
        #expect(errors["name"] == "Name required.")
    }

    @Test func singleRulePassesWhenConditionNotMet() {
        let rule = MarkdownInputValidationRule(failsIf: .not(.truthy("name")), errorMessage: "Name required.")
        let input = makeInput(id: "name", rules: [rule])
        let errors = validateInputs(variables: ["name"], inputs: [input], values: ["name": .string("Alice")])
        #expect(errors.isEmpty)
    }

    @Test func multipleRulesFirstFailingRuleWins() {
        let r1 = MarkdownInputValidationRule(failsIf: .not(.truthy("name")), errorMessage: "First error.")
        let r2 = MarkdownInputValidationRule(failsIf: .not(.truthy("name")), errorMessage: "Second error.")
        let input = makeInput(id: "name", rules: [r1, r2])
        let errors = validateInputs(variables: ["name"], inputs: [input], values: [:])
        #expect(errors["name"] == "First error.")
    }

    @Test func inputOutsideScopeIgnoredWhenVariablesSpecified() {
        let rule = MarkdownInputValidationRule(failsIf: .not(.truthy("other")), errorMessage: "Other required.")
        let input = makeInput(id: "other", rules: [rule])
        let errors = validateInputs(variables: ["name"], inputs: [input], values: [:])
        #expect(errors.isEmpty)
    }

    @Test func noRulesReturnsNoErrors() {
        let input = makeInput(id: "name", rules: [])
        #expect(validateInputs(variables: ["name"], inputs: [input], values: [:]).isEmpty)
    }
}

// MARK: - MarkdownVariable Type Coverage

@Suite("MarkdownRuleExpr — MarkdownVariable type coverage")
struct RuleExprVariableTypeCoverageTests {

    // MARK: equals — all variable types

    @Test func equalsArrayContainsValue() {
        // array field acts as a set; equals is true when the value is a member
        #expect(MarkdownRuleExpr.equals(field: "f", value: "b")
            .evaluate(state: ["f": .array(["a", "b", "c"])]) == true)
    }

    @Test func equalsArrayNotContainsValue() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "z")
            .evaluate(state: ["f": .array(["a", "b"])]) == false)
    }

    @Test func equalsEmptyArrayAlwaysFalse() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "a")
            .evaluate(state: ["f": .array([])]) == false)
    }

    @Test func equalsBoolFalseMatchesFalseString() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "false")
            .evaluate(state: ["f": .bool(false)]) == true)
    }

    @Test func equalsBoolFalseMismatchesTrueString() {
        #expect(MarkdownRuleExpr.equals(field: "f", value: "true")
            .evaluate(state: ["f": .bool(false)]) == false)
    }

    @Test func equalsNumberDecimalString() {
        // fractional number must match the full Double string form
        #expect(MarkdownRuleExpr.equals(field: "f", value: "3.14")
            .evaluate(state: ["f": .number(3.14)]) == true)
    }

    // MARK: notEquals — all variable types

    @Test func notEqualsBoolTrue() {
        // bool(true) != "false" → true
        #expect(MarkdownRuleExpr.notEquals(field: "f", value: "false")
            .evaluate(state: ["f": .bool(true)]) == true)
    }

    @Test func notEqualsBoolFalseMatchesFalse() {
        // bool(false) != "false" → false
        #expect(MarkdownRuleExpr.notEquals(field: "f", value: "false")
            .evaluate(state: ["f": .bool(false)]) == false)
    }

    @Test func notEqualsNumberMismatch() {
        #expect(MarkdownRuleExpr.notEquals(field: "f", value: "10")
            .evaluate(state: ["f": .number(99)]) == true)
    }

    @Test func notEqualsNumberMatch() {
        #expect(MarkdownRuleExpr.notEquals(field: "f", value: "99")
            .evaluate(state: ["f": .number(99)]) == false)
    }

    @Test func notEqualsArrayAlwaysTrue() {
        // array field has no single-value equality; notEquals always true
        #expect(MarkdownRuleExpr.notEquals(field: "f", value: "a")
            .evaluate(state: ["f": .array(["a", "b"])]) == true)
    }

    // MARK: inSet — array field (intersection semantics)

    @Test func inSetArrayOneMatchInSet() {
        // one of the array's values is in the set → true
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["filterJohn", "filterJane"])
            .evaluate(state: ["f": .array(["filterJohn", "filterAlex"])]) == true)
    }

    @Test func inSetArrayNoMatchInSet() {
        // none of the array's values are in the set → false
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["filterJohn", "filterJane"])
            .evaluate(state: ["f": .array(["filterAlex", "filterSam"])]) == false)
    }

    @Test func inSetArrayAllMatchInSet() {
        // all array values are in the set → true
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["a", "b", "c"])
            .evaluate(state: ["f": .array(["a", "b"])]) == true)
    }

    @Test func inSetEmptyArrayAlwaysFalse() {
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["a", "b"])
            .evaluate(state: ["f": .array([])]) == false)
    }

    @Test func inSetMissingFieldReturnsFalse() {
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["a"])
            .evaluate(state: [:]) == false)
    }

    @Test func inSetBoolFieldReturnsFalse() {
        // bool is not matched by inSet (only string and array are)
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["true"])
            .evaluate(state: ["f": .bool(true)]) == false)
    }

    @Test func inSetNumberFieldReturnsFalse() {
        #expect(MarkdownRuleExpr.inSet(field: "f", values: ["42"])
            .evaluate(state: ["f": .number(42)]) == false)
    }

    // MARK: notInSet — array field (no-intersection semantics)

    @Test func notInSetArrayHasOverlapReturnsFalse() {
        // one of the array's values is in the set → notInSet is false
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["filterJohn", "filterJane"])
            .evaluate(state: ["f": .array(["filterJohn", "filterAlex"])]) == false)
    }

    @Test func notInSetArrayNoOverlapReturnsTrue() {
        // none of the array's values are in the set → notInSet is true
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["filterJohn", "filterJane"])
            .evaluate(state: ["f": .array(["filterAlex", "filterSam"])]) == true)
    }

    @Test func notInSetEmptyArrayReturnsTrue() {
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["a"])
            .evaluate(state: ["f": .array([])]) == true)
    }

    @Test func notInSetBoolTrueInSet() {
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["true"])
            .evaluate(state: ["f": .bool(true)]) == false)
    }

    @Test func notInSetBoolFalseNotInSet() {
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["true"])
            .evaluate(state: ["f": .bool(false)]) == true)
    }

    @Test func notInSetNumberInSet() {
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["42"])
            .evaluate(state: ["f": .number(42)]) == false)
    }

    @Test func notInSetNumberNotInSet() {
        #expect(MarkdownRuleExpr.notInSet(field: "f", values: ["42"])
            .evaluate(state: ["f": .number(99)]) == true)
    }

    // MARK: truthy — number edge case

    @Test func truthyZeroNumberIsTrue() {
        // number(0) is truthy regardless of value — it's present
        #expect(MarkdownRuleExpr.truthy("f").evaluate(state: ["f": .number(0)]) == true)
    }

    // MARK: Compound — conditional album-filter pattern

    @Test func inSetAlbumFilterSimulatesConditionalTrue() {
        // Mirrors: ||| albumFilter=[filterJohn,filterJane]
        // albumFilter is an array (checkbox group); John is selected → visible
        let expr = MarkdownRuleExpr.inSet(field: "albumFilter", values: ["filterJohn", "filterJane"])
        let state: [String: MarkdownVariable] = ["albumFilter": .array(["filterJohn", "filterAlex"])]
        #expect(expr.evaluate(state: state) == true)
    }

    @Test func inSetAlbumFilterSimulatesConditionalFalse() {
        // Alex and Sam are selected but album requires John or Jane → hidden
        let expr = MarkdownRuleExpr.inSet(field: "albumFilter", values: ["filterJohn", "filterJane"])
        let state: [String: MarkdownVariable] = ["albumFilter": .array(["filterAlex", "filterSam"])]
        #expect(expr.evaluate(state: state) == false)
    }

    @Test func inSetAllFourFiltersShowsForAnySelection() {
        // ||| albumFilter=[filterJohn,filterJane,filterAlex,filterSam]
        // Any selection should show this album
        let expr = MarkdownRuleExpr.inSet(
            field: "albumFilter",
            values: ["filterJohn", "filterJane", "filterAlex", "filterSam"]
        )
        #expect(expr.evaluate(state: ["albumFilter": .array(["filterSam"])]) == true)
        #expect(expr.evaluate(state: ["albumFilter": .array([])]) == false)
    }
}

// MARK: - Task 1: Interpolation Style Disambiguation

@Suite("Interpolation Style Disambiguation")
struct InterpolationStyleTests {

    // splitInterpolationPipes helper

    @Test func splitPipesBasic() {
        let segs = splitInterpolationPipes("key|fallback|format")
        #expect(segs == ["key", "fallback", "format"])
    }

    @Test func splitPipesEscapedPipeInFallback() {
        let segs = splitInterpolationPipes("msg|contact: Bob\\|Alice")
        #expect(segs.count == 2)
        #expect(segs[1] == "contact: Bob|Alice")
    }

    @Test func splitPipesNoEscapedPipe() {
        let segs = splitInterpolationPipes("key")
        #expect(segs == ["key"])
    }

    @Test func splitPipesEscapedPipeAtEnd() {
        let segs = splitInterpolationPipes("key|end\\|")
        #expect(segs.count == 2)
        #expect(segs[1] == "end|")
    }

    // extractInterpolationStyleBlock helper

    @Test func styleBlockDetected() {
        let (core, style) = extractInterpolationStyleBlock(from: "count}{blue}")
        #expect(core == "count")
        #expect(style == "blue")
    }

    @Test func styleBlockWithFontAndColor() {
        let (core, style) = extractInterpolationStyleBlock(from: "key|fallback}{.bold,red}")
        #expect(core == "key|fallback")
        #expect(style == ".bold,red")
    }

    @Test func styleBlockAbsent() {
        let (core, style) = extractInterpolationStyleBlock(from: "count:blue")
        #expect(core == "count:blue")
        #expect(style == nil)
    }

    @Test func styleBlockRequiresPrecedingCloseBrace() {
        // "key{style}" — no preceding } before {style} → not a style block
        let (core, style) = extractInterpolationStyleBlock(from: "key{style}")
        #expect(core == "key{style}")
        #expect(style == nil)
    }

    // SAX-level: brace-block style produces correct key (not "count:blue")

    @Test func braceBlockStyleKeyIsCount() {
        let events = saxEvents(for: "{{count}{blue}}")
        let interp = events.compactMap { event -> MarkdownTag? in
            if case .startElement(let tag) = event, case .interpolation = tag { return tag }
            return nil
        }.first
        guard case .interpolation(let key, _, _, _, let color) = interp else {
            #expect(Bool(false), "No interpolation tag found")
            return
        }
        #expect(key == "count")
        #expect(color != nil)
    }

    @Test func legacyColonDotStyleStillWorks() {
        // {{count:.bold}} — legacy ":." heuristic should still set font
        let events = saxEvents(for: "{{count:.bold}}")
        let interp = events.compactMap { event -> MarkdownTag? in
            if case .startElement(let tag) = event, case .interpolation = tag { return tag }
            return nil
        }.first
        guard case .interpolation(let key, _, _, let font, _) = interp else {
            #expect(Bool(false), "No interpolation tag found")
            return
        }
        #expect(key == "count")
        #expect(font != nil)
    }

    @Test func bareBareColorKeyColonBlueIsEntireKey() {
        // {{count:blue}} with no dot — old behavior: count:blue was the key (bug).
        // New behavior: ":." heuristic requires dot, so "count:blue" is the key (unchanged for now).
        // This test documents the behavior without the brace-block notation.
        let events = saxEvents(for: "{{count:blue}}")
        let interp = events.compactMap { event -> MarkdownTag? in
            if case .startElement(let tag) = event, case .interpolation = tag { return tag }
            return nil
        }.first
        // Without brace-block: count:blue has no dot after colon → treated as whole key
        guard case .interpolation(let key, _, _, _, _) = interp else {
            #expect(Bool(false), "No interpolation tag found")
            return
        }
        #expect(key == "count:blue")
    }

    @Test func fourthPipeIsStyle() {
        let events = saxEvents(for: "{{key|fallback|format|red}}")
        let interp = events.compactMap { event -> MarkdownTag? in
            if case .startElement(let tag) = event, case .interpolation = tag { return tag }
            return nil
        }.first
        guard case .interpolation(let key, let fallback, let format, _, let color) = interp else {
            #expect(Bool(false), "No interpolation tag found")
            return
        }
        #expect(key == "key")
        #expect(fallback == "fallback")
        #expect(format == "format")
        #expect(color != nil)
    }

    // String.resolvingInterpolations with new style support

    @Test func stringResolvingStripsStyleBlock() {
        let result = "{{status}{red}}".resolvingInterpolations(state: ["status": .string("OK")])
        #expect(result == "OK")
    }

    @Test func stringResolvingFourthPipeStripped() {
        let result = "{{name|||bold}}".resolvingInterpolations(state: ["name": .string("Alice")])
        #expect(result == "Alice")
    }

    @Test func stringResolvingEscapedPipeInFallback() {
        let result = "{{msg|Bob\\|Alice}}".resolvingInterpolations(state: [:])
        #expect(result == "Bob|Alice")
    }
}

// MARK: - Task 2: Brace Escaping

@Suite("Brace Escaping")
struct BraceEscapeTests {

    @Test func backslashOpenBraceEmitsLiteralBrace() {
        // \{ emits one literal '{' and does NOT open an interpolation or custom style
        let events = saxEvents(for: "\\{text}")
        #expect(events.contains(.characters("{text}")))
        let hasInterp = events.contains(where: {
            if case .startElement(.interpolation) = $0 { return true }
            return false
        })
        #expect(!hasInterp)
    }

    @Test func backslashDoubleBraceIsLiteralFirstBrace() {
        // \{{key}} — first { is escaped, resulting in literal '{key}}'
        let events = saxEvents(for: "\\{{key}}")
        // Should not produce an interpolation tag
        let hasInterp = events.contains(where: {
            if case .startElement(.interpolation) = $0 { return true }
            return false
        })
        #expect(!hasInterp)
        // The literal { should appear in the text
        let allText = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
            .joined()
        #expect(allText.contains("{"))
    }
}

// MARK: - Task 3: $loop Namespace and Iterator Aliasing

private func parseRecords(_ markdown: String) -> [String: [[String: MarkdownVariable]]] {
    let parser = MarkdownSAXParser(markdown: markdown)
    let recorder = SAXEventRecorder()
    parser.delegate = recorder
    parser.parse()
    return parser.parsedRecords
}

@Suite("$loop Namespace and Iterator Aliasing")
struct LoopNamespaceTests {

    @Test func loopExpandsWithAliasedFields() {
        let md = """
        @albums([
          {"title": "Abbey Road", "artist": "Beatles"},
          {"title": "Thriller", "artist": "Jackson"}
        ])

        ~~~ albums as album
        {{album.title}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        #expect(texts.contains("Abbey Road"))
        #expect(texts.contains("Thriller"))
    }

    @Test func loopExpandsWithoutAliasBackwardCompat() {
        let md = """
        @songs([
          {"name": "Yellow Submarine"},
          {"name": "Let It Be"}
        ])

        ~~~ songs
        {{name}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        #expect(texts.contains("Yellow Submarine"))
        #expect(texts.contains("Let It Be"))
    }

    @Test func loopIndexIsZeroBased() {
        let md = """
        @items([
          {"name": "First"}
        ])

        ~~~ items as item
        {{$loop.index}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        #expect(texts.contains("0"))
    }

    @Test func loopIndex1IsOneBased() {
        let md = """
        @items([
          {"name": "Only"}
        ])

        ~~~ items as item
        {{$loop.index1}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        #expect(texts.contains("1"))
    }

    @Test func loopCountIsTotal() {
        let md = """
        @items([
          {"name": "A"},
          {"name": "B"},
          {"name": "C"}
        ])

        ~~~ items as item
        {{$loop.count}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        #expect(texts.filter { $0 == "3" }.count >= 1)
    }

    @Test func underscoreIndexIsNotResolved() {
        // _index is no longer a valid loop variable — {{_index}} does not produce "0"
        let md = """
        @items([
          {"name": "Only"}
        ])

        ~~~ items
        {{_index}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        #expect(!texts.contains("0"))
    }

    @Test func loopScopedExpressionWithDollarSign() {
        // $loop.index%2=0 should be recognized as loop-scoped and evaluated at expansion time
        // (not passed through as a runtime conditional)
        let md = """
        @rows([
          {"val": "A"},
          {"val": "B"},
          {"val": "C"}
        ])

        ~~~ rows as row
        ||| $loop.index%2=0
        even:{{row.val}}
        |||
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        // Even indices are 0, 2 → "A" and "C" appear; "B" (index 1) is filtered
        #expect(texts.joined().contains("A"))
        #expect(texts.joined().contains("C"))
        #expect(!texts.joined().contains("even:B"))
    }

    @Test func referencedFieldsLoopBuiltins() {
        let expr = MarkdownRuleExprParser.parse("$loop.index%2=0")
        let fields = expr?.referencedFields()
        #expect(fields == ["$loop.index"])
    }

    @Test func referencedFieldsMixed() {
        let expr = MarkdownRuleExprParser.parse("$loop.index%2=0 && someField=abc")
        let fields = expr?.referencedFields()
        #expect(fields?.contains("$loop.index") == true)
        #expect(fields?.contains("someField") == true)
    }

    @Test func dotNotationFieldParsed() {
        // album.title should parse as a single field token
        let expr = MarkdownRuleExprParser.parse("album.title=yes")
        #expect(expr == .equals(field: "album.title", value: "yes"))
    }

    @Test func loopIsFirstTrueForFirstRecord() {
        let md = """
        @items([
          {"name": "A"},
          {"name": "B"}
        ])

        ~~~ items as item
        {{$loop.isFirst}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        // First iteration: isFirst = true; second: false
        #expect(texts.contains("true"))
        #expect(texts.contains("false"))
    }

    @Test func loopIsLastTrueForLastRecord() {
        let md = """
        @items([
          {"name": "A"},
          {"name": "B"}
        ])

        ~~~ items as item
        {{$loop.isLast}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        // Last iteration: isLast = true; first: false
        #expect(texts.contains("true"))
        #expect(texts.contains("false"))
    }

    @Test func loopIsEvenAndIsOdd() {
        let md = """
        @items([
          {"name": "A"},
          {"name": "B"},
          {"name": "C"}
        ])

        ~~~ items as item
        e:{{$loop.isEven}} o:{{$loop.isOdd}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }.joined()
        // index 0 (A): isEven=true, isOdd=false
        // index 1 (B): isEven=false, isOdd=true
        #expect(texts.contains("e:true"))
        #expect(texts.contains("e:false"))
        #expect(texts.contains("o:true"))
        #expect(texts.contains("o:false"))
    }

    @Test func underscoreCountIsNotResolved() {
        // _count is no longer a valid loop variable — {{_count}} does not produce "2"
        let md = """
        @items([
          {"name": "A"},
          {"name": "B"}
        ])

        ~~~ items
        {{_count}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        #expect(!texts.contains("2"))
    }
}

// MARK: - Task 4: Group Header/Divider Disambiguation

@Suite("Group Header/Divider Disambiguation")
struct GroupDividerDisambiguationTests {

    @Test func dashWithoutAttributesConsumedAsHeaderTerminator() {
        // :::g with no attributes → --- is a header terminator; no divider
        let events = saxEvents(for: ":::g\n---\nContent\n:::")
        #expect(!events.contains(.startElement(.divider)))
        #expect(events.contains(.startElement(.paragraph)))
    }

    @Test func dashInBodyProducesDivider() {
        // --- after content inside a group body acts as a divider
        let events = saxEvents(for: ":::g\nText 1\n---\nText 2\n:::")
        #expect(events.contains(.startElement(.divider)))
    }

    @Test func dashWithStyleAttributeConsumedAsHeaderTerminator() {
        let events = saxEvents(for: ":::g\nstyle: row\n---\nText\n:::")
        #expect(!events.contains(.startElement(.divider)))
    }

    @Test func tripleAsteriskInsideGroupIsAlwaysDivider() {
        // *** falls through GroupHandler and is always a divider
        let events = saxEvents(for: ":::g\n***\n:::")
        #expect(events.contains(.startElement(.divider)))
    }

    @Test func bareTripleDashOutsideGroupIsDivider() {
        #expect(saxEvents(for: "---") == [
            .startDocument,
            .startElement(.divider), .endElement(.divider),
            .endDocument
        ])
    }
}

// MARK: - Task 5: Modulo Operator

@Suite("Modulo Operator")
struct ModuloOperatorTests {

    @Test func parseModuloEquals() {
        #expect(MarkdownRuleExprParser.parse("field%3=0") == .moduloEquals(field: "field", mod: 3, value: 0))
    }

    @Test func parseModuloNotEquals() {
        #expect(MarkdownRuleExprParser.parse("field%2!=0") == .moduloNotEquals(field: "field", mod: 2, value: 0))
    }

    @Test func evaluateModuloEqualsTrue() {
        #expect(MarkdownRuleExpr.moduloEquals(field: "n", mod: 3, value: 0)
            .evaluate(state: ["n": .number(9)]) == true)
    }

    @Test func evaluateModuloEqualsFalse() {
        #expect(MarkdownRuleExpr.moduloEquals(field: "n", mod: 3, value: 0)
            .evaluate(state: ["n": .number(7)]) == false)
    }

    @Test func evaluateModuloNotEqualsTrue() {
        #expect(MarkdownRuleExpr.moduloNotEquals(field: "n", mod: 2, value: 0)
            .evaluate(state: ["n": .number(3)]) == true)
    }

    @Test func evaluateModuloNotEqualsFalse() {
        #expect(MarkdownRuleExpr.moduloNotEquals(field: "n", mod: 2, value: 0)
            .evaluate(state: ["n": .number(4)]) == false)
    }

    @Test func evaluateModuloMissingFieldEquals() {
        #expect(MarkdownRuleExpr.moduloEquals(field: "n", mod: 2, value: 0)
            .evaluate(state: [:]) == false)
    }

    @Test func evaluateModuloMissingFieldNotEquals() {
        #expect(MarkdownRuleExpr.moduloNotEquals(field: "n", mod: 2, value: 0)
            .evaluate(state: [:]) == true)
    }

    @Test func evaluateModuloZeroDivisorEquals() {
        // mod 0 is undefined → always false
        #expect(MarkdownRuleExpr.moduloEquals(field: "n", mod: 0, value: 0)
            .evaluate(state: ["n": .number(5)]) == false)
    }

    @Test func loopIndexModuloParseRoundTrip() {
        // $loop.index%2=0 round-trips through parse + evaluate
        let expr = MarkdownRuleExprParser.parse("$loop.index%2=0")
        #expect(expr == .moduloEquals(field: "$loop.index", mod: 2, value: 0))
        #expect(expr?.evaluate(state: ["$loop.index": .number(4)]) == true)
        #expect(expr?.evaluate(state: ["$loop.index": .number(3)]) == false)
    }

    @Test func crossFieldModuloInCompoundExpression() {
        // $loop.index%2=0 && $loop.index%3=0 → true for multiples of 6 (LCM)
        let expr = MarkdownRuleExprParser.parse("$loop.index%2=0 && $loop.index%3=0")
        let state6: [String: MarkdownVariable] = ["$loop.index": .number(6)]
        let state5: [String: MarkdownVariable] = ["$loop.index": .number(5)]
        #expect(expr?.evaluate(state: state6) == true)
        #expect(expr?.evaluate(state: state5) == false)
    }
}

// MARK: - Task 6: Data Variable Array and Object Binding Support

@Suite("Data Variable Array Binding Support")
struct DataVariableArrayBindingTests {

    @Test func basicJsonArrayParsed() {
        let md = """
        @albums([{"id":"1","title":"Abbey Road"}])
        """
        let records = parseRecords(md)
        let albums = records["albums"]
        #expect(albums?.count == 1)
        #expect(albums?[0]["title"] == .string("Abbey Road"))
        #expect(albums?[0]["id"] == .string("1"))
    }

    @Test func multipleRecordsParsed() {
        let md = """
        @songs([{"name":"Song A"},{"name":"Song B"},{"name":"Song C"}])
        """
        let records = parseRecords(md)
        let songs = records["songs"]
        #expect(songs?.count == 3)
        #expect(songs?[0]["name"] == .string("Song A"))
        #expect(songs?[2]["name"] == .string("Song C"))
    }

    @Test func nestedObjectFlattened() {
        let md = """
        @artists([{"id":"1","info":{"name":"Beatles","country":"UK"}}])
        """
        let records = parseRecords(md)
        let artists = records["artists"]
        #expect(artists?[0]["info.name"] == .string("Beatles"))
        #expect(artists?[0]["info.country"] == .string("UK"))
    }

    @Test func deeplyNestedObjectFlattened() {
        let md = """
        @data([{"a":{"b":{"c":"deep"}}}])
        """
        let records = parseRecords(md)
        #expect(records["data"]?[0]["a.b.c"] == .string("deep"))
    }

    @Test func arrayFieldStoredAsArray() {
        let md = """
        @albums([{"id":"1","tags":["rock","classic"]}])
        """
        let records = parseRecords(md)
        #expect(records["albums"]?[0]["tags"] == .array(["rock", "classic"]))
    }

    @Test func boolFieldStoredAsBool() {
        let md = """
        @items([{"id":"1","active":true,"deleted":false}])
        """
        let records = parseRecords(md)
        #expect(records["items"]?[0]["active"] == .bool(true))
        #expect(records["items"]?[0]["deleted"] == .bool(false))
    }

    @Test func numberFieldStoredAsNumber() {
        let md = """
        @products([{"id":"1","price":9.99,"qty":42}])
        """
        let records = parseRecords(md)
        #expect(records["products"]?[0]["price"] == .number(9.99))
        #expect(records["products"]?[0]["qty"] == .number(42))
    }

    @Test func invalidJsonProducesNoRecords() {
        let md = """
        @bad({not valid json})
        """
        let records = parseRecords(md)
        // Invalid JSON → key absent (handler ignores it silently)
        #expect(records["bad"] == nil)
    }

    @Test func jsonDataAvailableInLoop() {
        let md = """
        @tracks([{"name":"Track 1"},{"name":"Track 2"}])

        ~~~ tracks as track
        {{track.name}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { if case .characters(let t) = $0 { return t } else { return nil } }
        #expect(texts.contains("Track 1"))
        #expect(texts.contains("Track 2"))
    }

    @Test func dataVariableNotTreatedAsCodeBlock() {
        let md = """
        @test([{"x":"1"}])
        """
        let events = saxEvents(for: md)
        let hasCodeBlock = events.contains(where: {
            if case .startElement(.codeBlock) = $0 { return true }
            return false
        })
        #expect(!hasCodeBlock)
    }

    @Test func rawJsonDataFencedBlockTreatedAsCodeBlock() {
        // ```json:data is no longer a special keyword and is handled as a normal code block
        let md = """
        ```json:data test
        [{"x":"1"}]
        ```
        """
        let events = saxEvents(for: md)
        let hasCodeBlock = events.contains(where: {
            if case .startElement(.codeBlock) = $0 { return true }
            return false
        })
        #expect(hasCodeBlock)
    }

    @Test func jsonArrayFieldInterpolatedAsInSetInLoopConditional() {
        let md = """
        @albums([{"title":"Abbey Road","lovedBy":["filterJohn","filterJane"]}])

        ~~~ albums as album
        ||| albumFilter={{album.lovedBy}}
        {{album.title}}
        |||
        ~~~
        """
        let events = saxEvents(for: md)
        let conditionals = events.compactMap { (event: SAXEventRecorder.Event) -> String? in
            if case .startElement(.conditional(_, let expr, _)) = event { return expr }
            return nil
        }
        #expect(conditionals.count == 1)
        #expect(conditionals[0] == "albumFilter=[filterJohn,filterJane]")

        let parsedExpr = MarkdownRuleExprParser.parse(conditionals[0])
        #expect(parsedExpr == .inSet(field: "albumFilter", values: ["filterJohn", "filterJane"]))

        // Evaluates true when John is selected
        #expect(parsedExpr?.evaluate(state: ["albumFilter": .array([.string("filterJohn")])]) == true)
        // Evaluates true when Jane is selected
        #expect(parsedExpr?.evaluate(state: ["albumFilter": .array([.string("filterJane")])]) == true)
        // Evaluates false when Alex is selected
        #expect(parsedExpr?.evaluate(state: ["albumFilter": .array([.string("filterAlex")])]) == false)
        // Evaluates false when nothing is selected
        #expect(parsedExpr?.evaluate(state: ["albumFilter": .array([])]) == false)
    }

    @Test func singleElementJsonArrayInterpolatedAsInSet() {
        let md = """
        @albums([{"title":"Nevermind","lovedBy":["filterJohn"]}])

        ~~~ albums as album
        ||| albumFilter={{album.lovedBy}}
        {{album.title}}
        |||
        ~~~
        """
        let events = saxEvents(for: md)
        let conditionals = events.compactMap { (event: SAXEventRecorder.Event) -> String? in
            if case .startElement(.conditional(_, let expr, _)) = event { return expr }
            return nil
        }
        #expect(conditionals.count == 1)
        #expect(conditionals[0] == "albumFilter=[filterJohn]")

        let parsedExpr = MarkdownRuleExprParser.parse(conditionals[0])
        #expect(parsedExpr == .inSet(field: "albumFilter", values: ["filterJohn"]))
        #expect(parsedExpr?.evaluate(state: ["albumFilter": .array([.string("filterJohn")])]) == true)
        #expect(parsedExpr?.evaluate(state: ["albumFilter": .array([.string("filterJane")])]) == false)
    }

    @Test func jsonArrayFieldFormattedAsListInTemplate() {
        let md = """
        @albums([{"title":"Abbey Road","lovedBy":["filterJohn","filterJane"]}])

        ~~~ albums as album
        Loved by: {{album.lovedBy||list}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { (event: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = event { return t }
            return nil
        }
        #expect(texts.contains { $0.contains("filterJohn, filterJane") })
    }

    @Test func inputsInsideLoopInsideGroup() {
        let md = """
        @members([
          {"id":"filterJohn","name":"John"},
          {"id":"filterJane","name":"Jane"}
        ])

        ::: filterMenu
        style: flow
        ---
        ~~~ members as member
        ??? {{member.id}}
        typeOf: selections
        group: albumFilter
        ---
        **{{member.name}}**
        ???
        ~~~
        :::
        """
        let events = saxEvents(for: md)
        let inputs = events.compactMap { (event: SAXEventRecorder.Event) -> MarkdownInput? in
            if case .startElement(.input(let input)) = event { return input }
            return nil
        }
        #expect(inputs.count == 2)
        #expect(inputs[0].id == "filterJohn")
        #expect(inputs[1].id == "filterJane")
    }
}

// MARK: - Data Variable JSON and Object Binding

@Suite("Data Variable JSON and Object Binding")
@MainActor
struct DataVariableJsonBindingTests {

    @Test func multilineJsonArrayInAtBinding() {
        let md = """
        @members([
          {"id": "john", "name": "John"},
          {"id": "jane", "name": "Jane"}
        ])

        ~~~ members as member
        {{member.name}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { (event: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = event { return t }
            return nil
        }
        #expect(texts.contains("John"))
        #expect(texts.contains("Jane"))
    }

    @Test func singleLineJsonObjectInAtBinding() {
        let md = """
        @user({"name": "Alice", "role": "Admin"})

        # Hello {{user.name}}
        Role: {{user.role}}
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(parser.parsedVariables["user.name"] == .string("Alice"))
        #expect(parser.parsedVariables["user.role"] == .string("Admin"))
        #expect(accumulator.parsedVariables["user.name"] == .string("Alice"))
        #expect(accumulator.parsedVariables["user.role"] == .string("Admin"))
    }

    @Test func multilineJsonObjectInAtBinding() {
        let md = """
        @profile({
          "name": "Bob",
          "settings": {
            "theme": "dark"
          }
        })
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(parser.parsedVariables["profile.name"] == .string("Bob"))
        #expect(parser.parsedVariables["profile.settings.theme"] == .string("dark"))
        #expect(accumulator.parsedVariables["profile.settings.theme"] == .string("dark"))
    }

    @Test func singleJsonObjectUsedInLoopAsScopedContext() {
        let md = """
        @user({"name": "Alice", "role": "Admin"})

        ~~~ user as u
        User: {{u.name}} ({{u.role}})
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { (event: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = event { return t }
            return nil
        }
        #expect(texts.contains { $0.contains("User: Alice (Admin)") })
    }


    @Test func backwardCompatibilityPrimitiveAtVariables() {
        let md = """
        @flag(true)
        @count(42)
        @tags([rock, jazz])
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(parser.parsedVariables["flag"] == .bool(true))
        #expect(parser.parsedVariables["count"] == .number(42))
        #expect(parser.parsedVariables["tags"] == .array(["rock", "jazz"]))
    }
}

// MARK: - Complex JSON Object Data Binding Tests

@Suite("Complex JSON Object Data Binding Tests")
@MainActor
struct ComplexJsonObjectDataBindingTests {

    @Test func deeplyNestedJsonObjectFlatteningAndInterpolation() {
        let md = """
        @company({
          "name": "Acme Innovations",
          "meta": {
            "founded": 2010,
            "active": true,
            "valuation": 45000000.5,
            "headquarters": {
              "city": "San Francisco",
              "geo": {
                "lat": 37.7749,
                "lng": -122.4194
              }
            }
          },
          "tags": ["tech", "ai", "hardware"]
        })

        # {{company.name}}
        Location: {{company.meta.headquarters.city}} ({{company.meta.headquarters.geo.lat}}, {{company.meta.headquarters.geo.lng}})
        Tags: {{company.tags||list}}
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(parser.parsedVariables["company.name"] == .string("Acme Innovations"))
        #expect(parser.parsedVariables["company.meta.founded"] == .number(2010))
        #expect(parser.parsedVariables["company.meta.active"] == .bool(true))
        #expect(parser.parsedVariables["company.meta.valuation"] == .number(45000000.5))
        #expect(parser.parsedVariables["company.meta.headquarters.city"] == .string("San Francisco"))
        #expect(parser.parsedVariables["company.meta.headquarters.geo.lat"] == .number(37.7749))
        #expect(parser.parsedVariables["company.meta.headquarters.geo.lng"] == .number(-122.4194))
        #expect(parser.parsedVariables["company.tags"] == .array(["tech", "ai", "hardware"]))

        // Check rendered text via resolved accumulator blocks
        let resolvedTexts = accumulator.UIBlocks.compactMap { block -> String? in
            switch block {
            case .paragraph(let attr):
                return String(attr.resolvingInterpolations(state: accumulator.parsedVariables).characters)
            case .header(_, let attr):
                return String(attr.resolvingInterpolations(state: accumulator.parsedVariables).characters)
            default:
                return nil
            }
        }
        #expect(resolvedTexts.contains { $0.contains("Acme Innovations") })
        #expect(resolvedTexts.contains { $0.contains("San Francisco (37.7749, -122.4194)") })
        #expect(resolvedTexts.contains { $0.contains("tech, ai, hardware") })
    }

    @Test func complexJsonObjectWithParenthesesAndQuotesInValues() {
        let md = """
        @product({
          "title": "Pro Model (Gen 2)",
          "summary": "Includes (3) cables & \\"Super\\" adapter, plus (1) dock",
          "specs": {
            "display": "6.1\\" (OLED)",
            "weight": "180g (approx)"
          }
        })

        Item: {{product.title}}
        Summary: {{product.summary}}
        Display: {{product.specs.display}}
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(parser.parsedVariables["product.title"] == .string("Pro Model (Gen 2)"))
        #expect(parser.parsedVariables["product.summary"] == .string("Includes (3) cables & \"Super\" adapter, plus (1) dock"))
        #expect(parser.parsedVariables["product.specs.display"] == .string("6.1\" (OLED)"))
        #expect(parser.parsedVariables["product.specs.weight"] == .string("180g (approx)"))
    }

    @Test func nestedObjectsInsideJsonArrayOfRecordsInLoops() {
        let md = """
        @projects([
          {
            "id": "p1",
            "name": "Apollo",
            "lead": {
              "name": "Armstrong",
              "role": "Commander"
            },
            "budget": {
              "total": 25000000,
              "currency": "USD"
            },
            "team": ["Buzz", "Michael"],
            "complete": true
          },
          {
            "id": "p2",
            "name": "Gemini",
            "lead": {
              "name": "Grissom",
              "role": "Pilot"
            },
            "budget": {
              "total": 12000000,
              "currency": "USD"
            },
            "team": ["John", "Ed"],
            "complete": false
          }
        ])

        ~~~ projects as p
        Project: {{p.name}}
        Lead: {{p.lead.name}} ({{p.lead.role}})
        Crew: {{p.team||list}}
        Budget: {{p.budget.total||number}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = e { return t }
            return nil
        }
        #expect(texts.contains { $0.contains("Project: Apollo") })
        #expect(texts.contains { $0.contains("Lead: Armstrong (Commander)") })
        #expect(texts.contains { $0.contains("Crew: Buzz, Michael") })
        #expect(texts.contains { $0.contains("Budget: 25,000,000") })

        #expect(texts.contains { $0.contains("Project: Gemini") })
        #expect(texts.contains { $0.contains("Lead: Grissom (Pilot)") })
        #expect(texts.contains { $0.contains("Crew: John, Ed") })
        #expect(texts.contains { $0.contains("Budget: 12,000,000") })
    }

    @Test func complexJsonObjectConditionalsEvaluation() {
        let md = """
        @user({
          "profile": {
            "tier": "enterprise",
            "score": 95,
            "verified": true
          },
          "features": ["auditLogs", "sso", "apiAccess"]
        })

        ||| user.profile.tier=enterprise
        Enterprise Portal Active
        |||
        ||| user.profile.verified=true
        Verified Badge
        |||
        ||| user.profile.score>=90
        High Trust Score
        |||
        ||| user.profile.tier=basic
        Basic User
        |||
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        // Evaluate expressions against parser.parsedVariables
        let tierExpr = MarkdownRuleExprParser.parse("user.profile.tier=enterprise")
        #expect(tierExpr?.evaluate(state: parser.parsedVariables) == true)

        let verifiedExpr = MarkdownRuleExprParser.parse("user.profile.verified=true")
        #expect(verifiedExpr?.evaluate(state: parser.parsedVariables) == true)

        let scoreExpr = MarkdownRuleExprParser.parse("user.profile.score>=90")
        #expect(scoreExpr?.evaluate(state: parser.parsedVariables) == true)

        let basicExpr = MarkdownRuleExprParser.parse("user.profile.tier=basic")
        #expect(basicExpr?.evaluate(state: parser.parsedVariables) == false)
    }

    @Test func multipleComplexObjectsAndArraysInSingleDocument() {
        let md = """
        @appConfig({
          "env": "production",
          "limits": {
            "maxUploadMb": 100
          }
        })

        @currentUser({
          "id": "u-101",
          "name": "Sarah Connor",
          "role": "Administrator"
        })

        @servers([
          {"host": "web-01", "region": "us-east", "load": 42},
          {"host": "web-02", "region": "eu-west", "load": 68}
        ])

        # App Status ({{appConfig.env}})
        Operator: {{currentUser.name}} ({{currentUser.role}})

        ~~~ servers as s
        Host: {{s.host}} in {{s.region}} (Load: {{s.load}}%)
        ~~~
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(parser.parsedVariables["appConfig.env"] == .string("production"))
        #expect(parser.parsedVariables["appConfig.limits.maxUploadMb"] == .number(100))
        #expect(parser.parsedVariables["currentUser.name"] == .string("Sarah Connor"))
        #expect(parser.parsedVariables["currentUser.role"] == .string("Administrator"))

        #expect(parser.parsedRecords["servers"]?.count == 2)
        #expect(parser.parsedRecords["servers"]?[0]["host"] == .string("web-01"))
        #expect(parser.parsedRecords["servers"]?[1]["host"] == .string("web-02"))

        // Check document-level blocks with resolved interpolations
        let docTexts = accumulator.UIBlocks.compactMap { block -> String? in
            switch block {
            case .paragraph(let attr):
                return String(attr.resolvingInterpolations(state: accumulator.parsedVariables).characters)
            case .header(_, let attr):
                return String(attr.resolvingInterpolations(state: accumulator.parsedVariables).characters)
            default:
                return nil
            }
        }
        #expect(docTexts.contains { $0.contains("App Status (production)") })
        #expect(docTexts.contains { $0.contains("Operator: Sarah Connor (Administrator)") })

        // Check loop-expanded characters from SAX events
        let events = saxEvents(for: md)
        let loopTexts = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = e { return t }
            return nil
        }
        #expect(loopTexts.contains { $0.contains("Host: web-01 in us-east (Load: 42%)") })
        #expect(loopTexts.contains { $0.contains("Host: web-02 in eu-west (Load: 68%)") })
    }

    @Test func complexJsonObjectScopedContextLoop() {
        let md = """
        @order({
          "id": "ord-992",
          "customer": {
            "name": "Bruce Wayne",
            "address": {
              "city": "Gotham",
              "zip": "10001"
            }
          },
          "pricing": {
            "subtotal": 150.00,
            "shipping": 0.00
          }
        })

        ~~~ order as o
        Order #{{o.id}} for {{o.customer.name}}
        Ship to: {{o.customer.address.city}}, {{o.customer.address.zip}}
        Subtotal: ${{o.pricing.subtotal}}
        ~~~
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = e { return t }
            return nil
        }
        #expect(texts.contains { $0.contains("Order #ord-992 for Bruce Wayne") })
        #expect(texts.contains { $0.contains("Ship to: Gotham, 10001") })
    }

    @Test func malformedComplexJsonHandledGracefully() {
        let md = """
        @broken({
          "unclosed": {
            "key": "value"
        )

        # Normal Document Header
        This paragraph parses properly.
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        // Invalid JSON produces no variables for that key
        #expect(parser.parsedVariables["broken.unclosed.key"] == nil)

        let events = saxEvents(for: md)
        let headers = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .startElement(.header(let lvl)) = e { return "\(lvl)" }
            return nil
        }
        #expect(headers.contains("1"))
    }
}

// MARK: - AlbumSample Full Integration Test

@Suite("AlbumSample Document Integration")
@MainActor
struct AlbumSampleDocumentTests {

    @Test func albumSampleMduiDocumentParsesCleanly() {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let sampleURL = testFileURL
            .deletingLastPathComponent() // Tests/MarkdownUITests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Workspace root
            .appendingPathComponent("DemoMarkdownUI/DemoMarkdownUI/mdui/AlbumSample.mdui")

        guard let content = try? String(contentsOf: sampleURL, encoding: .utf8) else {
            Issue.record("Could not read AlbumSample.mdui from \(sampleURL.path)")
            return
        }

        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        // 1. Members
        let members = parser.parsedRecords["members"]
        #expect(members?.count == 4)
        #expect(members?[0]["id"] == .string("filterJohn"))
        #expect(members?[0]["name"] == .string("John"))
        #expect(members?[1]["id"] == .string("filterJane"))
        #expect(members?[2]["id"] == .string("filterAlex"))
        #expect(members?[3]["id"] == .string("filterSam"))

        // 2. Albums
        let albums = parser.parsedRecords["albums"]
        #expect(albums?.count == 20)

        // All lovedBy values are arrays of strings
        for album in albums ?? [] {
            if case .array(let lovers) = album["lovedBy"] {
                #expect(!lovers.isEmpty)
                for lover in lovers {
                    #expect(lover.stringValue.hasPrefix("filter"))
                }
            } else {
                Issue.record("lovedBy is not an array in \(album["title"]?.displayValue ?? "")")
            }
        }

        let abbeyRoad = albums?.first { $0["title"]?.displayValue == "Abbey Road" }
        #expect(abbeyRoad?["lovedBy"] == .array(["filterJohn", "filterJane"]))
        #expect(abbeyRoad?["lock"] == .number(1))

        let nevermind = albums?.first { $0["title"]?.displayValue == "Nevermind" }
        #expect(nevermind?["lovedBy"] == .array(["filterJohn"]))
        #expect(nevermind?["lock"] == .number(6))

        // 3. Verify SAX events from AlbumSample
        let events = saxEvents(for: content)

        // Ensure no codeBlock was emitted for @members or @albums
        let codeBlocks = events.filter {
            if case .startElement(.codeBlock) = $0 { return true }
            return false
        }
        #expect(codeBlocks.isEmpty)

        // Check that member input selection tags were produced by loop expansion
        let inputs = events.compactMap { (e: SAXEventRecorder.Event) -> MarkdownInput? in
            if case .startElement(.input(let inp)) = e { return inp }
            return nil
        }
        let inputIds = inputs.map(\.id)
        #expect(inputIds.contains("filterJohn"))
        #expect(inputIds.contains("filterJane"))
        #expect(inputIds.contains("filterAlex"))
        #expect(inputIds.contains("filterSam"))

        // Check that conditional elements are generated with bracketed array syntax
        let conditionals = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .startElement(.conditional(_, let expr, _)) = e { return expr }
            return nil
        }
        #expect(conditionals.contains("albumFilter=[filterJohn,filterJane]"))
        #expect(conditionals.contains("albumFilter=[filterJohn]"))

        // Check that album cards have background images with picsum URL
        let groups = events.compactMap { (e: SAXEventRecorder.Event) -> MarkdownGroup? in
            if case .startElement(.group(let grp)) = e { return grp }
            return nil
        }
        let albumBgImages = groups.compactMap(\.bgImage)
        #expect(!albumBgImages.isEmpty)
        #expect(albumBgImages.contains("https://picsum.photos/seed/1/400/400"))
        #expect(albumBgImages.contains("https://picsum.photos/seed/6/400/400"))

        // 4. Verify nesting of direct archetypes
        // The filter card must start before the filter flow
        let filterCardStartIdx = events.firstIndex {
            if case .startElement(.group(let g)) = $0, g.style == .card { return true }
            return false
        }
        let filterFlowStartIdx = events.firstIndex {
            if case .startElement(.group(let g)) = $0, g.style == .flow { return true }
            return false
        }
        #expect(filterCardStartIdx != nil)
        #expect(filterFlowStartIdx != nil)
        if let cardStart = filterCardStartIdx, let flowStart = filterFlowStartIdx {
            #expect(cardStart < flowStart)
        }

        // The grid must start before the album cards and end after them
        let gridStartIdx = events.firstIndex {
            if case .startElement(.group(let g)) = $0, g.style == .grid { return true }
            return false
        }
        let gridEndIdx = events.firstIndex {
            if case .endElement(.group(let g)) = $0, g.style == .grid { return true }
            return false
        }
        let firstAlbumCardStartIdx = events.firstIndex {
            if case .startElement(.group(let g)) = $0, g.bgImage?.contains("picsum") == true { return true }
            return false
        }
        let lastAlbumCardEndIdx = events.lastIndex {
            if case .endElement(.group(let g)) = $0, g.bgImage?.contains("picsum") == true { return true }
            return false
        }
        #expect(gridStartIdx != nil)
        #expect(gridEndIdx != nil)
        #expect(firstAlbumCardStartIdx != nil)
        #expect(lastAlbumCardEndIdx != nil)
        if let gStart = gridStartIdx, let gEnd = gridEndIdx,
           let cFirst = firstAlbumCardStartIdx, let cLast = lastAlbumCardEndIdx {
            #expect(gStart < cFirst)
            #expect(gEnd > cLast)
        }
    }

    @Test func showcaseMduiParsesCleanly() {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let showcaseURL = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DemoMarkdownUI/DemoMarkdownUI/mdui/Showcase.mdui")

        guard let content = try? String(contentsOf: showcaseURL, encoding: .utf8) else {
            Issue.record("Could not read Showcase.mdui from \(showcaseURL.path)")
            return
        }

        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(parser.parsedRecords["projects"]?.count == 4)
        #expect(parser.parsedVariables["userName"] == .string("Alex Morgan"))
        #expect(parser.parsedVariables["accountTier"] == .string("pro"))
        #expect(!accumulator.UIBlocks.isEmpty)
    }

    @Test func dashboardMduiParsesCleanly() {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let dashboardURL = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DemoMarkdownUI/DemoMarkdownUI/mdui/Dashboard.mdui")

        guard let content = try? String(contentsOf: dashboardURL, encoding: .utf8) else {
            Issue.record("Could not read Dashboard.mdui from \(dashboardURL.path)")
            return
        }

        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(!accumulator.UIBlocks.isEmpty)
        print("=== UIBlocks count: \(accumulator.UIBlocks.count)")
        for (i, b) in accumulator.UIBlocks.enumerated() {
            print("Block \(i): \(b)")
            if case .group(let g, let inner) = b {
                print("  Group style: \(g.style), inner count: \(inner.count)")
                for (j, ib) in inner.enumerated() {
                    print("    Inner \(j): \(ib)")
                }
            }
        }
    }

    @Test func checkoutMduiParsesCleanly() {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let checkoutURL = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DemoMarkdownUI/DemoMarkdownUI/mdui/Checkout.mdui")

        guard let content = try? String(contentsOf: checkoutURL, encoding: .utf8) else {
            Issue.record("Could not read Checkout.mdui from \(checkoutURL.path)")
            return
        }

        let diagnostics = MarkdownSAXParser.lint(content)
        #expect(diagnostics.isEmpty, "Checkout.mdui should have zero lint diagnostics: \(diagnostics)")

        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        #expect(!accumulator.UIBlocks.isEmpty)
        #expect(parser.parsedVariables["checkoutStep"] == .string("cart"))
        #expect(parser.parsedVariables["shippingOption"] == .string("shipGround"))
        #expect(parser.parsedVariables["shippingFee"] != nil)
        #expect(parser.parsedVariables["shippingMethodName"] != nil)
        #expect(parser.parsedVariables["headphoneQty"] == .number(1))
    }

    @Test func todoMduiParsesCleanly() {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let todoURL = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DemoMarkdownUI/DemoMarkdownUI/mdui/Todo.mdui")

        guard let content = try? String(contentsOf: todoURL, encoding: .utf8) else {
            Issue.record("Could not read Todo.mdui from \(todoURL.path)")
            return
        }

        let diagnostics = MarkdownSAXParser.lint(content)
        #expect(diagnostics.isEmpty, "Todo.mdui should have zero lint diagnostics: \(diagnostics)")

        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        #expect(!accumulator.UIBlocks.isEmpty)
        #expect(parser.parsedVariables["tasks"] != nil)
        #expect(parser.parsedRecords["tasks"]?.count == 3)
        #expect(parser.parsedVariables["totalTasks"] != nil)
        #expect(parser.parsedVariables["completedTasks"] != nil)
    }
}

// MARK: - Comment Handling Suite

@Suite("Comment Handling")
struct CommentHandlingTests {

    @Test func singleLineHtmlCommentProducesNoBlocks() {
        let md = "<!-- This is a single line comment -->"
        let events = saxEvents(for: md)
        let paragraphs = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .characters(let text) = e { return text }
            return nil
        }
        #expect(paragraphs.isEmpty)
    }

    @Test func multiLineHtmlCommentHidesContainedBlocks() {
        let md = """
        # Visible Header

        <!--
        ::: card
        Hidden card content
        :::
        -->

        Visible paragraph
        """
        let events = saxEvents(for: md)

        let headers = events.compactMap { (e: SAXEventRecorder.Event) -> Int? in
            if case .startElement(.header(let level)) = e { return level }
            return nil
        }
        #expect(headers == [1])

        let groups = events.compactMap { (e: SAXEventRecorder.Event) -> MarkdownGroup? in
            if case .startElement(.group(let g)) = e { return g }
            return nil
        }
        #expect(groups.isEmpty)

        let texts = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = e { return t }
            return nil
        }
        #expect(texts.contains("Visible Header"))
        #expect(texts.contains("Visible paragraph"))
        #expect(!texts.contains { $0.contains("Hidden card content") })
    }

    @Test func developerLineCommentProducesNoBlocks() {
        let md = """
        // Developer comment at the top
        First paragraph.
        // Intermediate note
        Second paragraph.
        // Trailing note
        """
        let events = saxEvents(for: md)
        let texts = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = e { return t }
            return nil
        }
        #expect(texts.contains("First paragraph."))
        #expect(texts.contains("Second paragraph."))
        #expect(!texts.contains { $0.contains("Developer comment") })
        #expect(!texts.contains { $0.contains("Intermediate note") })
        #expect(!texts.contains { $0.contains("Trailing note") })
    }

    @Test func inlineCommentStrippedFromParagraph() {
        let md = "Hello <!-- this is an inline comment --> world!"
        let events = saxEvents(for: md)
        let texts = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = e { return t }
            return nil
        }
        let joined = texts.joined()
        #expect(joined == "Hello  world!")
        #expect(!joined.contains("inline comment"))
    }

    @Test func trailingContentAfterHtmlCommentIsProcessed() {
        let md = "<!-- banner --> Visible trailing content"
        let events = saxEvents(for: md)
        let texts = events.compactMap { (e: SAXEventRecorder.Event) -> String? in
            if case .characters(let t) = e { return t }
            return nil
        }
        #expect(texts.contains("Visible trailing content"))
        #expect(!texts.contains { $0.contains("banner") })
    }

    @Test func commentedOutFencesProduceZeroLintDiagnostics() {
        let md = """
        <!--
        ::: card
        Unclosed fence inside comment!
        -->
        // ::: card another unclosed fence

        Visible paragraph
        """
        let diagnostics = MarkdownSAXParser.lint(md)
        #expect(diagnostics.isEmpty, "Commented out fences should not produce diagnostics: \(diagnostics)")
    }
}
