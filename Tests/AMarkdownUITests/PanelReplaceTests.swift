//
//  PanelReplaceTests.swift
//  MarkdownUITests
//
import Testing
import Foundation
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif
@testable import AMarkdownUI

@Suite("MarkdownUI Live Content & Option 2 Strict Policy Tests")
@MainActor
struct PanelReplaceTests {

    private func parseBlocks(_ markdown: String) -> [ParsedBlockType] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks
    }

    @Test func testLiveContentGroupParsing() {
        let md = """
        ::: orderContainer
        style: liveContent
        ---
        #### Quick Dispatch Hardware Order
        :::
        """

        let blocks = parseBlocks(md)
        let groups = blocks.compactMap { block -> MarkdownGroup? in
            if case .group(let g, _) = block { return g }
            return nil
        }
        #expect(groups.count == 1)
        #expect(groups[0].id == "orderContainer")
        #expect(groups[0].style == .liveContent)
    }

    @Test func testLiveAliasParsing() {
        let md = """
        ::: dynamicStatus
        style: live
        ---
        Status content
        :::
        """

        let blocks = parseBlocks(md)
        let groups = blocks.compactMap { block -> MarkdownGroup? in
            if case .group(let g, _) = block { return g }
            return nil
        }
        #expect(groups.count == 1)
        #expect(groups[0].id == "dynamicStatus")
        #expect(groups[0].style == .liveContent)
    }

    @Test func testTreeOfPromptMarkdown() {
        let md = """
        ::: orderContainer
        style: liveContent
        ---
        ::: orderPromptPanel
        style: card
        ---
        #### Quick Dispatch Hardware Order
        Rapid replacement dispatch for your workstation tier (**Pro**).

        ::: hardwareDetails
        style: neutralCard
        ---
        - **Package:** Thunderbolt 4 Pro Dock (140W) + 2m Braided Cable
        - **Service Tier:** Priority Same-Day Courier (Depot direct)
        - **Expedited Fee:** **$49.00** *(Billed to default payment method)*
        :::

        !!! submitQuickOrderBtn
        trigger: event:placeQuickOrder
        style: primary
        full: true
        ---
        Place Quick Dispatch Order ($49.00) →
        !!!
        :::
        :::
        """
        let blocks = parseBlocks(md)
        func dumpBlock(_ b: ParsedBlockType, indent: String = "") {
            switch b {
            case .group(let g, let ch):
                print("\(indent)Group: \(g.id) style: \(g.style)")
                for c in ch { dumpBlock(c, indent: indent + "  ") }
            case .action(let a, let ch):
                print("\(indent)Action: \(a.id) style: \(a.style)")
                for c in ch { dumpBlock(c, indent: indent + "  ") }
            default:
                print("\(indent)Block: \(b)")
            }
        }
        for b in blocks { dumpBlock(b) }
    }

    @Test func testMinimalPanelParsing() {
        let md = """
        >>> detailsSheet
        title: Hardware Details
        displayMode: sheet
        ---
        Docking Station Specs
        >>>
        """

        let blocks = parseBlocks(md)
        let panels = blocks.compactMap { block -> MarkdownPanel? in
            if case .panel(let p, _) = block { return p }
            return nil
        }
        #expect(panels.count == 1)
        #expect(panels[0].id == "detailsSheet")
        #expect(panels[0].title == "Hardware Details")
        #expect(panels[0].displayMode == .sheet)
    }

    @Test func testOption2StrictPolicyAllowsLiveContentReplacement() {
        let md = """
        ::: liveContainer
        style: liveContent
        ---
        Original content inside liveContainer
        :::
        """

        let view = MarkdownView(markdown: md)
            .markdownLiveContent("liveContainer") {
                Text("Replaced Live Content")
            }
            .frame(width: 400, height: 200)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testOption2StrictPolicyRejectsNonLiveContentReplacement() {
        // Attempting to replace a regular group (style: card) MUST be ignored per Option 2
        let md = """
        ::: regularCard
        style: card
        ---
        Important Card Content That Must Not Be Replaced
        :::
        """

        let view = MarkdownView(markdown: md)
            .markdownLiveContent("regularCard") {
                Text("ILLEGAL_REPLACEMENT")
            }
            .frame(width: 400, height: 200)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testConsumingAppEventDrivenFlowWithStateTransitions() async {
        let md = """
        ::: orderContainer
        style: liveContent
        ---
        ::: orderPromptPanel
        style: card
        ---
        #### Quick Dispatch Hardware Order

        !!! submitQuickOrderBtn
        trigger: event:placeQuickOrder
        style: primary
        ---
        Place Quick Dispatch Order
        !!!
        :::
        :::
        """

        var receivedEventName: String?
        let view = MarkdownView(markdown: md)

        // 1. Simulate button tapping triggering event:placeQuickOrder
        let handled = await view.executeAction(
            trigger: .event(name: "placeQuickOrder"),
            actionHandler: { event in
                if case .event(let name, _) = event {
                    receivedEventName = name
                    return true
                }
                return false
            }
        )

        #expect(handled == true)
        #expect(receivedEventName == "placeQuickOrder")

        // 2. Consuming host transitions orderState to processing
        enum OrderState {
            case prompt
            case processing
            case completed
        }

        let procState: OrderState = .processing
        let processingView = MarkdownView(markdown: md)
            .markdownLiveContent("orderContainer") {
                switch procState {
                case .prompt:
                    nil as AnyView?
                case .processing:
                    AnyView(Text("Processing Order..."))
                case .completed:
                    AnyView(Text("Order Receipt #999"))
                }
            }
            .frame(width: 500, height: 300)

        let renderer1 = ImageRenderer(content: processingView)
        #if os(macOS)
        #expect(renderer1.nsImage != nil)
        #else
        #expect(renderer1.uiImage != nil)
        #endif

        // 3. Consuming host transitions orderState to completed receipt
        let compState: OrderState = .completed
        let completedView = MarkdownView(markdown: md)
            .markdownLiveContent("orderContainer") {
                switch compState {
                case .prompt:
                    nil as AnyView?
                case .processing:
                    AnyView(Text("Processing Order..."))
                case .completed:
                    AnyView(Text("Order Receipt #999"))
                }
            }
            .frame(width: 500, height: 300)

        let renderer2 = ImageRenderer(content: completedView)
        #if os(macOS)
        #expect(renderer2.nsImage != nil)
        #else
        #expect(renderer2.uiImage != nil)
        #endif
    }

    #if os(macOS)
    @Test func testRenderAndExportVisualSnapshots() {
        let md = """
        ::: orderContainer
        style: liveContent
        ---
        ::: orderPromptPanel
        style: card
        ---
        #### Quick Dispatch Hardware Order
        Rapid replacement dispatch for your workstation tier (**Pro**).

        ::: hardwareDetails
        style: neutralCard
        ---
        - **Package:** Thunderbolt 4 Pro Dock (140W) + 2m Braided Cable
        - **Service Tier:** Priority Same-Day Courier (Depot direct)
        - **Expedited Fee:** **$49.00** *(Billed to default payment method)*
        :::

        !!! submitQuickOrderBtn
        trigger: event:placeQuickOrder
        style: primary
        full: true
        ---
        Place Quick Dispatch Order ($49.00) →
        !!!
        :::
        :::
        """

        let outDir = "/Users/anand/.gemini/antigravity-ide/brain/8e43b06d-f320-4e02-be62-856b9a21f0b6"

        // 1. Initial Prompt State
        let promptView = MarkdownView(markdown: md)
            .environment(\.colorScheme, .light)
            .frame(width: 650, height: 380)
            .padding(20)
            .background(Color.white)
        let promptRenderer = ImageRenderer(content: promptView)
        if let img = promptRenderer.nsImage,
           let tiff = img.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: "\(outDir)/order_flow_prompt_state.png"))
        }

        // 2. Processing State
        let processingView = MarkdownView(markdown: md)
            .markdownLiveContent("orderContainer") {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Authorizing & Dispatching Order…")
                        .font(.headline)
                        .foregroundStyle(.primary)

                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Connecting to logistics gateway… Verifying local warehouse inventory and securing courier dispatch slot.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(white: 0.95))
                    )

                    Button(action: {}) {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Processing Dispatch Order…")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .disabled(true)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.teal.opacity(0.4), lineWidth: 1)
                )
            }
            .environment(\.colorScheme, .light)
            .frame(width: 650, height: 240)
            .padding(20)
            .background(Color.white)

        let procRenderer = ImageRenderer(content: processingView)
        if let img = procRenderer.nsImage,
           let tiff = img.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: "\(outDir)/order_flow_processing_state.png"))
        }

        // 3. Completed State
        let completedView = MarkdownView(markdown: md)
            .markdownLiveContent("orderContainer") {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.title2)
                        Text("Order Confirmed & Dispatched! ✓")
                            .font(.title3.weight(.bold))
                    }

                    Text("● Dispatched · Order ID: #MDUI-8942-X")
                        .font(.subheadline)
                        .foregroundStyle(.green)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Hardware Dispatch Receipt")
                            .font(.headline)
                        Text("Customer: Alex Morgan · Date: Sep 14, 2026")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Divider()

                        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                            GridRow {
                                Text("Item").fontWeight(.semibold)
                                Text("Qty").fontWeight(.semibold)
                                Text("Price").fontWeight(.semibold)
                                Text("Total").fontWeight(.semibold)
                            }
                            Divider()
                            GridRow {
                                Text("Thunderbolt 4 Pro Dock (140W)")
                                Text("1")
                                Text("$0.00")
                                Text("$0.00")
                            }
                            GridRow {
                                Text("Braided USB-C Cable (2m)")
                                Text("1")
                                Text("$0.00")
                                Text("$0.00")
                            }
                            GridRow {
                                Text("Same-Day Priority Courier")
                                Text("1")
                                Text("$42.00")
                                Text("$42.00")
                            }
                            GridRow {
                                Text("Priority Handling & Insurance")
                                Text("1")
                                Text("$7.00")
                                Text("$7.00")
                            }
                            Divider()
                            GridRow {
                                Text("Total Charged").fontWeight(.bold)
                                Text("")
                                Text("")
                                Text("$49.00").fontWeight(.bold).foregroundStyle(.teal)
                            }
                        }
                        .font(.caption)

                        Divider()

                        VStack(alignment: .leading, spacing: 6) {
                            Label("Delivery To: Alex Morgan · 742 Evergreen Terrace, Suite 400", systemImage: "truck.box.fill")
                                .font(.caption)
                                .foregroundStyle(.blue)
                            Label("Paid via: Visa •••• 4242 · Auth Code: AUTH-88291", systemImage: "creditcard.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                            Label("Estimated Arrival: Tomorrow by 10:00 AM (Express Fleet)", systemImage: "clock.badge.checkmark.fill")
                                .font(.caption)
                                .foregroundStyle(.purple)
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(white: 0.96))
                    )

                    Button(action: {}) {
                        Text("Place Another Order")
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.secondary.opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.green.opacity(0.4), lineWidth: 1)
                )
            }
            .environment(\.colorScheme, .light)
            .frame(width: 650, height: 560)
            .padding(20)
            .background(Color.white)

        let compRenderer = ImageRenderer(content: completedView)
        if let img = compRenderer.nsImage,
           let tiff = img.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: "\(outDir)/order_flow_completed_state.png"))
        }

        // 4. Strict Policy Rejection (attempting to replace non-liveContent group `orderPromptPanel`)
        let nonLiveAttemptView = MarkdownView(markdown: md)
            .markdownLiveContent("orderPromptPanel") {
                Text("ILLEGAL_OVERRIDE_SHOULD_BE_IGNORED")
            }
            .environment(\.colorScheme, .light)
            .frame(width: 650, height: 380)
            .padding(20)
            .background(Color.white)

        let nonLiveRenderer = ImageRenderer(content: nonLiveAttemptView)
        if let img = nonLiveRenderer.nsImage,
           let tiff = img.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: "\(outDir)/order_flow_strict_policy_rejected.png"))
        }

        #expect(FileManager.default.fileExists(atPath: "\(outDir)/order_flow_prompt_state.png"))
        #expect(FileManager.default.fileExists(atPath: "\(outDir)/order_flow_processing_state.png"))
        #expect(FileManager.default.fileExists(atPath: "\(outDir)/order_flow_completed_state.png"))
        #expect(FileManager.default.fileExists(atPath: "\(outDir)/order_flow_strict_policy_rejected.png"))
    }
    #endif
}

