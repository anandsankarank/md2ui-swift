//
//  MarkdownHandlerRegistryTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/7/26.
//

import Testing
import Foundation
@testable import AMarkdownUI

@Suite("MarkdownHandlerRegistry Factory Pattern Tests", .serialized)
struct MarkdownHandlerRegistryTests {

    // Helper to capture emitted events
    final class TestEventDelegate: MarkdownSAXParserDelegate {
        var events: [String] = []

        func parserDidStartDocument() { events.append("startDoc") }
        func parserDidEndDocument() { events.append("endDoc") }
        func parserDidStartElement(_ tag: MarkdownTag) { events.append("startTag:\(tag)") }
        func parserDidEndElement(_ tag: MarkdownTag) { events.append("endTag:\(tag)") }
        func parserFoundCharacters(_ text: String) { events.append("chars:\(text)") }
    }

    // A custom dummy line handler
    final class CustomAlertHandler: MarkdownLineHandler {
        unowned let parser: any MarkdownParserContext
        init(parser: any MarkdownParserContext) { self.parser = parser }

        func handle(line: String, trimmed: String) -> Bool {
            guard trimmed.hasPrefix("!ALERT!") else { return false }
            let alertText = String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespaces)
            parser.emitCharacters("[ALERT: \(alertText)]")
            return true
        }
    }

    // A provider-conforming custom handler
    final class CustomBannerHandler: MarkdownLineHandler, MarkdownLineHandlerProvider, @unchecked Sendable {
        static var defaultPlacement: MarkdownHandlerPlacement { .standard }
        unowned let parser: any MarkdownParserContext
        init(parser: any MarkdownParserContext) { self.parser = parser }

        @Sendable static func makeHandler(parser: any MarkdownParserContext) -> any MarkdownLineHandler {
            CustomBannerHandler(parser: parser)
        }

        func handle(line: String, trimmed: String) -> Bool {
            guard trimmed.hasPrefix("!BANNER!") else { return false }
            let bannerText = String(trimmed.dropFirst(8)).trimmingCharacters(in: .whitespaces)
            parser.emitCharacters("[BANNER: \(bannerText)]")
            return true
        }
    }

    // A custom inline handler
    struct CustomTagInlineHandler: MarkdownInlineHandler {
        func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
            guard text[index] == "@",
                  let atEnd = text[index...].firstIndex(where: { $0 == " " || $0 == "\n" }) ?? Optional(text.endIndex),
                  atEnd > text.index(after: index)
            else { return nil }

            context.flush()
            let tagStr = String(text[index..<atEnd])
            context.parser.emitCharacters("[MENTION:\(tagStr)]")
            return atEnd
        }
    }

    final class ExecutionTracker: @unchecked Sendable {
        var order: [String] = []
    }

    @Test func dynamicLineHandlerRegisteredGloballyWithStandardPlacement() {
        MarkdownSAXParser.resetHandlerRegistryToDefaults()
        defer { MarkdownSAXParser.resetHandlerRegistryToDefaults() }

        MarkdownSAXParser.registerLineHandler(placement: .standard) { parser in
            CustomAlertHandler(parser: parser)
        }

        let md = """
        # Hello
        !ALERT! Server maintenance tonight
        Paragraph text follows
        """

        let delegate = TestEventDelegate()
        let parser = MarkdownSAXParser(markdown: md)
        parser.delegate = delegate
        parser.parse()

        #expect(delegate.events.contains("chars:[ALERT: Server maintenance tonight]"))
        #expect(delegate.events.contains("chars:Paragraph text follows"))
    }

    @Test func dynamicLineHandlerProviderRegistration() {
        MarkdownSAXParser.resetHandlerRegistryToDefaults()
        defer { MarkdownSAXParser.resetHandlerRegistryToDefaults() }

        MarkdownSAXParser.register(CustomBannerHandler.self)

        let md = """
        !BANNER! Welcome to MarkdownUI
        """

        let delegate = TestEventDelegate()
        let parser = MarkdownSAXParser(markdown: md)
        parser.delegate = delegate
        parser.parse()

        #expect(delegate.events.contains("chars:[BANNER: Welcome to MarkdownUI]"))
    }

    @Test func dynamicPlacementBeforeAndAfter() {
        MarkdownSAXParser.resetHandlerRegistryToDefaults()
        defer { MarkdownSAXParser.resetHandlerRegistryToDefaults() }

        let tracker = ExecutionTracker()

        final class FirstHandler: MarkdownLineHandler {
            let callback: () -> Void
            init(callback: @escaping () -> Void) { self.callback = callback }
            func handle(line: String, trimmed: String) -> Bool {
                if trimmed == "SPECIAL" { callback(); return true }
                return false
            }
        }

        // Register with .first placement
        MarkdownSAXParser.registerLineHandler(placement: .first) { _ in
            FirstHandler { tracker.order.append("first") }
        }

        // Register with .before(HeaderHandler.self)
        MarkdownSAXParser.registerLineHandler(placement: .before(HeaderHandler.self)) { _ in
            FirstHandler { tracker.order.append("beforeHeader") }
        }

        let parser = MarkdownSAXParser(markdown: "SPECIAL")
        let delegate = TestEventDelegate()
        parser.delegate = delegate
        parser.parse()

        #expect(!tracker.order.isEmpty)
        #expect(tracker.order[0] == "first")
    }

    @Test func instanceScopedHandlerDoesNotMutateGlobalRegistry() {
        MarkdownSAXParser.resetHandlerRegistryToDefaults()
        defer { MarkdownSAXParser.resetHandlerRegistryToDefaults() }

        let globalMd = "!ALERT! Global test"
        let globalParser = MarkdownSAXParser(markdown: globalMd)
        let globalDelegate = TestEventDelegate()
        globalParser.delegate = globalDelegate
        globalParser.parse()

        // Global parser should NOT handle !ALERT! since it was not registered globally
        #expect(!globalDelegate.events.contains("chars:[ALERT: Global test]"))

        // Create an instance and register on it specifically
        let instanceParser = MarkdownSAXParser(markdown: "!ALERT! Instance test")
        instanceParser.registerLineHandler { parser in
            CustomAlertHandler(parser: parser)
        }
        let instanceDelegate = TestEventDelegate()
        instanceParser.delegate = instanceDelegate
        instanceParser.parse()

        // Instance parser handled it!
        #expect(instanceDelegate.events.contains("chars:[ALERT: Instance test]"))

        // Another global parser still does NOT have it
        let secondGlobalParser = MarkdownSAXParser(markdown: "!ALERT! Another global")
        let secondGlobalDelegate = TestEventDelegate()
        secondGlobalParser.delegate = secondGlobalDelegate
        secondGlobalParser.parse()
        #expect(!secondGlobalDelegate.events.contains("chars:[ALERT: Another global]"))
    }

    @Test func dynamicInlineHandlerRegistration() {
        MarkdownSAXParser.resetHandlerRegistryToDefaults()
        defer { MarkdownSAXParser.resetHandlerRegistryToDefaults() }

        MarkdownSAXParser.registerInlineHandler {
            CustomTagInlineHandler()
        }

        let md = "Contact @alice for support"
        let delegate = TestEventDelegate()
        let parser = MarkdownSAXParser(markdown: md)
        parser.delegate = delegate
        parser.parse()

        #expect(delegate.events.contains(where: { $0.contains("[MENTION:@alice]") }))
    }

    @Test func resetToDefaultsClearsCustomRegistrations() {
        MarkdownSAXParser.resetHandlerRegistryToDefaults()
        defer { MarkdownSAXParser.resetHandlerRegistryToDefaults() }

        MarkdownSAXParser.registerLineHandler { parser in
            CustomAlertHandler(parser: parser)
        }

        MarkdownSAXParser.resetHandlerRegistryToDefaults()

        let md = "!ALERT! Should be treated as plain paragraph now"
        let delegate = TestEventDelegate()
        let parser = MarkdownSAXParser(markdown: md)
        parser.delegate = delegate
        parser.parse()

        // It was not consumed by CustomAlertHandler, so paragraph handler consumed it as plain characters
        #expect(!delegate.events.contains("chars:[ALERT: Should be treated as plain paragraph now]"))
        #expect(delegate.events.contains("chars:!ALERT! Should be treated as plain paragraph now"))
    }
}
