//
//  MarkdownPanelTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Panel Feature Tests")
@MainActor
struct MarkdownPanelTests {

    // MARK: - Helpers

    private func parsePanelBlocks(_ markdown: String) -> [(panel: MarkdownPanel, rawMarkdown: String)] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks.compactMap { block in
            if case .panel(let type, let raw) = block { return (type, raw) }
            return nil
        }
    }

    // MARK: - Display Mode & Data Model Tests

    @Test func testPanelDisplayModeMapping() {
        #expect(MarkdownPanel.DisplayMode.mode(for: "sheet") == .sheet)
        #expect(MarkdownPanel.DisplayMode.mode(for: "SHEET") == .sheet)
        #expect(MarkdownPanel.DisplayMode.mode(for: "page") == .page)
        #expect(MarkdownPanel.DisplayMode.mode(for: "PAGE") == .page)
        #expect(MarkdownPanel.DisplayMode.mode(for: nil) == .sheet)
        #expect(MarkdownPanel.DisplayMode.mode(for: "invalid") == .sheet)
        #expect(MarkdownPanel.DisplayMode.mode(for: "") == .sheet)
    }

    @Test func testPanelDataModelProperties() {
        let panel = MarkdownPanel(id: "info-panel", title: "Information", displayMode: .sheet)
        let data = MarkdownPanelData(panel: panel, rawMarkdown: "### Details\nSome info text")

        #expect(data.id == "info-panel")
        #expect(data.panel.id == "info-panel")
        #expect(data.panel.title == "Information")
        #expect(data.panel.displayMode == .sheet)
        #expect(data.rawMarkdown == "### Details\nSome info text")

        let data2 = MarkdownPanelData(panel: panel, rawMarkdown: "### Details\nSome info text")
        #expect(data == data2)
    }

    // MARK: - Parser & SAX Accumulator Tests

    @Test func testSheetPanelParsing() {
        let md = """
        >>> helpSheet
        title: Help Center
        displayMode: sheet
        ---
        ## How can we help?
        Contact support at help@example.com
        >>>
        """

        let panels = parsePanelBlocks(md)
        #expect(panels.count == 1)
        guard let first = panels.first else { return }

        #expect(first.panel.id == "helpSheet")
        #expect(first.panel.title == "Help Center")
        #expect(first.panel.displayMode == .sheet)
        #expect(first.rawMarkdown.contains("How can we help?"))
        #expect(first.rawMarkdown.contains("help@example.com"))
    }

    @Test func testPagePanelParsing() {
        let md = """
        >>> termsPage
        title: Terms of Service
        displayMode: page
        ---
        ## User Agreement
        By using this app, you agree to terms.
        >>>
        """

        let panels = parsePanelBlocks(md)
        #expect(panels.count == 1)
        guard let first = panels.first else { return }

        #expect(first.panel.id == "termsPage")
        #expect(first.panel.title == "Terms of Service")
        #expect(first.panel.displayMode == .page)
        #expect(first.rawMarkdown.contains("User Agreement"))
    }

    @Test func testPanelCodeFenceIsolation() {
        let md = """
        >>> codeHelp
        title: Code Guide
        displayMode: sheet
        ---
        ```swift
        >>> this is inside a code block
        let x = 10
        ```
        >>>
        """

        let panels = parsePanelBlocks(md)
        #expect(panels.count == 1)
        guard let first = panels.first else { return }

        #expect(first.panel.id == "codeHelp")
        #expect(first.rawMarkdown.contains(">>> this is inside a code block"))
    }

    @Test func testPanelFilteredOutFromNormalDocumentFlow() {
        let md = """
        # Main Document Heading

        This is a visible paragraph.

        >>> hiddenPanel
        title: Hidden
        displayMode: sheet
        ---
        This content must only appear inside a modal sheet.
        >>>

        Another visible paragraph.
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let allBlocks = accumulator.UIBlocks
        #expect(allBlocks.count == 4) // header, paragraph, panel, paragraph

        // Filter as MarkdownBlockView.renderDocumentBlocks does
        let mainBlocks = allBlocks.filter { block in
            if case .footnoteDefinition = block { return false }
            if case .panel = block { return false }
            return true
        }

        #expect(mainBlocks.count == 3)
        let hasPanel = mainBlocks.contains {
            if case .panel = $0 { return true }
            return false
        }
        #expect(hasPanel == false)
    }

    // MARK: - Registry & Action Routing Tests

    @Test func testPanelRegistryPopulation() {
        let md = """
        >>> faq
        title: FAQ Sheet
        displayMode: sheet
        ---
        FAQ content
        >>>

        >>> terms
        title: Terms Page
        displayMode: page
        ---
        Terms content
        >>>
        """

        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        var panelRegistry = MarkdownRegistry<MarkdownPanelData>()
        for block in accumulator.UIBlocks {
            if case .panel(let type, let rawMarkdown) = block {
                panelRegistry.definitions[type.id] = MarkdownPanelData(panel: type, rawMarkdown: rawMarkdown)
            }
        }

        #expect(panelRegistry.definitions.count == 2)
        #expect(panelRegistry.definition(for: "faq")?.panel.displayMode == .sheet)
        #expect(panelRegistry.definition(for: "faq")?.panel.title == "FAQ Sheet")
        #expect(panelRegistry.definition(for: "terms")?.panel.displayMode == .page)
        #expect(panelRegistry.definition(for: "terms")?.panel.title == "Terms Page")
        #expect(panelRegistry.definition(for: "missing") == nil)
    }

    @Test func testPanelActionTriggerLogic() async {
        var panelRegistry = MarkdownRegistry<MarkdownPanelData>()
        let sheetPanel = MarkdownPanel(id: "sheet1", title: "My Sheet", displayMode: .sheet)
        let pagePanel = MarkdownPanel(id: "page1", title: "My Page", displayMode: .page)

        panelRegistry.definitions["sheet1"] = MarkdownPanelData(panel: sheetPanel, rawMarkdown: "Sheet body")
        panelRegistry.definitions["page1"] = MarkdownPanelData(panel: pagePanel, rawMarkdown: "Page body")

        var activeSheet: MarkdownPanelData?
        var activePage: MarkdownPanelData?
        var showPage: Bool = false

        func handleOpenPanel(id: String) {
            if let entry = panelRegistry.definition(for: id) {
                if entry.panel.displayMode == .page {
                    activePage = entry
                    showPage = true
                } else {
                    activeSheet = entry
                }
            }
        }

        // Trigger sheet
        handleOpenPanel(id: "sheet1")
        #expect(activeSheet?.id == "sheet1")
        #expect(activePage == nil)
        #expect(showPage == false)

        // Reset
        activeSheet = nil

        // Trigger page
        handleOpenPanel(id: "page1")
        #expect(activeSheet == nil)
        #expect(activePage?.id == "page1")
        #expect(showPage == true)

        // Trigger non-existent panel
        activeSheet = nil
        activePage = nil
        showPage = false
        handleOpenPanel(id: "unknown")
        #expect(activeSheet == nil)
        #expect(activePage == nil)
        #expect(showPage == false)
    }

    @Test func testPanelCustomBlockStyleInterception() {
        var intercepted = false
        var capturedPanel: MarkdownPanel?

        let customBlockStyle = MarkdownBlockStyle { config in
            if case .panel(let panel) = config.type {
                intercepted = true
                capturedPanel = panel
                return AnyView(Text("Custom Panel Wrapper: \(panel.title ?? "")"))
            }
            return nil
        }

        let panel = MarkdownPanel(id: "p1", title: "Custom Title", displayMode: .sheet)
        let config = MarkdownBlockConfiguration(
            content: AnyView(Text("Panel Content")),
            type: .panel(panel)
        )

        _ = customBlockStyle.render(config, fallback: MarkdownBlockStyle.defaultStyle)
        #expect(intercepted == true)
        #expect(capturedPanel?.id == "p1")
        #expect(capturedPanel?.title == "Custom Title")
    }

    @Test func testPanelMultiplatformRendering() {
        let md = """
        # Main Title

        Click below to inspect product specifications:
        [View Specs](markdown://panel?id=specs)

        >>> specs
        title: Specifications
        displayMode: sheet
        ---
        ### Technical Specifications
        - **CPU**: 8-Core
        - **RAM**: 16 GB
        - **Storage**: 512 GB SSD
        >>>
        """

        let view = MarkdownView(markdown: md)
            .frame(width: 380)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }
}
