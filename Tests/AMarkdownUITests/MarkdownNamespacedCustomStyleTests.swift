//
//  MarkdownNamespacedCustomStyleTests.swift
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

@Suite("Namespaced Custom Style & Dynamic Properties Tests")
@MainActor
struct MarkdownNamespacedCustomStyleTests {

    @MainActor
    private func render<V: View>(_ view: V) -> Bool {
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(x: 0, y: 0, width: 375, height: 600)
        hosting.layout()
        return hosting.frame.width > 0
        #else
        let controller = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 375, height: 600))
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        return controller.view.bounds.width > 0
        #endif
    }

    private func parseBlocks(_ markdown: String) -> [ParsedBlockType] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks
    }

    // MARK: - 1. MarkdownStyleIdentifier Tests

    @Test func testStyleIdentifierParsing() {
        // Namespaced styles
        let appStat = MarkdownStyleIdentifier("app:statCard")
        #expect(appStat.namespace == "app")
        #expect(appStat.name == "statCard")
        #expect(appStat.rawValue == "app:statCard")
        #expect(appStat.isAppSpecific == true)

        let customOtp = MarkdownStyleIdentifier("custom:splitOtp")
        #expect(customOtp.namespace == "custom")
        #expect(customOtp.name == "splitOtp")
        #expect(customOtp.isAppSpecific == true)

        // Core / unprefixed styles
        let card = MarkdownStyleIdentifier("card")
        #expect(card.namespace == nil)
        #expect(card.name == "card")
        #expect(card.rawValue == "card")
        #expect(card.isAppSpecific == false)

        let primary = MarkdownStyleIdentifier("primary")
        #expect(primary.namespace == nil)
        #expect(primary.name == "primary")
        #expect(primary.isAppSpecific == false)

        // Trimming whitespace
        let trimmed = MarkdownStyleIdentifier("  app:banner  ")
        #expect(trimmed.namespace == "app")
        #expect(trimmed.name == "banner")
        #expect(trimmed.rawValue == "app:banner")
    }

    @Test func testStyleIdentifierMatching() {
        let identifier = MarkdownStyleIdentifier("app:lineChart")

        // Exact match
        #expect(identifier.matches("app:lineChart"))
        #expect(!identifier.matches("app:barChart"))

        // Wildcard namespace match
        #expect(identifier.matches("app:*"))
        #expect(!identifier.matches("other:*"))

        // Universal wildcard
        #expect(identifier.matches("*"))

        // Name-only match when target is unprefixed
        #expect(identifier.matches("lineChart"))
        #expect(!identifier.matches("barChart"))

        // Built-in style matching
        let coreCard = MarkdownStyleIdentifier("card")
        #expect(coreCard.matches("card"))
        #expect(coreCard.matches("*"))
        #expect(!coreCard.matches("app:*"))
    }

    // MARK: - 2. Custom Group Element (:::) Tests

    @Test func testCustomGroupParsingAndDynamicAttributes() {
        let md = """
        ::: revenueChart
        style: app:statCard
        timeframe: 7d
        metric: revenue
        currency: USD
        trend: positive
        ---
        ## $128,500
        +14.2% vs last week
        :::
        """

        let blocks = parseBlocks(md)

        guard let firstBlock = blocks.first,
              case .group(let group, let innerBlocks) = firstBlock else {
            Issue.record("Expected .group block to be parsed")
            return
        }

        #expect(group.id == "revenueChart")
        #expect(group.styleIdentifier == MarkdownStyleIdentifier("app:statCard"))
        #expect(group.styleIdentifier.isAppSpecific == true)
        #expect(group.attributes["style"] == "app:statCard")
        #expect(group.attributes["timeframe"] == "7d")
        #expect(group.attributes["metric"] == "revenue")
        #expect(group.attributes["currency"] == "USD")
        #expect(group.attributes["trend"] == "positive")
        #expect(group.rawBody.contains("$128,500"))
        #expect(!innerBlocks.isEmpty)
    }

    @Test func testCustomGroupStyleHostRegistrationAndRendering() {
        let md = """
        ::: statsBlock
        style: app:statCard
        metric: 42
        variant: highlighted
        ---
        Custom stat content
        :::
        """

        var capturedConfig: MarkdownGroupConfiguration?

        let view = MarkdownView(markdown: md)
            .registerMarkdownGroupStyle("app:statCard") { config in
                capturedConfig = config
                return VStack(alignment: .leading) {
                    Text("Stat: \(config.attributes["metric"] ?? "")")
                    config.content
                }
                .padding(16)
                .background(Color.blue.opacity(0.1))
            }

        #expect(render(view))
        #expect(capturedConfig != nil)
        #expect(capturedConfig?.id == "statsBlock")
        #expect(capturedConfig?.style.rawValue == "app:statCard")
        #expect(capturedConfig?.attributes["metric"] == "42")
        #expect(capturedConfig?.attributes["variant"] == "highlighted")
    }

    @Test func testCustomGroupFourTierResolutionPriority() {
        // Tier 1: Host app exact match wins over built-in
        var tier1Called = false
        let md1 = """
        ::: card1
        style: app:myCard
        ---
        Content 1
        :::
        """
        let view1 = MarkdownView(markdown: md1)
            .registerMarkdownGroupStyle("app:myCard") { config in
                tier1Called = true
                return Text("Tier 1 Rendered")
            }
        #expect(render(view1))
        #expect(tier1Called == true)

        // Tier 2: Built-in Core Archetype (e.g. "card") wins when unprefixed
        var customCardCalled = false
        let md2 = """
        ::: card2
        style: card
        ---
        Content 2
        :::
        """
        let view2 = MarkdownView(markdown: md2)
            .registerMarkdownGroupStyle("card") { config in
                customCardCalled = true
                return Text("Hijacked Core Card")
            }
        #expect(render(view2))
        // Built-in core archetypes take precedence for unprefixed "card"
        #expect(customCardCalled == false)

        // Tier 3: Unprefixed custom style in host registry matches when not a core archetype
        var tier3Called = false
        let md3 = """
        ::: badgeGroup
        style: app:badgeList
        ---
        Badge content
        :::
        """
        let view3 = MarkdownView(markdown: md3)
            .registerMarkdownGroupStyle("badgeList") { config in
                tier3Called = true
                return Text("Tier 3 Unprefixed Match")
            }
        #expect(render(view3))
        #expect(tier3Called == true)
    }

    // MARK: - 3. Custom Action / Button Element (!!!) Tests

    @Test func testCustomActionParsingAndDynamicAttributes() {
        let md = """
        !!! upgradeButton
        style: app:pillWithIcon
        icon: star.fill
        variant: primary
        trigger: event:upgradeTapped
        full: true
        ---
        Upgrade to Pro
        !!!
        """

        let blocks = parseBlocks(md)

        guard let firstBlock = blocks.first,
              case .action(let action, let innerBlocks) = firstBlock else {
            Issue.record("Expected .action block to be parsed")
            return
        }

        #expect(action.id == "upgradeButton")
        #expect(action.styleIdentifier == MarkdownStyleIdentifier("app:pillWithIcon"))
        #expect(action.styleIdentifier.isAppSpecific == true)
        #expect(action.full == true)
        #expect(action.attributes["style"] == "app:pillWithIcon")
        #expect(action.attributes["icon"] == "star.fill")
        #expect(action.attributes["variant"] == "primary")
        #expect(action.attributes["full"] == "true")
        #expect(!innerBlocks.isEmpty)
    }

    @Test func testCustomActionHostRegistrationAndPerformCallback() async {
        var capturedConfig: MarkdownActionConfiguration?
        var actionExecuted = false

        let action = MarkdownAction(
            id: "customCta",
            triggers: [.event(name: "fastAction")],
            style: .custom("app:pillWithIcon"),
            attributes: ["icon": "bolt.fill", "style": "app:pillWithIcon"],
            styleIdentifier: MarkdownStyleIdentifier("app:pillWithIcon")
        )

        let actionView = MarkdownActionView(action: action, links: []) {
            Text("Fast Track")
        }
        .environment(\.markdownAction) { trigger in
            if case .event(let name) = trigger, name == "fastAction" {
                actionExecuted = true
            }
            return true
        }
        .registerMarkdownActionStyle("app:pillWithIcon") { config in
            capturedConfig = config
            return Button(action: config.perform) {
                HStack {
                    Image(systemName: config.attributes["icon"] ?? "circle")
                    config.label
                }
            }
        }

        #expect(render(actionView))
        #expect(capturedConfig != nil)
        #expect(capturedConfig?.id == "customCta")
        #expect(capturedConfig?.attributes["icon"] == "bolt.fill")

        // Execute perform closure
        capturedConfig?.perform()
        try? await Task.sleep(nanoseconds: 50_000_000)
        #expect(actionExecuted == true)
    }

    // MARK: - 4. Custom Form Input Element (???) Tests

    @Test func testCustomInputParsingAndDynamicAttributes() {
        let md = """
        ??? otpPin
        style: app:splitOtp
        format: digits
        mask: •
        label: Security Code
        ---
        Enter the 6-digit code sent to your phone
        ???
        """

        let blocks = parseBlocks(md)

        guard let firstBlock = blocks.first,
              case .input(let input, _) = firstBlock else {
            Issue.record("Expected .input block to be parsed")
            return
        }

        #expect(input.id == "otpPin")
        #expect(input.styleIdentifier == MarkdownStyleIdentifier("app:splitOtp"))
        #expect(input.styleIdentifier.isAppSpecific == true)
        #expect(input.label == "Security Code")
        #expect(input.attributes["style"] == "app:splitOtp")
        #expect(input.attributes["format"] == "digits")
        #expect(input.attributes["mask"] == "•")
        #expect(input.attributes["label"] == "Security Code")
    }

    @Test func testCustomInputHostRegistrationAndReactiveBinding() {
        var capturedConfig: MarkdownInputConfiguration?
        var stateValues: [String: MarkdownVariable] = [
            "secretPin": .string("initial")
        ]

        let stateBinding = Binding<[String: MarkdownVariable]>(
            get: { stateValues },
            set: { stateValues = $0 }
        )

        let input = MarkdownInput(
            id: "secretPin",
            typeOf: .text(TextConfig(widget: .text(valueType: .string, isSecure: false, inputMask: nil), placeholder: nil)),
            label: "PIN Code",
            style: .custom("app:splitOtp"),
            attributes: ["mask": "•", "style": "app:splitOtp"],
            styleIdentifier: MarkdownStyleIdentifier("app:splitOtp")
        )

        let inputView = MarkdownInputView(input: input) {
            Text("Please enter PIN")
        }
        .environment(\.markdownValueById, stateBinding)
        .registerMarkdownInputStyle("app:splitOtp") { config in
            capturedConfig = config
            return VStack {
                Text(config.label ?? "")
                TextField("OTP", text: config.value)
                config.notes
            }
        }

        #expect(render(inputView))
        #expect(capturedConfig != nil)
        #expect(capturedConfig?.id == "secretPin")
        #expect(capturedConfig?.style.rawValue == "app:splitOtp")
        #expect(capturedConfig?.attributes["mask"] == "•")
        #expect(capturedConfig?.value.wrappedValue == "initial")

        // Mutate two-way binding directly
        capturedConfig?.value.wrappedValue = "987654"
        #expect(stateValues["secretPin"]?.stringValue == "987654")
    }

    @Test func testCustomInputValidationRuleIntegration() {
        var inputErrorCaptured: String?
        var formErrors: [String: String] = [
            "phoneField": "Phone number cannot be empty"
        ]

        let errorsBinding = Binding<[String: String]>(
            get: { formErrors },
            set: { formErrors = $0 }
        )

        let input = MarkdownInput(
            id: "phoneField",
            typeOf: .text(TextConfig(widget: .text(valueType: .string, isSecure: false, inputMask: nil), placeholder: nil)),
            label: "Phone Number",
            style: .custom("app:phoneInput"),
            attributes: ["style": "app:phoneInput"],
            styleIdentifier: MarkdownStyleIdentifier("app:phoneInput")
        )

        let inputView = MarkdownInputView(input: input) {
            Text("Enter digits")
        }
        .environment(\.markdownInputErrors, errorsBinding)
        .registerMarkdownInputStyle("app:phoneInput") { config in
            inputErrorCaptured = config.errorMessage
            return Text("Phone field: \(config.errorMessage ?? "Valid")")
        }

        #expect(render(inputView))
        #expect(inputErrorCaptured == "Phone number cannot be empty")
    }

    // MARK: - 5. Backward Compatibility & Built-in Archetypes Integrity

    @Test func testBuiltInArchetypesRetainDefaultBehavior() {
        let md = """
        ::: card
        style: card
        ---
        Standard Card Content
        :::

        !!! standardBtn
        style: primary
        ---
        Submit
        !!!

        ??? standardText
        typeOf: text
        type: string
        label: Username
        ---
        Helper text
        ???
        """

        let view = MarkdownView(markdown: md)
        #expect(render(view))
    }

    // MARK: - 6. MarkdownCustomBody Unified Helper Tests

    struct SampleDataModel: Codable, Equatable {
        let title: String
        let count: Int
    }

    @Test func testMarkdownCustomBodyAccessors() throws {
        let rawContent = """
        # Comment header
        title: Sample Item
        count: 42
        // Another comment

        itemA,100,active
        itemB,200,inactive
        """

        let body = MarkdownCustomBody(rawContent)
        #expect(body.raw == rawContent)
        #expect(body.description == rawContent)
        #expect(!body.isEmpty)

        // Trimmed lines filter comments and whitespace
        let trimmed = body.trimmedLines
        #expect(trimmed.count == 4)
        #expect(trimmed[0] == "title: Sample Item")
        #expect(trimmed[1] == "count: 42")
        #expect(trimmed[2] == "itemA,100,active")
        #expect(trimmed[3] == "itemB,200,inactive")

        // Key-Values extraction
        let kv = body.keyValues
        #expect(kv["title"] == "Sample Item")
        #expect(kv["count"] == "42")

        // Table / CSV extraction
        let table = body.table(delimiter: ",")
        #expect(table.count == 4)
        #expect(table[2] == ["itemA", "100", "active"])
        #expect(table[3] == ["itemB", "200", "inactive"])

        // JSON decoding
        let jsonBody = MarkdownCustomBody("""
        {
            "title": "Decoded Payload",
            "count": 99
        }
        """)
        let decoded = try jsonBody.decodeJSON(SampleDataModel.self)
        #expect(decoded.title == "Decoded Payload")
        #expect(decoded.count == 99)
    }

    @Test func testGroupWithMarkdownCustomBodyIntegration() {
        let md = """
        ::: salesChart
        style: app:chart
        ---
        Jan: 100
        Feb: 200
        Mar: 300
        :::
        """

        var capturedBody: MarkdownCustomBody?

        let view = MarkdownView(markdown: md)
            .registerMarkdownGroupStyle("app:chart") { config in
                capturedBody = config.body
                return Text("Chart: \(config.body.keyValues.count) items")
            }

        #expect(render(view))
        #expect(capturedBody != nil)
        #expect(capturedBody?.keyValues["Jan"] == "100")
        #expect(capturedBody?.keyValues["Feb"] == "200")
        #expect(capturedBody?.keyValues["Mar"] == "300")
    }

    @Test func testActionWithMarkdownCustomBodyIntegration() {
        let md = """
        !!! customCta
        style: app:smartButton
        ---
        payload: executeQuickAction
        badge: 5
        !!!
        """

        var capturedBody: MarkdownCustomBody?

        let view = MarkdownView(markdown: md)
            .registerMarkdownActionStyle("app:smartButton") { config in
                capturedBody = config.body
                return Button(action: config.perform) {
                    Text("Badge: \(config.body.keyValues["badge"] ?? "")")
                }
            }

        #expect(render(view))
        #expect(capturedBody != nil)
        #expect(capturedBody?.keyValues["payload"] == "executeQuickAction")
        #expect(capturedBody?.keyValues["badge"] == "5")
    }

    @Test func testInputWithMarkdownCustomBodyIntegration() throws {
        let md = """
        ??? optionPicker
        style: app:jsonPicker
        ---
        {
            "title": "Selected Profile",
            "count": 7
        }
        ???
        """

        var capturedModel: SampleDataModel?

        let view = MarkdownView(markdown: md)
            .registerMarkdownInputStyle("app:jsonPicker") { config in
                if let model = try? config.body.decodeJSON(SampleDataModel.self) {
                    capturedModel = model
                }
                return Text("Picker: \(capturedModel?.title ?? "None")")
            }

        #expect(render(view))
        #expect(capturedModel != nil)
        #expect(capturedModel?.title == "Selected Profile")
        #expect(capturedModel?.count == 7)
    }
}
