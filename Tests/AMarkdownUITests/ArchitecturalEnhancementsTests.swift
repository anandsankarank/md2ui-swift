//
//  ArchitecturalEnhancementsTests.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import XCTest
import SwiftUI
@testable import AMarkdownUI

final class ArchitecturalEnhancementsTests: XCTestCase {

    // MARK: - 1. Pre-parsed Blockquote AST Tests

    @MainActor
    func testBlockquotePreParsedAST() {
        let markdown = """
        > This is a quote header
        >
        > - Bullet inside quote
        > - Second bullet
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks
        XCTAssertEqual(blocks.count, 1)

        guard case .blockquote(let raw, let quoteBlocks) = blocks[0] else {
            XCTFail("Expected .blockquote with pre-parsed blocks")
            return
        }

        XCTAssertFalse(raw.isEmpty)
        XCTAssertGreaterThanOrEqual(quoteBlocks.count, 2, "Expected at least paragraph and list blocks inside blockquote")
        
        let hasParagraph = quoteBlocks.contains { block in
            if case .paragraph = block { return true }
            return false
        }
        let hasList = quoteBlocks.contains { block in
            if case .unorderedList = block { return true }
            return false
        }
        XCTAssertTrue(hasParagraph, "Blockquote should contain pre-parsed paragraph")
        XCTAssertTrue(hasList, "Blockquote should contain pre-parsed list")
    }

    // MARK: - 2. Stable Block Identity Tests

    @MainActor
    func testIdentifiedBlockStability() {
        let blocks: [ParsedBlockType] = [
            .paragraph(text: AttributedString("Hello World")),
            .paragraph(text: AttributedString("Hello World")),
            .header(level: 1, text: AttributedString("Title")),
            .paragraph(text: AttributedString("Another paragraph"))
        ]

        let identified1 = MarkdownBlockView.IdentifiedBlock.generate(from: blocks)
        let identified2 = MarkdownBlockView.IdentifiedBlock.generate(from: blocks)

        XCTAssertEqual(identified1.count, 4)
        XCTAssertEqual(identified2.count, 4)

        // Deterministic across repeated calls
        for i in 0..<blocks.count {
            XCTAssertEqual(identified1[i].id, identified2[i].id)
        }

        // Distinct even for identical content
        XCTAssertNotEqual(identified1[0].id, identified1[1].id, "Consecutive identical paragraphs must have distinct stable IDs")
    }

    // MARK: - 3. Thread-Safe DateFormatter Cache Tests

    func testThreadSafeDateFormatters() async {
        let dates = [
            Date(),
            Date().addingTimeInterval(3600),
            Date().addingTimeInterval(86400),
            Date().addingTimeInterval(604800)
        ]
        let formats = ["yyyy-MM-dd", "MM/dd/yyyy", "HH:mm:ss", "yyyy-MM-dd HH:mm:ss"]

        await withTaskGroup(of: String.self) { group in
            for i in 0..<100 {
                let date = dates[i % dates.count]
                let format = formats[i % formats.count]
                group.addTask {
                    return MarkdownDateFormatters.formatted(date: date, format: format)
                }
            }
            var count = 0
            for await formatted in group {
                XCTAssertFalse(formatted.isEmpty)
                count += 1
            }
            XCTAssertEqual(count, 100)
        }
    }

    // MARK: - 4. MarkdownURLRouter Tests

    @MainActor
    func testMarkdownURLRouterRouting() {
        // 1. Action URL
        let actionResult = MarkdownURLRouter.handle(url: URL(string: "action:save_user")!)
        if case .actionTrigger(.event(let name)) = actionResult {
            XCTAssertEqual(name, "save_user")
        } else {
            XCTFail("Expected action trigger event")
        }

        // 2. Set URL
        let setResult = MarkdownURLRouter.handle(url: URL(string: "set:theme=dark")!)
        if case .actionTrigger(.setState(let key, let val)) = setResult {
            XCTAssertEqual(key, "theme")
            XCTAssertEqual(val, "dark")
        } else {
            XCTFail("Expected setState trigger")
        }

        // 3. Toggle URL
        let toggleResult = MarkdownURLRouter.handle(url: URL(string: "toggle:notifications")!)
        if case .actionTrigger(.toggleState(let key)) = toggleResult {
            XCTAssertEqual(key, "notifications")
        } else {
            XCTFail("Expected toggleState trigger")
        }

        // 4. Panel URL
        let panelResult = MarkdownURLRouter.handle(url: URL(string: "panel:settings_dialog")!)
        if case .actionTrigger(.openPanel(let id)) = panelResult {
            XCTAssertEqual(id, "settings_dialog")
        } else {
            XCTFail("Expected openPanel trigger")
        }

        // 5. Submit URL
        let submitResult = MarkdownURLRouter.handle(url: URL(string: "submit:register_form")!)
        if case .actionTrigger(.submit(let formId, _)) = submitResult {
            XCTAssertEqual(formId, "register_form")
        } else {
            XCTFail("Expected submit trigger")
        }
    }

    // MARK: - 5. MarkdownFormValidator Tests

    @MainActor
    func testMarkdownFormValidator() {
        let markdown = """
        ??? email
        typeOf: text
        label: Email
        required: Email is required.
        rule: !matches("^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\\\.[A-Za-z]{2,}$") -> "Must be a valid email."
        ???

        ??? age
        typeOf: text
        label: Age
        rule: age < 18 -> "Must be at least 18."
        ???
        """
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let blocks = accumulator.UIBlocks

        // 1. Validation failure: empty email
        var values: [String: MarkdownVariable] = ["email": .string(""), "age": .number(20)]
        var errors = MarkdownFormValidator.validate(
            variables: ["email", "age"],
            blocks: blocks,
            values: values
        )
        XCTAssertEqual(errors["email"], "Email is required.")
        XCTAssertNil(errors["age"])

        // 2. Validation failure: invalid email format
        values = ["email": .string("notanemail"), "age": .number(20)]
        errors = MarkdownFormValidator.validate(
            variables: ["email", "age"],
            blocks: blocks,
            values: values
        )
        XCTAssertEqual(errors["email"], "Must be a valid email.")

        // 3. Validation failure: age < 18
        values = ["email": .string("test@example.com"), "age": .number(16)]
        errors = MarkdownFormValidator.validate(
            variables: ["email", "age"],
            blocks: blocks,
            values: values
        )
        XCTAssertNil(errors["email"])
        XCTAssertEqual(errors["age"], "Must be at least 18.")

        // 4. Validation success
        values = ["email": .string("test@example.com"), "age": .number(25)]
        errors = MarkdownFormValidator.validate(
            variables: ["email", "age"],
            blocks: blocks,
            values: values
        )
        XCTAssertTrue(errors.isEmpty)
    }

    // MARK: - 6. MarkdownPresentationCoordinator Tests

    @MainActor
    func testMarkdownPresentationCoordinatorClassification() {
        // Native alert: only paragraph and action
        let simpleAlertMarkdown = """
        Are you sure you want to discard changes?
        
        [Cancel](action:cancel)
        [Discard](action:discard)
        """
        let simplePanel = MarkdownPanel(id: "discard-alert", displayMode: .alert)
        let simpleData = MarkdownPresentationCoordinator.makePanelData(panel: simplePanel, rawMarkdown: simpleAlertMarkdown)

        XCTAssertFalse(simpleData.requiresRichPresentation, "Pure text & buttons alert should use native presentation")
        XCTAssertEqual(simpleData.actions.count, 2)
        XCTAssertTrue(simpleData.plainTextMessage.contains("discard changes"))

        // Rich alert: contains table / image / inputs
        let richAlertMarkdown = """
        Please review the table below:
        
        | Item | Qty |
        | --- | --- |
        | Widget | 3 |
        
        [Confirm](action:confirm)
        """
        let richPanel = MarkdownPanel(id: "rich-alert", displayMode: .alert)
        let richData = MarkdownPresentationCoordinator.makePanelData(panel: richPanel, rawMarkdown: richAlertMarkdown)

        XCTAssertTrue(richData.requiresRichPresentation, "Alert with complex elements should require rich presentation fallback")
    }

    // MARK: - 7. Asynchronous Parsing & Linting Tests

    func testAsyncDocumentParsing() async {
        let markdown = """
        # Heading 1
        
        Paragraph with **bold** text and [Link](https://apple.com).
        
        >>> simple_alert
        title: Alert
        displayMode: alert
        ---
        Alert contents
        >>>
        """
        let document = await MarkdownSAXParser.parseAsync(markdown: markdown)

        XCTAssertFalse(document.blocks.isEmpty)
        XCTAssertNotNil(document.panelRegistry.definitions["simple_alert"])

        // Ensure MarkdownView can be created from pre-parsed document
        await MainActor.run {
            let view = MarkdownView(document: document)
            XCTAssertNotNil(view)
        }
    }

    func testParserDiagnosticsLinting() {
        // Unclosed fence
        let unclosedMarkdown = """
        # Good Header
        
        ::: card
        Content inside unclosed card
        """
        let diagnostics = MarkdownSAXParser.lint(unclosedMarkdown)
        XCTAssertFalse(diagnostics.isEmpty)
        let hasUnclosedError = diagnostics.contains { $0.severity == .error && $0.message.contains("Unclosed block fence ':::'") }
        XCTAssertTrue(hasUnclosedError, "Expected error diagnostic for unclosed fence")

        // Unmatched closing fence
        let unmatchedClosing = """
        # Good Header
        :::
        """
        let diagnostics2 = MarkdownSAXParser.lint(unmatchedClosing)
        let hasUnmatchedWarning = diagnostics2.contains { $0.severity == .warning && $0.message.contains("Unmatched closing") }
        XCTAssertTrue(hasUnmatchedWarning, "Expected warning diagnostic for unmatched closing fence")
    }
}
