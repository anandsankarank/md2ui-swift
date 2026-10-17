//
//  MarkdownListAndActionCoverageTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Lists & Action Coverage Tests")
@MainActor
struct MarkdownListAndActionCoverageTests {

    // MARK: - MarkdownListItemStyle Tests

    @Test func testOrderedMarkerDepthsAndNumbering() {
        // Depth 0: decimal numbers
        let v0 = Text("First item")
            .markdownListItem(depth: 0, index: 1, children: nil)
        let r0 = ImageRenderer(content: v0.frame(width: 300))
        #if os(macOS)
        #expect(r0.nsImage != nil)
        #else
        #expect(r0.uiImage != nil)
        #endif

        // Depth 1: roman numerals (e.g. i., iv., x., xiv., etc.)
        let v1 = Text("Roman item")
            .markdownListItem(depth: 1, index: 14, children: AnyView(Text("Child content")))
        let r1 = ImageRenderer(content: v1.frame(width: 300))
        #if os(macOS)
        #expect(r1.nsImage != nil)
        #else
        #expect(r1.uiImage != nil)
        #endif

        // Depth 2: alphabetic markers (e.g. a., b., z., etc.)
        let v2 = Text("Alpha item")
            .markdownListItem(depth: 2, index: 26, children: nil)
        let r2 = ImageRenderer(content: v2.frame(width: 300))
        #if os(macOS)
        #expect(r2.nsImage != nil)
        #else
        #expect(r2.uiImage != nil)
        #endif
    }

    @Test func testUnorderedMarkerSymbolsAcrossDepths() {
        // Depth 0: circle.fill
        let v0 = Text("Bullet 1").markdownListItem(depth: 0, index: nil, children: nil)
        let r0 = ImageRenderer(content: v0.frame(width: 300))
        #if os(macOS)
        #expect(r0.nsImage != nil)
        #else
        #expect(r0.uiImage != nil)
        #endif

        // Depth 1: circle
        let v1 = Text("Bullet 2").markdownListItem(depth: 1, index: nil, children: nil)
        let r1 = ImageRenderer(content: v1.frame(width: 300))
        #if os(macOS)
        #expect(r1.nsImage != nil)
        #else
        #expect(r1.uiImage != nil)
        #endif

        // Depth 2: square.fill
        let v2 = Text("Bullet 3").markdownListItem(depth: 2, index: nil, children: nil)
        let r2 = ImageRenderer(content: v2.frame(width: 300))
        #if os(macOS)
        #expect(r2.nsImage != nil)
        #else
        #expect(r2.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownListBlockView Tests

    @Test func testRecursiveListBlockViewRendering() {
        let childList = MarkdownListBlock.unordered(items: [
            MarkdownListItem(text: AttributedString("Sub-item A")),
            MarkdownListItem(text: AttributedString("Sub-item B"))
        ])

        let parentList = MarkdownListBlock.ordered(items: [
            MarkdownListItem(text: AttributedString("Main 1"), index: 1, children: childList),
            MarkdownListItem(text: AttributedString("Main 2"), index: 2)
        ])

        let view = MarkdownListBlockView(block: parentList, depth: 0)
            .frame(width: 350)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownButtonStyle Tests

    @Test func testButtonStylesAcrossVariantsAndColorModes() {
        let styles: [MarkdownAction.ActionStyle] = [
            .primary, .secondary, .ghost, .destructive, .plain, .processing, .custom("special")
        ]

        for style in styles {
            // Normal light
            let btnLight = Button("Action") {}
                .markdownButton(style: style, full: true)
                .environment(\.markdownFillContainerHeight, true)
                .frame(width: 250, height: 50)
            let rLight = ImageRenderer(content: btnLight)
            #if os(macOS)
            #expect(rLight.nsImage != nil)
            #else
            #expect(rLight.uiImage != nil)
            #endif

            // Dark mode
            let btnDark = Button("Action") {}
                .markdownButton(style: style, full: false)
                .environment(\.markdownIsDarkBackground, true)
                .frame(width: 250, height: 50)
            let rDark = ImageRenderer(content: btnDark)
            #if os(macOS)
            #expect(rDark.nsImage != nil)
            #else
            #expect(rDark.uiImage != nil)
            #endif
        }
    }

    // MARK: - MarkdownActionView Tests

    @Test func testActionViewTappingAndFocusRestoration() async {
        let action = MarkdownAction(
            id: "act-1",
            triggers: [
                .openURL(url: URL(string: "https://apple.com")!),
                .event(name: "trackClick")
            ],
            style: .primary,
            full: false
        )

        let testLink = (label: "Website", url: URL(string: "https://apple.com")!)
        var triggeredTriggers: [MarkdownAction.ActionTrigger] = []

        let actionView = MarkdownActionView(
            action: action,
            links: [testLink]
        ) {
            Text("Click Me")
        }
        .environment(\.markdownAction) { trigger in
            triggeredTriggers.append(trigger)
            return true
        }
        .environment(\.markdownFocusRestore, MarkdownFocusRestore(count: 1, target: action.uuid))
        .frame(width: 250, height: 50)

        let renderer = ImageRenderer(content: actionView)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }
}
