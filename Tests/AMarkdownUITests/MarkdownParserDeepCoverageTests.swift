//
//  MarkdownParserDeepCoverageTests.swift
//  MarkdownUITests
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("Markdown Parser Deep Coverage Tests")
struct MarkdownParserDeepCoverageTests {

    // MARK: - LinkInlineHandler Coverage
    @Test("LinkInlineHandler all edge cases")
    func testLinkInlineHandlerEdges() {
        let handler = LinkInlineHandler()
        let parser = MarkdownSAXParser(markdown: "")
        var ctx = InlineParseContext(parser: parser)

        // 1. Valid link
        let text1 = "prefix [click here](https://example.com) suffix"
        let idx1 = text1.index(text1.startIndex, offsetBy: 7)
        let res1 = handler.parse(in: text1, at: idx1, context: &ctx)
        #expect(res1 != nil)

        // 2. Missing open bracket
        let text2 = "no brackets"
        let res2 = handler.parse(in: text2, at: text2.startIndex, context: &ctx)
        #expect(res2 == nil)

        // 3. Bracket not closed
        let text3 = "[unclosed bracket"
        let res3 = handler.parse(in: text3, at: text3.startIndex, context: &ctx)
        #expect(res3 == nil)

        // 4. Bracket closed but not followed by (
        let text4 = "[bracket] not paren"
        let res4 = handler.parse(in: text4, at: text4.startIndex, context: &ctx)
        #expect(res4 == nil)

        // 5. Paren not closed
        let text5 = "[bracket](unclosed paren"
        let res5 = handler.parse(in: text5, at: text5.startIndex, context: &ctx)
        #expect(res5 == nil)
    }

    // MARK: - ActionHandler Coverage
    @Test("ActionHandler line parsing and triggers")
    @MainActor
    func testActionHandlerAllTriggersAndEdges() {
        let md = """
        !!! act1
        trigger: submit
        trigger: submit: formA
        trigger: open-url: https://apple.com
        trigger: open-url: https://apple.com/search?q={{query}}
        trigger: open-panel: myPanel
        trigger: event: customEvent
        trigger: set: count = 42
        trigger: toggle: isActive
        trigger: clear: filterKey
        trigger: fallbackActionName
        style: primary
        full: true
        variables: varA, varB
        ---
        Action child content
        !!!

        !!! act2
        trigger: set:
        trigger: toggle:
        trigger: clear:
        trigger: open-url: ://invalid url
        style: destructive
        unknownAttr: ignored
        """
        let parser = MarkdownSAXParser(markdown: md)
        let acc = MarkdownUIAccumulator()
        parser.delegate = acc
        parser.parse()

        #expect(acc.UIBlocks.count >= 2)

        // Test handler direct methods
        let actionHandler = ActionHandler(parser: parser)
        #expect(!actionHandler.handle(line: "other", trimmed: "other"))
        #expect(!actionHandler.handle(line: "!!!", trimmed: "!!!")) // stack empty
        #expect(actionHandler.handle(line: "!!! testAct", trimmed: "!!! testAct"))
        #expect(actionHandler.handle(line: "---", trimmed: "---"))
        #expect(actionHandler.handle(line: "!!!", trimmed: "!!!")) // pops stack

        // Test finalize when stack is not empty
        #expect(actionHandler.handle(line: "!!! unclosed1", trimmed: "!!! unclosed1"))
        #expect(actionHandler.handle(line: "---", trimmed: "---"))
        actionHandler.finalize()

        #expect(actionHandler.handle(line: "!!! unclosed2", trimmed: "!!! unclosed2"))
        actionHandler.finalize()

        actionHandler.reset()
    }

    // MARK: - ImageHandler Coverage
    @Test("ImageHandler all syntax edge cases")
    func testImageHandlerEdges() {
        let parser = MarkdownSAXParser(markdown: "")
        let handler = ImageHandler(parser: parser)

        #expect(handler.handle(line: "![alt](https://img.com)", trimmed: "![alt](https://img.com)"))
        #expect(handler.handle(line: "![alt](https://img.com){size:80x80}", trimmed: "![alt](https://img.com){size:80x80}"))
        #expect(handler.handle(line: "![alt](https://img.com) {size:80x80}", trimmed: "![alt](https://img.com) {size:80x80}"))

        // Negatives
        #expect(!handler.handle(line: "not an image", trimmed: "not an image"))
        #expect(!handler.handle(line: "![unclosed", trimmed: "![unclosed"))
        #expect(!handler.handle(line: "![alt]not paren", trimmed: "![alt]not paren"))
        #expect(!handler.handle(line: "![alt](unclosed", trimmed: "![alt](unclosed"))
        #expect(!handler.handle(line: "![alt]()", trimmed: "![alt]()"))
        #expect(!handler.handle(line: "![alt](url) badExtra", trimmed: "![alt](url) badExtra"))
    }

    // MARK: - SAX Accumulator Handlers Empty / Guard Coverage
    @Test("SAX Accumulator Handlers empty stack coverage")
    func testAccumulatorHandlersDirectEdgeCases() {
        var ctx = AccumulatorContext()

        // 1. ActionAccumulatorHandler
        let actionAcc = ActionAccumulatorHandler()
        #expect(actionAcc.canHandle(.action(type: MarkdownAction(id: "a", triggers: []))))
        #expect(!actionAcc.canHandle(.paragraph))
        actionAcc.didStart(.paragraph, context: &ctx) // guard return
        actionAcc.didEnd(.paragraph, context: &ctx) // guard return

        actionAcc.didStart(.action(type: MarkdownAction(id: "a", triggers: [])), context: &ctx)
        actionAcc.didEnd(.action(type: MarkdownAction(id: "a", triggers: [])), context: &ctx)

        // Count <= 1 path
        ctx.blockStack = [[]]
        actionAcc.didEnd(.action(type: MarkdownAction(id: "a", triggers: [])), context: &ctx)

        // 2. InputAccumulatorHandler
        let inputAcc = InputAccumulatorHandler()
        let inp = MarkdownInput(id: "i", typeOf: .text(TextConfig(widget: .text(valueType: .string, isSecure: false, inputMask: nil), placeholder: nil)))
        #expect(inputAcc.canHandle(.input(type: inp)))
        #expect(!inputAcc.canHandle(.paragraph))
        inputAcc.didStart(.paragraph, context: &ctx)
        inputAcc.didEnd(.paragraph, context: &ctx)

        inputAcc.didStart(.input(type: inp), context: &ctx)
        inputAcc.didEnd(.input(type: inp), context: &ctx)

        ctx.blockStack = [[]]
        inputAcc.didEnd(.input(type: inp), context: &ctx)

        // 3. ListAccumulatorHandler
        let listAcc = ListAccumulatorHandler()
        #expect(listAcc.canHandle(.unorderedList))
        #expect(listAcc.canHandle(.orderedList))
        #expect(listAcc.canHandle(.listItem(index: 1)))
        #expect(!listAcc.canHandle(.paragraph))

        // Empty listFrameStack branches
        ctx.listFrameStack = []
        listAcc.didStart(.listItem(index: 1), context: &ctx) // guard return
        listAcc.didStart(.paragraph, context: &ctx) // default break
        listAcc.didEnd(.listItem(index: 1), context: &ctx) // guard return
        listAcc.didEnd(.unorderedList, context: &ctx) // guard return
        listAcc.didEnd(.orderedList, context: &ctx) // guard return
        listAcc.didEnd(.paragraph, context: &ctx) // default break

        // Non-empty sublist nesting
        listAcc.didStart(.unorderedList, context: &ctx)
        listAcc.didStart(.unorderedList, context: &ctx)
        listAcc.didEnd(.unorderedList, context: &ctx) // context.listFrameStack not empty -> pendingChildren
        listAcc.didEnd(.unorderedList, context: &ctx) // context.listFrameStack empty -> pushBlock

        listAcc.didStart(.orderedList, context: &ctx)
        listAcc.didStart(.orderedList, context: &ctx)
        listAcc.didEnd(.orderedList, context: &ctx)
        listAcc.didEnd(.orderedList, context: &ctx)

        // 4. PanelAccumulatorHandler
        let panelAcc = PanelAccumulatorHandler()
        let pnl = MarkdownPanel(id: "p", title: "P", displayMode: .sheet)
        #expect(panelAcc.canHandle(.panel(type: pnl, rawMarkdown: "")))
        #expect(!panelAcc.canHandle(.paragraph))
        panelAcc.didStart(.panel(type: pnl, rawMarkdown: ""), context: &ctx)
        panelAcc.didEnd(.paragraph, context: &ctx)
        panelAcc.didEnd(.panel(type: pnl, rawMarkdown: "content"), context: &ctx)

        // 5. ImageAccumulatorHandler
        let imgAcc = ImageAccumulatorHandler()
        #expect(imgAcc.canHandle(.image(alt: "a", url: "u", attributes: .default)))
        #expect(!imgAcc.canHandle(.paragraph))
        imgAcc.didStart(.paragraph, context: &ctx)
        imgAcc.didStart(.image(alt: "a", url: "u", attributes: .default), context: &ctx)
        imgAcc.didEnd(.image(alt: "a", url: "u", attributes: .default), context: &ctx)
    }

    // MARK: - MarkdownSAXParser & Registry Coverage
    @Test("MarkdownSAXParser registration and registry priority placements")
    func testParserAndRegistryAllMethods() {
        final class NonInterceptingLineHandler: MarkdownLineHandler {
            func handle(line: String, trimmed: String) -> Bool { false }
        }
        final class NonInterceptingInlineHandler: MarkdownInlineHandler {
            func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? { nil }
        }

        struct CustomLineProvider: MarkdownLineHandlerProvider {
            static func makeHandler(parser: any MarkdownParserContext) -> any MarkdownLineHandler {
                NonInterceptingLineHandler()
            }
        }

        struct CustomInlineProvider: MarkdownInlineHandlerProvider {
            static func makeHandler() -> any MarkdownInlineHandler {
                NonInterceptingInlineHandler()
            }
        }

        // Global static registration
        MarkdownSAXParser.register(CustomLineProvider.self)
        MarkdownSAXParser.registerLineHandler(CustomLineProvider.self, placement: .first)
        MarkdownSAXParser.register(CustomInlineProvider.self)
        MarkdownSAXParser.registerInlineHandler(CustomInlineProvider.self, placement: .first)
        MarkdownSAXParser.registerLineHandler(placement: .first) { _ in NonInterceptingLineHandler() }
        MarkdownSAXParser.registerInlineHandler(placement: .first) { NonInterceptingInlineHandler() }
        MarkdownSAXParser.resetHandlerRegistryToDefaults()

        // Instance methods
        let parser = MarkdownSAXParser(markdown: "Line 1\nLine 2")
        parser.registerLineHandler(placement: .first) { p in ParagraphHandler(parser: p) }
        parser.registerLineHandler(placement: .standard) { p in ParagraphHandler(parser: p) }
        parser.registerLineHandler(CustomLineProvider.self)
        parser.registerInlineHandler(placement: .first) { BoldItalicInlineHandler() }
        parser.registerInlineHandler(placement: .last) { BoldItalicInlineHandler() }
        parser.registerInlineHandler(CustomInlineProvider.self)

        // Empty registry tests for missing target fallbacks
        let emptyReg = MarkdownHandlerRegistry(empty: true)
        emptyReg.registerLineHandler(placement: .before(ParagraphHandler.self)) { p in ParagraphHandler(parser: p) }
        emptyReg.registerLineHandler(placement: .after(ParagraphHandler.self)) { p in ParagraphHandler(parser: p) }
        emptyReg.registerLineHandler(placement: .standard) { p in ParagraphHandler(parser: p) }
        emptyReg.registerInlineHandler(placement: .before(BoldItalicInlineHandler.self)) { BoldItalicInlineHandler() }
        emptyReg.registerInlineHandler(placement: .after(BoldItalicInlineHandler.self)) { BoldItalicInlineHandler() }
        emptyReg.registerInlineHandler(placement: .standard) { BoldItalicInlineHandler() }
        emptyReg.registerInlineHandler(CustomInlineProvider.self)

        // Helpers
        #expect(parser.countLeadingSpaces("    hello") == 4)
        #expect(parser.countLeadingSpaces("\thello") == 4)
        #expect(parser.checkOrderedListPrefix("1. item") != nil)
        #expect(parser.checkOrderedListPrefix("not ordered") == nil)

        // Parse without delegate
        parser.delegate = nil
        parser.parse()

        // Process line
        parser.processLine("Paragraph line")
        parser.closeImplicitBlocks()

        // Registry placements directly
        let reg = MarkdownHandlerRegistry()
        reg.registerLineHandler(placement: .first) { p in ParagraphHandler(parser: p) }
        reg.registerLineHandler(placement: .before(ParagraphHandler.self)) { p in ParagraphHandler(parser: p) }
        reg.registerLineHandler(placement: .before(MarkdownPanelHandler.self)) { p in ParagraphHandler(parser: p) }
        reg.registerLineHandler(placement: .after(ParagraphHandler.self)) { p in ParagraphHandler(parser: p) }
        reg.registerLineHandler(placement: .after(MarkdownPanelHandler.self)) { p in ParagraphHandler(parser: p) }
        reg.registerLineHandler(placement: .standard) { p in ParagraphHandler(parser: p) }

        reg.registerInlineHandler(placement: .first) { BoldItalicInlineHandler() }
        reg.registerInlineHandler(placement: .before(BoldItalicInlineHandler.self)) { BoldItalicInlineHandler() }
        reg.registerInlineHandler(placement: .before(EscapeInlineHandler.self)) { BoldItalicInlineHandler() }
        reg.registerInlineHandler(placement: .after(BoldItalicInlineHandler.self)) { BoldItalicInlineHandler() }
        reg.registerInlineHandler(placement: .after(EscapeInlineHandler.self)) { BoldItalicInlineHandler() }
        reg.registerInlineHandler(placement: .standard) { BoldItalicInlineHandler() }
        reg.registerInlineHandler(placement: .last) { BoldItalicInlineHandler() }

        let clone = reg.clone()
        #expect(!clone.makeLineHandlers(for: parser).isEmpty)
        #expect(!clone.makeInlineHandlers().isEmpty)
        reg.resetToDefaults()
    }

    // MARK: - MarkdownAttributeScopes & Interpolation Formats
    @Test("MarkdownAttributeScopes formatting and interpolations")
    @MainActor
    func testAttributeScopesAndInterpolationFormats() {
        let now = Date(timeIntervalSince1970: 1700000000)
        let state: [String: MarkdownVariable] = [
            "num": .number(1234.56),
            "phone": .string("5551234567"),
            "pct": .number(0.75),
            "date": .date(now),
            "user": .string("alice"),
            "list": .array(["one", "two"])
        ]

        // Formats
        #expect(MarkdownInterpolation.applyFormat("phone", to: "5551234567", variable: state["phone"]) == "(555) 123-4567")
        #expect(MarkdownInterpolation.applyFormat("currency", to: "1234.56", variable: state["num"]).contains("1,234.56"))
        #expect(MarkdownInterpolation.applyFormat("currency", to: "invalid", variable: nil) == "invalid")
        #expect(MarkdownInterpolation.applyFormat("number", to: "1234.56", variable: state["num"]).contains("1,234.56"))
        #expect(MarkdownInterpolation.applyFormat("number", to: "not-a-number", variable: nil) == "not-a-number")
        #expect(MarkdownInterpolation.applyFormat("percent", to: "0.75", variable: state["pct"]).contains("75"))
        #expect(MarkdownInterpolation.applyFormat("percent", to: "invalid", variable: nil) == "invalid")

        #expect(!MarkdownInterpolation.applyFormat("date", to: "", variable: state["date"]).isEmpty)
        #expect(MarkdownInterpolation.applyFormat("date", to: "raw", variable: nil) == "raw")
        #expect(!MarkdownInterpolation.applyFormat("date-short", to: "", variable: state["date"]).isEmpty)
        #expect(MarkdownInterpolation.applyFormat("date-short", to: "raw", variable: nil) == "raw")
        #expect(!MarkdownInterpolation.applyFormat("date-long", to: "", variable: state["date"]).isEmpty)
        #expect(MarkdownInterpolation.applyFormat("date-long", to: "raw", variable: nil) == "raw")
        #expect(!MarkdownInterpolation.applyFormat("date-time", to: "", variable: state["date"]).isEmpty)
        #expect(MarkdownInterpolation.applyFormat("date-time", to: "raw", variable: nil) == "raw")

        #expect(MarkdownInterpolation.applyFormat("uppercase", to: "abc", variable: nil) == "ABC")
        #expect(MarkdownInterpolation.applyFormat("lowercase", to: "ABC", variable: nil) == "abc")
        #expect(MarkdownInterpolation.applyFormat("capitalize", to: "abc", variable: nil) == "Abc")
        #expect(MarkdownInterpolation.applyFormat("list", to: "", variable: state["list"]) == "one, two")
        #expect(MarkdownInterpolation.applyFormat("###-###", to: "123456", variable: nil) == "123-456")
        #expect(MarkdownInterpolation.applyFormat("plain", to: "val", variable: nil) == "val")

        // String.resolvingInterpolations
        let t1 = "Hello {{user}}!".resolvingInterpolations(state: state)
        #expect(t1 == "Hello alice!")

        let t2 = "Hello {{unknown|Guest}}!".resolvingInterpolations(state: state)
        #expect(t2 == "Hello Guest!")

        let t3 = "User: {{user||uppercase}}".resolvingInterpolations(state: state)
        #expect(t3 == "User: ALICE")

        let t4 = "Styled: {{user}{font:bold}}".resolvingInterpolations(state: state)
        #expect(t4 == "Styled: alice")

        let t5 = "Escaped: {{user\\|name}}".resolvingInterpolations(state: state)
        #expect(!t5.isEmpty)

        let t6 = "Braces { not double { incomplete {{ unclosed".resolvingInterpolations(state: state)
        #expect(!t6.isEmpty)

        // AttributeContainer accessors
        var container = AttributeContainer()
        container.markdownFont = MarkdownFontPalette.MarkdownFont.body
        #expect(container.markdownFont == MarkdownFontPalette.MarkdownFont.body)
        container.markdownColor = MarkdownColorPalette.MarkdownColor.primary
        #expect(container.markdownColor == MarkdownColorPalette.MarkdownColor.primary)
        container.markdownBackgroundColor = MarkdownColorPalette.MarkdownColor.cardBackground
        #expect(container.markdownBackgroundColor == MarkdownColorPalette.MarkdownColor.cardBackground)
        container.markdownInterpolation = MarkdownInterpolation(key: "k", fallback: nil, format: nil, font: nil, color: nil)
        #expect(container.markdownInterpolation?.key == "k")

        // AttributedString resolution
        var attrStr = AttributedString("Text")
        attrStr.mergeAttributes(container)
        let resolved = attrStr.resolvedWithPalettes(fontPalette: .default, colorPalette: .default)
        #expect(!resolved.characters.isEmpty)

        var interpStr = AttributedString("Interp")
        var interpContainer = AttributeContainer()
        interpContainer.markdownInterpolation = MarkdownInterpolation(key: "user", fallback: "fallback", format: "uppercase", font: .body, color: .primary)
        interpStr.mergeAttributes(interpContainer)
        let resolvedInterp = interpStr.resolvingInterpolations(state: state)
        #expect(!resolvedInterp.characters.isEmpty)
    }
}
