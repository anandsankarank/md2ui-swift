//
//  MarkdownModalAndSheetTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#else
import UIKit
#endif

@Suite("MarkdownUI Modal, Sheet & Page Style Tests")
@MainActor
struct MarkdownModalAndSheetTests {

    @MainActor
    private func render<V: View>(_ view: V) -> Bool {
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(x: 0, y: 0, width: 360, height: 400)
        hosting.layout()
        return hosting.frame.width > 0
        #else
        let controller = UIHostingController(rootView: view)
        controller.view.frame = CGRect(x: 0, y: 0, width: 360, height: 400)
        controller.view.layoutIfNeeded()
        return controller.view.bounds.width > 0
        #endif
    }

    @Test func testFootnoteStyleModifierRendering() {
        let view = Text("Footnote body text")
            .markdownFootnote(title: "Footnote 1")
            .frame(width: 320, height: 240)

        #expect(render(view))
    }

    @Test func testSheetStyleModifierRenderingWithTitle() {
        let view = VStack {
            Text("Sheet content line 1")
            Text("Sheet content line 2")
        }
        .markdownSheet("Terms & Conditions")
        .frame(width: 360, height: 400)

        #expect(render(view))
    }

    @Test func testSheetStyleModifierRenderingWithoutTitle() {
        let view = Text("Anonymous Sheet")
            .markdownSheet(nil)
            .frame(width: 360, height: 300)

        #expect(render(view))
    }

    @Test func testPageStyleModifierRenderingWithTitle() {
        let view = Text("Page article content")
            .markdownPage("Documentation Article")
            .frame(width: 400, height: 500)

        #expect(render(view))
    }

    @Test func testPageStyleModifierRenderingWithoutTitle() {
        let view = Text("Untitled Page")
            .markdownPage(nil)
            .frame(width: 400, height: 500)

        #expect(render(view))
    }
}
