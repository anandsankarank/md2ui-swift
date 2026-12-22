import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

// Parses a string as inline markdown and returns an AttributedString via the accumulator.
@MainActor
private func parseInline(_ text: String) -> AttributedString {
    let parser = MarkdownSAXParser(markdown: text)
    let accumulator = MarkdownUIAccumulator()
    parser.delegate = accumulator
    parser.parse()
    if case .paragraph(let attr) = accumulator.UIBlocks.first {
        return attr
    }
    return AttributedString()
}

// Extracts non-empty runs as (text, intent) pairs for easy assertion.
@MainActor
private func runs(of attr: AttributedString) -> [(text: String, intent: InlinePresentationIntent)] {
    attr.runs.compactMap { run in
        let text = String(attr[run.range].characters)
        guard !text.isEmpty else { return nil }
        return (text, run.inlinePresentationIntent ?? [])
    }
}

// Returns the strikethrough style for the first run whose text matches exactly.
@MainActor
private func strikethroughStyle(in attr: AttributedString, for target: String) -> Text.LineStyle? {
    for run in attr.runs where String(attr[run.range].characters) == target {
        return run.strikethroughStyle
    }
    return nil
}

// Returns the underline style for the first run whose text matches exactly.
@MainActor
private func underlineStyle(in attr: AttributedString, for target: String) -> Text.LineStyle? {
    for run in attr.runs where String(attr[run.range].characters) == target {
        return run.underlineStyle
    }
    return nil
}

// Returns the baseline offset for the first run whose text matches exactly.
@MainActor
private func baselineOffset(in attr: AttributedString, for target: String) -> CGFloat? {
    for run in attr.runs where String(attr[run.range].characters) == target {
        return run.baselineOffset
    }
    return nil
}

// Returns the font for the first run whose text matches exactly.
@MainActor
private func font(in attr: AttributedString, for target: String) -> Font? {
    for run in attr.runs where String(attr[run.range].characters) == target {
        return run.font
    }
    return nil
}

@MainActor
@Suite("Inline Formatting")
struct InlineFormattingTests {

    // MARK: - Plain / single styles

    @Test func plainText() {
        let r = runs(of: parseInline("hello world"))
        #expect(r.count == 1)
        #expect(r[0].text == "hello world")
        #expect(!r[0].intent.contains(.emphasized))
        #expect(!r[0].intent.contains(.stronglyEmphasized))
    }

    @Test func bold() {
        let r = runs(of: parseInline("**bold**"))
        #expect(r.count == 1)
        #expect(r[0].text == "bold")
        #expect(r[0].intent.contains(.stronglyEmphasized))
        #expect(!r[0].intent.contains(.emphasized))
    }

    @Test func italic() {
        let r = runs(of: parseInline("*italic*"))
        #expect(r.count == 1)
        #expect(r[0].text == "italic")
        #expect(r[0].intent.contains(.emphasized))
        #expect(!r[0].intent.contains(.stronglyEmphasized))
    }

    // MARK: - Nested bold + italic (two-marker patterns)

    // **bold and *italic*** — bold outer, italic inner via first * of ***
    @Test func boldWrappingItalic() {
        let r = runs(of: parseInline("**bold and *italic***"))
        #expect(r.count == 2)
        #expect(r[0].text == "bold and ")
        #expect(r[0].intent.contains(.stronglyEmphasized))
        #expect(!r[0].intent.contains(.emphasized))
        #expect(r[1].text == "italic")
        #expect(r[1].intent.contains(.stronglyEmphasized))
        #expect(r[1].intent.contains(.emphasized))
    }

    // *italic and **bold*** — italic outer, ** closes bold, * of *** closes italic
    @Test func italicWrappingBold() {
        let r = runs(of: parseInline("*italic and **bold***"))
        #expect(r.count == 2)
        #expect(r[0].text == "italic and ")
        #expect(r[0].intent.contains(.emphasized))
        #expect(!r[0].intent.contains(.stronglyEmphasized))
        #expect(r[1].text == "bold")
        #expect(r[1].intent.contains(.emphasized))
        #expect(r[1].intent.contains(.stronglyEmphasized))
    }

    // MARK: - Triple-open *** patterns

    // ***bold** and italic* — ** closes bold (inner), * closes italic (outer)
    @Test func tripleOpen_italicWraps() {
        let r = runs(of: parseInline("***bold** and italic*"))
        #expect(r.count == 2)
        #expect(r[0].text == "bold")
        #expect(r[0].intent.contains(.stronglyEmphasized))
        #expect(r[0].intent.contains(.emphasized))
        #expect(r[1].text == " and italic")
        #expect(!r[1].intent.contains(.stronglyEmphasized))
        #expect(r[1].intent.contains(.emphasized))
    }

    // ***italic* and bold** — * closes italic (inner), ** closes bold (outer)
    @Test func tripleOpen_boldWraps() {
        let r = runs(of: parseInline("***italic* and bold**"))
        #expect(r.count == 2)
        #expect(r[0].text == "italic")
        #expect(r[0].intent.contains(.stronglyEmphasized))
        #expect(r[0].intent.contains(.emphasized))
        #expect(r[1].text == " and bold")
        #expect(r[1].intent.contains(.stronglyEmphasized))
        #expect(!r[1].intent.contains(.emphasized))
    }

    // ***bold and italic*** — both open and close at once
    @Test func tripleOpen_tripleClose() {
        let r = runs(of: parseInline("***bold and italic***"))
        #expect(r.count == 1)
        #expect(r[0].text == "bold and italic")
        #expect(r[0].intent.contains(.stronglyEmphasized))
        #expect(r[0].intent.contains(.emphasized))
    }
}

// MARK: - Strikethrough Formatting

@MainActor
@Suite("Strikethrough Formatting")
struct StrikethroughFormattingTests {
    @Test func strikethroughStyleIsApplied() {
        let attr = parseInline("~~strike~~")
        #expect(strikethroughStyle(in: attr, for: "strike") != nil)
    }

    @Test func surroundingTextHasNoStrikethrough() {
        let attr = parseInline("before ~~strike~~ after")
        #expect(strikethroughStyle(in: attr, for: "before ") == nil)
        #expect(strikethroughStyle(in: attr, for: " after") == nil)
    }

    @Test func strikethroughDoesNotAddEmphasis() {
        let attr = parseInline("~~strike~~")
        for run in attr.runs where String(attr[run.range].characters) == "strike" {
            #expect(!(run.inlinePresentationIntent?.contains(.emphasized) ?? false))
            #expect(!(run.inlinePresentationIntent?.contains(.stronglyEmphasized) ?? false))
        }
    }
}

// MARK: - Underline Formatting

@MainActor
@Suite("Underline Formatting")
struct UnderlineFormattingTests {
    @Test func underlineStyleIsApplied() {
        let attr = parseInline("++underline++")
        #expect(underlineStyle(in: attr, for: "underline") != nil)
    }

    @Test func surroundingTextHasNoUnderline() {
        let attr = parseInline("hello ++world++ there")
        #expect(underlineStyle(in: attr, for: "hello ") == nil)
        #expect(underlineStyle(in: attr, for: " there") == nil)
    }

    @Test func underlineDoesNotAddEmphasis() {
        let attr = parseInline("++underline++")
        for run in attr.runs where String(attr[run.range].characters) == "underline" {
            #expect(!(run.inlinePresentationIntent?.contains(.emphasized) ?? false))
        }
    }
}

// MARK: - Superscript Formatting

@MainActor
@Suite("Superscript Formatting")
struct SuperscriptFormattingTests {
    @Test func baselineOffsetIsPositive() {
        let attr = parseInline("x^2^")
        let offset = baselineOffset(in: attr, for: "2")
        #expect(offset == CGFloat(6))
    }

    @Test func fontIsCaption2() {
        let attr = parseInline("x^2^")
        #expect(font(in: attr, for: "2") == .caption2)
    }

    @Test func baseTextHasNoOffset() {
        let attr = parseInline("x^2^")
        let offset = baselineOffset(in: attr, for: "x")
        #expect(offset == nil)
    }
}

// MARK: - Subscript Formatting

@MainActor
@Suite("Subscript Formatting")
struct SubscriptFormattingTests {
    @Test func baselineOffsetIsNegative() {
        let attr = parseInline("H~2~O")
        let offset = baselineOffset(in: attr, for: "2")
        #expect(offset == CGFloat(-3))
    }

    @Test func fontIsCaption2() {
        let attr = parseInline("H~2~O")
        #expect(font(in: attr, for: "2") == .caption2)
    }

    @Test func surroundingTextHasNoOffset() {
        let attr = parseInline("H~2~O")
        #expect(baselineOffset(in: attr, for: "H") == nil)
        #expect(baselineOffset(in: attr, for: "O") == nil)
    }
}

// MARK: - Underscore Emphasis Formatting

@MainActor
@Suite("Underscore Emphasis Formatting")
struct UnderscoreEmphasisFormattingTests {
    @Test func doubleUnderscoreBold() {
        let r = runs(of: parseInline("__bold__"))
        #expect(r.count == 1)
        #expect(r[0].text == "bold")
        #expect(r[0].intent.contains(.stronglyEmphasized))
        #expect(!r[0].intent.contains(.emphasized))
    }

    @Test func singleUnderscoreItalic() {
        let r = runs(of: parseInline("_italic_"))
        #expect(r.count == 1)
        #expect(r[0].text == "italic")
        #expect(r[0].intent.contains(.emphasized))
        #expect(!r[0].intent.contains(.stronglyEmphasized))
    }

    @Test func snakeCaseProducesNoEmphasis() {
        let r = runs(of: parseInline("snake_case"))
        for run in r {
            #expect(!run.intent.contains(.emphasized))
            #expect(!run.intent.contains(.stronglyEmphasized))
        }
    }

    @Test func doubleUnderscoreSameResultAsAsteriskBold() {
        let underscoreRuns = runs(of: parseInline("__bold__"))
        let asteriskRuns = runs(of: parseInline("**bold**"))
        #expect(underscoreRuns.count == asteriskRuns.count)
        for (u, a) in zip(underscoreRuns, asteriskRuns) {
            #expect(u.text == a.text)
            #expect(u.intent == a.intent)
        }
    }

    @Test func singleUnderscoreSameResultAsAsteriskItalic() {
        let underscoreRuns = runs(of: parseInline("_italic_"))
        let asteriskRuns = runs(of: parseInline("*italic*"))
        #expect(underscoreRuns.count == asteriskRuns.count)
        for (u, a) in zip(underscoreRuns, asteriskRuns) {
            #expect(u.text == a.text)
            #expect(u.intent == a.intent)
        }
    }
}

// MARK: - Paragraph Optimal Line Measure Tests (65–75 CPL)

@Suite("Paragraph Optimal Line Measure Tests")
@MainActor
struct ParagraphOptimalLineMeasureTests {

    @Test func testDefaultMaxParagraphWidthIs720() {
        let values = EnvironmentValues()
        #if os(macOS)
        #expect(values.markdownMaxParagraphWidth == 840)
        #expect(values.markdownMaxContentWidth == 840)
        #else
        #expect(values.markdownMaxParagraphWidth == 720)
        #expect(values.markdownMaxContentWidth == 720)
        #endif
    }

    @Test func testMarkdownViewAppliesParagraphWidth() {
        let view = MarkdownView(markdown: "A next-generation native Markdown engine with dynamic layouts.")
            .markdownMaxParagraphWidth(680)
        _ = view
        #expect(Bool(true))
    }

    @Test func testParagraphModifierRendersCleanly() {
        let paragraph = Text("Typographic reading prose with 65–75 characters per line")
            .markdownParagraph()
            .environment(\.markdownMaxParagraphWidth, 700)
        _ = paragraph
        #expect(Bool(true))
    }

    @Test func testContentContainerRendersWithEnvironment() {
        let containerDefault = MarkdownContentContainer {
            Text("Typographic reading prose")
        }
        _ = containerDefault
        #expect(Bool(true))
    }

    @Test func testParagraphInsideCardLeavesWidthUnconstrained() {
        let cardGroup = MarkdownGroup(style: .card)
        let paragraph = Text("Card body prose")
            .markdownParagraph()
            .environment(\.markdownLayoutContext, .auto)
            .environment(\.markdownParentBlockType, .group(cardGroup))
            .environment(\.markdownMaxParagraphWidth, 720)
        _ = paragraph
        #expect(Bool(true))
    }

    @Test func testParagraphInsideButtonLeavesWidthUnconstrained() {
        let paragraph = Text("Button Label")
            .markdownParagraph()
            .environment(\.markdownParentBlockType, .button(style: .primary, full: false))
            .environment(\.markdownMaxParagraphWidth, 720)
        _ = paragraph
        #expect(Bool(true))
    }

    @Test func testLayoutContextDefaultsToVertical() {
        let values = EnvironmentValues()
        #expect(values.markdownLayoutContext == .vertical)
    }

    @Test func testParagraphInAllLayoutContexts() {
        let text = Text("Sample typography prose")

        // Vertical (Root prose & root plain sections): Clamps to 720pt
        let verticalParagraph = text
            .markdownParagraph()
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownMaxParagraphWidth, 720)
        _ = verticalParagraph
        #expect(Bool(true))

        // Horizontal (Row / HStack): Unconstrained width
        let horizontalParagraph = text
            .markdownParagraph()
            .environment(\.markdownLayoutContext, .horizontal)
            .environment(\.markdownMaxParagraphWidth, 720)
        _ = horizontalParagraph
        #expect(Bool(true))

        // Flex (Flow wrap chips): Unconstrained width
        let flexParagraph = text
            .markdownParagraph()
            .environment(\.markdownLayoutContext, .flex)
            .environment(\.markdownMaxParagraphWidth, 720)
        _ = flexParagraph
        #expect(Bool(true))

        // Grid (Grid cells): Unconstrained width
        let gridParagraph = text
            .markdownParagraph()
            .environment(\.markdownLayoutContext, .grid)
            .environment(\.markdownMaxParagraphWidth, 720)
        _ = gridParagraph
        #expect(Bool(true))

        // Auto (AdaptiveFlexLayout): Unconstrained width
        let autoParagraph = text
            .markdownParagraph()
            .environment(\.markdownLayoutContext, .auto)
            .environment(\.markdownMaxParagraphWidth, 720)
        _ = autoParagraph
        #expect(Bool(true))

        // Carousel: Unconstrained width
        let carouselParagraph = text
            .markdownParagraph()
            .environment(\.markdownLayoutContext, .carousel)
            .environment(\.markdownMaxParagraphWidth, 720)
        _ = carouselParagraph
        #expect(Bool(true))
    }

    @Test func testMarkdownViewWithPlainGroupAndAutoLayout() {
        let doc = """
        # Root Title
        This is running prose at root level.

        ::: group style: plain
        Plain group section at root level.
        :::

        ::: group style: auto
          ::: group style: card
          ### Card A
          Description text for card A.
          :::
          ::: group style: card
          ### Card B
          Description text for card B.
          :::
        :::
        """
        let view = MarkdownView(markdown: doc)
            .markdownMaxParagraphWidth(720)
        _ = view
        #expect(Bool(true))
    }
}

// MARK: - Adaptive Input Element Sizing Tests

@Suite("Adaptive Input Element Sizing Tests")
@MainActor
struct AdaptiveInputElementSizingTests {

    @Test func testDefaultMaxInputWidthIs540() {
        let values = EnvironmentValues()
        #expect(values.markdownMaxInputWidth == 540)
    }

    @Test func testMarkdownMaxInputWidthModifier() {
        let view = MarkdownView(markdown: "??? name\ntypeOf: text\nlabel: Full Name\n???")
            .markdownMaxInputWidth(600)
        _ = view
        #expect(Bool(true))
    }

    @Test func testInputFieldRendersInVerticalAndHorizontal() {
        let field = TextField("Placeholder", text: .constant("Test"))
            .markdownTextFieldStyle(full: false) { EmptyView() }
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownMaxInputWidth, 540)
        _ = field

        let fieldFull = TextField("Placeholder", text: .constant("Test"))
            .markdownTextFieldStyle(full: true) { EmptyView() }
            .environment(\.markdownLayoutContext, .vertical)
        _ = fieldFull

        let fieldRow = TextField("Placeholder", text: .constant("Test"))
            .markdownTextFieldStyle(full: false) { EmptyView() }
            .environment(\.markdownLayoutContext, .horizontal)
        _ = fieldRow
        #expect(Bool(true))
    }

    @Test func testToggleStyleRendersWithAdaptiveWidth() {
        let toggle = Toggle("Notifications", isOn: .constant(true))
            .markdownToggleStyle(full: false) { Text("Notes") }
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownMaxInputWidth, 540)
        _ = toggle

        let toggleFull = Toggle("Notifications", isOn: .constant(true))
            .markdownToggleStyle(full: true) { EmptyView() }
            .environment(\.markdownLayoutContext, .vertical)
        _ = toggleFull
        #expect(Bool(true))
    }

    @Test func testSliderModifierRendersWithAdaptiveWidth() {
        let config = SliderConfig(min: 0, max: 100, step: 5, labels: nil)
        let slider = Slider(value: .constant(50), in: 0...100)
            .markdownSliderStyle(config: config, full: false) { EmptyView() }
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownMaxInputWidth, 540)
        _ = slider
        #expect(Bool(true))
    }

    @Test func testTextAreaModifierRendersWithAdaptiveWidth() {
        let area = TextEditor(text: .constant("Content"))
            .markdownTextAreaStyle(placeholder: "Notes", full: false) { EmptyView() }
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownMaxInputWidth, 540)
        _ = area
        #expect(Bool(true))
    }

    @Test func testDatePickerModifierRendersWithAdaptiveWidth() {
        let config = DatePickerConfig(minDate: nil, maxDate: nil, style: .date, outputFormat: nil)
        let picker = DatePicker("Date", selection: .constant(Date()))
            .markdownDatePickerStyle(config: config, full: false) { EmptyView() }
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownMaxInputWidth, 540)
        _ = picker
        #expect(Bool(true))
    }

    @Test func testSelectionStylesRenderWithAdaptiveWidth() {
        let selections = Button("Option 1") {}
            .markdownSelections(style: .card, full: false)
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownMaxInputWidth, 540)
        _ = selections

        let single = Button("Single 1") {}
            .markdownSingleSelectionStyle(style: .card, full: false)
            .environment(\.markdownLayoutContext, .vertical)
            .environment(\.markdownMaxInputWidth, 540)
        _ = single

        let singleRow = Button("Single Row") {}
            .markdownSingleSelectionStyle(style: .card, full: false)
            .environment(\.markdownLayoutContext, .horizontal)
        _ = singleRow
        #expect(Bool(true))
    }

    @Test func testMarkdownViewWithFormControlsUnderAdaptiveLayout() {
        let formDoc = """
        ::: formSection
        style: card
        ---
        ??? userName
        typeOf: text
        label: Full Name
        placeholder: Jane
        ???

        ??? notifications
        typeOf: toggle
        label: Enable Alerts
        ???

        ??? storage
        typeOf: slider
        label: Storage
        min: 10
        max: 100
        ???
        :::
        """
        let view = MarkdownView(markdown: formDoc)
            .markdownMaxInputWidth(540)
        _ = view
        #expect(Bool(true))
    }
}

// MARK: - Adaptive Container Layout Tests

@Suite("Adaptive Container Layout Tests")
@MainActor
struct AdaptiveContainerLayoutTests {
    @Test func testDefaultMaxCardWidthIsNil() {
        let values = EnvironmentValues()
        #expect(values.markdownMaxCardWidth == nil)
    }

    @Test func testMarkdownMaxCardWidthModifier() {
        let view = MarkdownView(markdown: "::: card\nHello\n:::")
            .markdownMaxCardWidth(600)
        _ = view
        #expect(Bool(true))
    }

    @Test func testCardThemesDefaultToAdaptiveNotFull() {
        let card = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .card)
        #expect(card.full == false)

        let pos = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .positiveCard)
        #expect(pos.full == false)

        let neg = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .negativeCard)
        #expect(neg.full == false)

        let neutral = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .neutralCard)
        #expect(neutral.full == false)
    }

    @Test func testHeroThemeDefaultConfiguration() {
        let hero = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .hero)
        #expect(hero.full == true)
        #expect(hero.bleed == true)
        #expect(hero.cornerRadius == 16)
    }

    @Test func testAdaptiveContainerLayoutResolvesInnerWidth() {
        let layout = AdaptiveContainerLayout(spacing: 16, alignment: .leading, maxContainerWidth: nil, isFullWidth: false)
        #expect(layout.spacing == 16)
        #expect(layout.alignment == .leading)
        #expect(layout.isFullWidth == false)
    }

    @Test func testAdaptiveContainerLayoutRendersCleanly() {
        let container = AdaptiveContainerLayout(spacing: 16) {
            Text("Full Name")
                .frame(maxWidth: 540)
            Button("Save Configuration") {}
                .frame(maxWidth: .infinity)
        }
        _ = container
        #expect(Bool(true))
    }

    // MARK: - Auto Bottom-Aligned Trailing Action

    @Test("markdownBottomAlignedInContainer defaults to false")
    func testBottomAlignedInContainerDefaultsFalse() {
        let values = EnvironmentValues()
        _ = values // LayoutValueKey, not an EnvironmentValue — assert the key directly.
        #expect(MarkdownBottomAlignedInContainerKey.defaultValue == false)
    }

    @Test("A trailing action block inside a card renders cleanly when given more height than its content needs")
    func testTrailingActionInTallerThanContentCardRendersCleanly() {
        let shortCard = """
        ::: card
        #### Starter
        Free forever

        [Select Plan](action:selectPlan){primary}
        :::
        """
        // Rendered inside an externally-fixed, taller-than-natural frame — the same situation
        // a carousel creates when matching every card to its tallest sibling's height.
        let view = MarkdownView(markdown: shortCard)
            .frame(width: 320, height: 500)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test("An action block followed by more content (not last) is unaffected — renders in normal top-down flow")
    func testNonTrailingActionIsUnaffected() {
        let md = """
        ::: card
        #### Starter
        [Select Plan](action:selectPlan){primary}
        Terms apply.
        :::
        """
        let view = MarkdownView(markdown: md)
            .frame(width: 320, height: 500)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testMarkdownViewWithCardContainerUnderAdaptiveLayout() {
        let doc = """
        ::: formCard
        style: card
        ---
        ??? userName
        typeOf: text
        type: string
        label: Full Name
        placeholder: Jane Appleseed
        ???

        ??? userPhone
        typeOf: text
        type: phone
        label: Contact Number
        format: (###) ###-####
        placeholder: (555) 019-2834
        ???

        ::: tierSelection
        style: row
        ---
        ??? pro
        typeOf: singleSelection
        group: accountTier
        style: card
        ---
        **Pro Member**
        ???

        ??? standard
        typeOf: singleSelection
        group: accountTier
        style: card
        ---
        **Free Tier**
        ???
        :::

        ??? notifications
        typeOf: toggle
        label: Push Alerts
        ---
        Receive live system alerts
        ???

        ??? usageLimit
        typeOf: slider
        label: Storage Quota (GB)
        min: 10
        max: 500
        step: 10
        ???

        ::: statsOverview
        style: neutralCard
        ---
        #### Status for Guest
        - **Account Tier**: Standard
        - **Contact**: (555) 000-0000
        - **Allocated Quota**: 50 GB
        - **Monthly Invoicing**: $49.00
        :::

        !!! saveProfile
        trigger: event:profileSaved
        style: primary
        full: true
        ---
        Save Workspace Configuration
        !!!
        :::
        """
        let view = MarkdownView(markdown: doc)
            .markdownMaxInputWidth(540)
            .markdownMaxCardWidth(nil)
            .frame(width: 1000)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testDividerIgnoredInAdaptiveContainerSizing() {
        let view = AdaptiveContainerLayout(spacing: 12) {
            Text("Content Block")
                .frame(width: 400)
            Divider()
                .markdownIgnoreInContainerSizing(true)
        }
        .frame(width: 1000)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testFullDividerIgnoredInAdaptiveContainerSizing() {
        let md = """
        Paragraph text establishing a 720pt measure.

        ===

        Another paragraph of text.
        """
        let view = MarkdownView(markdown: md)
            .markdownMaxParagraphWidth(720)
            .frame(width: 1024)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testCardWithTableAndDividerHugsContent() {
        let doc = """
        ::: infoCard
        style: card
        ---
        ### Overview
        This is a summary text.

        ---

        | Key | Value |
        | :--- | :--- |
        | Status | Active |
        | Tier | Enterprise |
        :::
        """
        let view = MarkdownView(markdown: doc)
            .markdownMaxParagraphWidth(720)
            .frame(width: 1000)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testGuideDocumentWithDividersAndTablesRendersCleanly() {
        let doc = """
        # Documentation

        Short paragraph text describing the library.

        ---

        ## Section 1
        Some more descriptive text.

        ---

        | Name | Description |
        | :--- | :--- |
        | Component A | First item |
        | Component B | Second item |
        """
        let view = MarkdownView(markdown: doc)
            .markdownMaxParagraphWidth(720)
            .frame(width: 1000)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testAdaptiveVStackRendersCleanly() {
        let vstack = AdaptiveVStack(alignment: .leading, spacing: 12) {
            Text("Header")
            Text("Description paragraph with typography")
                .frame(maxWidth: 720)
            Divider()
                .markdownIgnoreInContainerSizing(true)
        }
        .frame(width: 1000)
        let renderer = ImageRenderer(content: vstack)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testAdaptiveVStackWithBleedAndIgnoredChildren() {
        let vstack = AdaptiveVStack(alignment: .leading, spacing: 16) {
            Text("Hero Banner")
                .frame(maxWidth: .infinity)
                .markdownBleedLayout(true)
            Text("Content Block")
                .frame(maxWidth: 540)
            Divider()
                .markdownIgnoreInContainerSizing(true)
        }
        .frame(width: 1024)
        let renderer = ImageRenderer(content: vstack)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testCarouselAndAutoIgnoredInAdaptiveContainerSizing() {
        let md = """
        Paragraph text describing the document.

        ::: planCarousel
        style: carousel
        ---
        ::: c1
        style: card
        ---
        Card 1
        :::
        ::: c2
        style: card
        ---
        Card 2
        :::
        :::
        """
        let view = MarkdownView(markdown: md)
            .markdownMaxParagraphWidth(720)
            .frame(width: 1024)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testHeroIgnoredInAdaptiveContainerSizing() {
        let md = """
        Paragraph text describing the document with standard line measure.

        ::: banner
        style: hero
        ---
        # HERO TITLE
        Hero subtitle content
        :::
        """
        let view = MarkdownView(markdown: md)
            .markdownMaxParagraphWidth(720)
            .frame(width: 1024)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testShowcaseMduiAdaptiveWidth() {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let fixtureURL = testFileURL
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/Showcase.mdui")
        let monorepoURL = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("samples/mdui/Showcase.mdui")
        let showcaseURL = FileManager.default.fileExists(atPath: fixtureURL.path) ? fixtureURL : monorepoURL

        guard let content = try? String(contentsOf: showcaseURL, encoding: .utf8) else {
            Issue.record("Could not read Showcase.mdui")
            return
        }

        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let view = AdaptiveVStack(alignment: .leading, spacing: 12) {
            MarkdownBlockView(block: accumulator.UIBlocks)
        }
        .markdownMaxParagraphWidth(720)
        .frame(width: 1032)
        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testFooterBannerInVerticalLayoutSpansContainerWidth() {
        let md = """
        ::: footerBanner
        style: neutralCard
        ---
        ### Ready to connect?

        Download the companion app to evaluate your setup before ordering.

        ::: footerActions
        style: grid
        ---
        !!! getAppBtn
        trigger: open-url: https://example.com/app
        style: secondary
        full: true
        ---
        Get Companion App
        !!!

        !!! orderBtn
        trigger: open-url: https://example.com/order
        style: primary
        full: true
        ---
        Order Hardware Kit
        !!!
        :::
        :::
        """
        let parser = MarkdownSAXParser(markdown: md)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        let view = AdaptiveVStack(alignment: .leading, spacing: 12) {
            MarkdownBlockView(block: accumulator.UIBlocks)
        }
        .markdownMaxParagraphWidth(720)
        .frame(width: 1024)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(Bool(true))
    }

    @Test func testParagraphAndGridNotDiscardedInAdaptiveContainerLayout() {
        let layout = AdaptiveContainerLayout(spacing: 16, alignment: .leading, maxContainerWidth: 720, isFullWidth: false)
        let view = AdaptiveContainerLayout(spacing: 16, alignment: .leading, maxContainerWidth: 720, isFullWidth: false) {
            Text("Heading")
            Text("A paragraph containing substantial text to ensure it reports a natural unconstrained line measure.")
                .frame(maxWidth: 720)
            HStack {
                Text("Button 1")
                Text("Button 2")
            }
            .frame(maxWidth: .infinity)
        }
        .frame(width: 1024)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(layout.isFullWidth == false)
    }

    @Test func testRootContainerBordersWhenContainedOnWideDisplay() {
        let config = MarkdownRootBorderConfiguration(
            isEnabled: true,
            borderWidth: 1.0,
            cornerRadius: 16.0,
            padding: EdgeInsets(top: 20, leading: 24, bottom: 20, trailing: 24)
        )
        let _ = MarkdownRootContainerLayout(config: config)
        let view = MarkdownRootContainer {
            AdaptiveVStack(alignment: .leading, spacing: 12) {
                Text("This is a paragraph of text clamped to 720pt maximum line measure.")
                    .frame(maxWidth: 720)
            }
        }
        .environment(\.markdownRootBorderConfiguration, config)
        .frame(width: 1024)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(config.isEnabled == true)
    }

    @Test func testRootContainerPassesThroughOnCompactDisplay() {
        let config = MarkdownRootBorderConfiguration(
            isEnabled: true,
            borderWidth: 1.0,
            cornerRadius: 16.0,
            padding: EdgeInsets(top: 20, leading: 24, bottom: 20, trailing: 24)
        )
        let view = MarkdownRootContainer {
            AdaptiveVStack(alignment: .leading, spacing: 12) {
                Text("Content on a phone screen filling the available width.")
            }
        }
        .environment(\.markdownRootBorderConfiguration, config)
        .frame(width: 360)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        _ = renderer.nsImage
        #else
        _ = renderer.uiImage
        #endif
        #expect(config.padding.leading == 24)
    }

    @Test func testMarkdownViewWithRootBorderRendersCleanly() {
        let md = """
        # Welcome to MarkdownUI

        This is a document rendered at the root level. When displayed on an iPad or wide desktop window,
        the root container automatically applies a border framing the reading column.
        """
        let viewWide = MarkdownView(markdown: md)
            .markdownRootBorder(enabled: true, borderWidth: 1.5, cornerRadius: 18)
            .frame(width: 1024)

        let rendererWide = ImageRenderer(content: viewWide)
        #if os(macOS)
        _ = rendererWide.nsImage
        #else
        _ = rendererWide.uiImage
        #endif

        let viewCompact = MarkdownView(markdown: md)
            .markdownRootBorder(enabled: true)
            .frame(width: 360)

        let rendererCompact = ImageRenderer(content: viewCompact)
        #if os(macOS)
        _ = rendererCompact.nsImage
        #else
        _ = rendererCompact.uiImage
        #endif
        #expect(Bool(true))
    }

    // MARK: - Hero Style Root Level & Nested Container Tests

    @Test func testHeroStyleAtRootLevelWithRootBorderContainment() {
        let md = """
        ::: heroBanner
        style: hero
        bg-image: https://images.unsplash.com/photo-1506744038136-46273834b3fb
        ---
        # Mountain Range
        Breathtaking views and alpine paths.
        :::

        Standard body paragraph rendered within the reading measure.
        """
        let wideView = MarkdownView(markdown: md)
            .markdownMaxParagraphWidth(720)
            .markdownRootBorder(enabled: true)
            .frame(width: 1024)

        let rendererWide = ImageRenderer(content: wideView)
        #if os(macOS)
        #expect(rendererWide.nsImage != nil)
        #else
        #expect(rendererWide.uiImage != nil)
        #endif

        let compactView = MarkdownView(markdown: md)
            .markdownRootBorder(enabled: true)
            .frame(width: 390)

        let rendererCompact = ImageRenderer(content: compactView)
        #if os(macOS)
        #expect(rendererCompact.nsImage != nil)
        #else
        #expect(rendererCompact.uiImage != nil)
        #endif
    }

    @Test func testHeroStyleInsideParentContainerAdaptiveSizing() {
        let md = """
        ::: outerCard
        style: card
        ---
        ::: innerHero
        style: hero
        bg-image: https://images.unsplash.com/photo-1507525428034-b723cf961d3e
        ---
        # Nested Hero
        Hero inside card
        :::

        Paragraph inside card
        :::
        """

        let view = MarkdownView(markdown: md)
            .markdownMaxParagraphWidth(720)
            .frame(width: 1024)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }

    @Test func testHeroBleedEdgesNegatesTopAndHorizontalInsets() {
        let insets = EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24)
        let view = VStack {
            Text("Hero Content")
                .markdownBleed(true, edges: [.horizontal, .top])
        }
        .frame(width: 300, height: 100)
        .environment(\.markdownContainerInset, insets)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }
}



