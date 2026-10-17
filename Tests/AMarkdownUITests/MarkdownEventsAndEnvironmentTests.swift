//
//  MarkdownEventsAndEnvironmentTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Events, Environment & Palettes Tests")
@MainActor
struct MarkdownEventsAndEnvironmentTests {

    // MARK: - MarkdownActionEvent Tests

    @Test func testMarkdownActionEventPayloads() async {
        let submitEvent = MarkdownActionEvent.submit(id: "form-1", ["name": .string("Alice")])

        if case .submit(let id, let values) = submitEvent {
            #expect(id == "form-1")
            #expect(values["name"] == .string("Alice"))
        } else {
            Issue.record("Expected .submit event")
        }

        let view = Text("Action View")
            .onMarkdownActionEvent { event in
                _ = event
                return true
            }

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownTelemetricEvent Tests

    @Test func testMarkdownTelemetricEventAllCases() {
        // 1. Footnote
        let fn = MarkdownTelemetricEvent.footnoteClicked(id: "fn-1")
        if case .footnoteClicked(let id) = fn {
            #expect(id == "fn-1")
        }

        // 2. Action triggers
        let trigSubmit = MarkdownActionTrigger.submit(formId: "login")
        let trigURL = MarkdownActionTrigger.openURL(url: URL(string: "https://example.com")!)
        let trigPanel = MarkdownActionTrigger.openPanel(panelId: "p1")
        let trigEvent = MarkdownActionTrigger.event(name: "customEv")

        #expect(trigSubmit == .submit(formId: "login"))
        #expect(trigURL == .openURL(url: URL(string: "https://example.com")!))
        #expect(trigPanel == .openPanel(panelId: "p1"))
        #expect(trigEvent == .event(name: "customEv"))

        let evAction = MarkdownTelemetricEvent.actionTriggered(action: trigPanel)
        if case .actionTriggered(let action) = evAction {
            #expect(action == .openPanel(panelId: "p1"))
        }

        // 3. Input change
        let evInput = MarkdownTelemetricEvent.inputChanged(
            id: "chk-1",
            type: .toggle(ToggleConfig()),
            change: .selected
        )
        if case .inputChanged(let id, _, let change) = evInput {
            #expect(id == "chk-1")
            #expect(change == .selected)
        }

        // 4. Accordion toggle
        let evAccordion = MarkdownTelemetricEvent.accordionToggled(
            id: "acc",
            itemId: "item1",
            isExpanded: true
        )
        if case .accordionToggled(let id, let itemId, let isExpanded) = evAccordion {
            #expect(id == "acc")
            #expect(itemId == "item1")
            #expect(isExpanded == true)
        }

        // View modifier registration
        let view = Text("Telemetry View")
            .onMarkdownTelemetricEvent { event in
                _ = event
            }

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownLayoutContext Tests

    @Test func testMarkdownLayoutContextProperties() {
        #expect(MarkdownLayoutContext.vertical.isFlow == false)
        #expect(MarkdownLayoutContext.vertical.fillsContainerWidth == true)
        #expect(MarkdownLayoutContext.vertical.fillsContainerHeight == false)

        #expect(MarkdownLayoutContext.horizontal.isFlow == false)
        #expect(MarkdownLayoutContext.horizontal.fillsContainerWidth == false)
        #expect(MarkdownLayoutContext.horizontal.fillsContainerHeight == false)

        #expect(MarkdownLayoutContext.flex.isFlow == true)
        #expect(MarkdownLayoutContext.flex.fillsContainerWidth == false)
        #expect(MarkdownLayoutContext.flex.fillsContainerHeight == false)

        #expect(MarkdownLayoutContext.grid.isFlow == false)
        #expect(MarkdownLayoutContext.grid.fillsContainerWidth == true)
        #expect(MarkdownLayoutContext.grid.fillsContainerHeight == true)

        #expect(MarkdownLayoutContext.auto.isFlow == false)
        #expect(MarkdownLayoutContext.auto.fillsContainerWidth == false)
        #expect(MarkdownLayoutContext.auto.fillsContainerHeight == false)

        #expect(MarkdownLayoutContext.carousel.isFlow == false)
        #expect(MarkdownLayoutContext.carousel.fillsContainerWidth == true)
        #expect(MarkdownLayoutContext.carousel.fillsContainerHeight == true)
    }

    // MARK: - MarkdownBackgroundPalette Tests

    @Test func testBackgroundPaletteGradientsAndResolution() {
        let palette = MarkdownBackgroundPalette([
            "customSolid": .solid(.blue),
            "customLinear": .linear(colors: [.red, .yellow], startPoint: .leading, endPoint: .trailing),
            "customRadial": .radial(colors: [.white, .black], center: .center, startRadius: 0, endRadius: 50),
            "customAngular": .angular(colors: [.purple, .orange], center: .center),
            "customVertical": .vertical(.green, .blue),
            "customHorizontal": .horizontal(.cyan, .indigo),
            "customDiagonal": .diagonal(.mint, .teal)
        ])

        // Custom resolution
        let solidBg = palette.background(for: "customSolid")
        #expect(solidBg != nil)
        _ = solidBg?.resolvedShapeStyle()

        let linearBg = palette.background(for: "customLinear")
        #expect(linearBg != nil)
        _ = linearBg?.resolvedShapeStyle()

        let radialBg = palette.background(for: "customRadial")
        #expect(radialBg != nil)
        _ = radialBg?.resolvedShapeStyle()

        let angularBg = palette.background(for: "customAngular")
        #expect(angularBg != nil)
        _ = angularBg?.resolvedShapeStyle()

        // Built-in resolution
        let positive = palette.background(for: "positiveGradient")
        #expect(positive != nil)
        _ = positive?.resolvedShapeStyle()

        let negative = palette.background(for: "negativeGradient")
        #expect(negative != nil)

        let neutral = palette.background(for: "neutralGradient")
        #expect(neutral != nil)

        let warning = palette.background(for: "warningGradient")
        #expect(warning != nil)

        // Non-existent
        #expect(palette.background(for: "nonExistent") == nil)

        // View modifier registration
        let view = Text("Palette View")
            .markdownBackgroundPalette(palette)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownSizePalette Tests

    @Test func testSizePaletteAllTokensAndLookup() {
        let palette = MarkdownSizePalette([
            "custom-spacing": 28,
            "mySize": 42
        ])

        // Generic scale
        #expect(palette.size(for: .zero) == 0)
        #expect(palette.size(for: .xxsMinus) == 1)
        #expect(palette.size(for: .xxs) == 2)
        #expect(palette.size(for: .xs) == 4)
        #expect(palette.size(for: .sm) == 8)
        #expect(palette.size(for: .smPlus) == 12)
        #expect(palette.size(for: .md) == 16)
        #expect(palette.size(for: .lg) == 32)
        #expect(palette.size(for: .xl) == 48)
        #expect(palette.size(for: .xxl) == 64)

        // Semantic group card tokens
        #expect(palette.size(for: .defaultCornerRadius) == 12)
        #expect(palette.size(for: .defaultBorderWidth) == 1)
        #expect(palette.size(for: .defaultShadowRadius) == 4)
        #expect(palette.size(for: .defaultVerticalSpacing) == 12)
        #expect(palette.size(for: .defaultHorizontalPadding) == 12)
        #expect(palette.size(for: .defaultVerticalPadding) == 10)

        // Custom tokens
        #expect(palette.size(for: .custom("custom-spacing")) == 28)
        #expect(palette.size(for: .custom("mySize")) == 42)
        #expect(palette.size(for: .custom("unknown")) == 0)

        // Token name lookup from string
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "zero") == .zero)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "xxs-minus") == .xxsMinus)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "xxs") == .xxs)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "xs") == .xs)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "sm") == .sm)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "sm+plus") == .smPlus)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "md") == .md)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "lg") == .lg)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "xl") == .xl)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "xxl") == .xxl)
        #expect(MarkdownSizePalette.MarkdownSize.size(for: "customName") == .custom("customName"))

        // View modifier registration
        let view = Text("Size Palette View")
            .markdownSizePalette(palette)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }
}
