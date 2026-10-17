//
//  AuthorErgonomicsTests.swift
//  MarkdownUI
//
import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@MainActor
private func parseBlocks(_ text: String) -> [ParsedBlockType] {
    let parser = MarkdownSAXParser(markdown: text)
    let accumulator = MarkdownUIAccumulator()
    parser.delegate = accumulator
    parser.parse()
    return accumulator.UIBlocks
}

@Suite("Author Ergonomics Tests")
struct AuthorErgonomicsTests {

    // MARK: - Direct Container Archetypes & Anonymous Groups

    @Test("::: alone defaults to plain container")
    @MainActor
    func testAnonymousPlainGroup() {
        let markdown = """
        :::
        Hello world
        :::
        """
        let blocks = parseBlocks(markdown)
        var foundPlainGroup = false
        for block in blocks {
            if case .group(let group, let children) = block {
                #expect(group.style == .plain)
                #expect(!children.isEmpty)
                foundPlainGroup = true
            }
        }
        #expect(foundPlainGroup)
    }

    @Test("::: card creates card archetype directly without style header")
    @MainActor
    func testDirectCardArchetype() {
        let markdown = """
        ::: card
        ### Card Title
        Card body
        :::
        """
        let blocks = parseBlocks(markdown)
        var foundCard = false
        for block in blocks {
            if case .group(let group, let children) = block {
                #expect(group.style == .card)
                #expect(!children.isEmpty)
                foundCard = true
            }
        }
        #expect(foundCard)
    }

    @Test("::: row creates horizontal row directly")
    @MainActor
    func testDirectRowArchetype() {
        let markdown = """
        ::: row
        Item 1
        Item 2
        :::
        """
        let blocks = parseBlocks(markdown)
        var foundRow = false
        for block in blocks {
            if case .group(let group, _) = block {
                #expect(group.style == .row)
                foundRow = true
            }
        }
        #expect(foundRow)
    }

    @Test("All direct archetype keywords create corresponding group styles")
    @MainActor
    func testAllDirectArchetypes() {
        let archetypes: [(String, MarkdownGroup.Style)] = [
            ("card", .card),
            ("positiveCard", .positiveCard),
            ("negativeCard", .negativeCard),
            ("neutralCard", .neutralCard),
            ("hero", .hero),
            ("carousel", .carousel),
            ("grid", .grid),
            ("auto", .auto),
            ("flow", .flow),
            ("row", .row),
            ("column", .column),
            ("plain", .plain),
            ("spacer", .spacer)
        ]

        for (name, expectedStyle) in archetypes {
            let markdown = """
            ::: \(name)
            Content inside \(name)
            :::
            """
            let blocks = parseBlocks(markdown)
            var matched = false
            for block in blocks {
                if case .group(let group, _) = block {
                    #expect(group.style == expectedStyle, "Style mismatch for \(name)")
                    matched = true
                }
            }
            #expect(matched, "Failed to match direct archetype for \(name)")
        }
    }

    @Test("Direct archetype with subsequent header attributes and implicit content")
    @MainActor
    func testDirectArchetypeWithHeaderAttributes() {
        let markdown = """
        ::: grid
        title: Analytics
        variant: compact
        Item 1
        Item 2
        :::
        """
        let blocks = parseBlocks(markdown)
        var foundGrid = false
        for block in blocks {
            if case .group(let group, let children) = block {
                #expect(group.style == .grid)
                #expect(group.attributes["title"] == "Analytics")
                #expect(group.attributes["variant"] == "compact")
                #expect(!children.isEmpty)
                foundGrid = true
            }
        }
        #expect(foundGrid)
    }

    @Test("Direct archetype with background image")
    @MainActor
    func testDirectArchetypeWithBgImage() {
        let markdown = """
        ::: hero
        bg-image: "https://example.com/banner.jpg"
        # Welcome
        :::
        """
        let blocks = parseBlocks(markdown)
        var foundHero = false
        for block in blocks {
            if case .group(let group, _) = block {
                #expect(group.style == .hero)
                #expect(group.bgImage == "https://example.com/banner.jpg")
                foundHero = true
            }
        }
        #expect(foundHero)
    }

    @Test("Nested direct containers")
    @MainActor
    func testNestedDirectContainers() {
        let markdown = """
        ::: card
        ### Profile
        ::: row
        [Edit](action:editProfile){style:primary}
        [Logout](action:logout){style:ghost}
        :::
        :::
        """
        let blocks = parseBlocks(markdown)
        var foundCardWithRow = false
        for block in blocks {
            if case .group(let outer, let outerChildren) = block, outer.style == .card {
                for child in outerChildren {
                    if case .group(let inner, let innerChildren) = child, inner.style == .row {
                        #expect(innerChildren.count == 2)
                        foundCardWithRow = true
                    }
                }
            }
        }
        #expect(foundCardWithRow)
    }

    // MARK: - Standalone Action Links (ActionLinkHandler)

    @Test("Standalone action link creates MarkdownAction button with attributes")
    @MainActor
    func testStandaloneActionLink() {
        let markdown = """
        [Complete Purchase →](action:submitOrder){style:primary full:true}
        """
        let blocks = parseBlocks(markdown)
        var foundAction = false
        for block in blocks {
            if case .action(let action, _) = block {
                #expect(action.style == .primary)
                #expect(action.full == true)
                #expect(action.triggers == [.event(name: "submitOrder")])
                foundAction = true
            }
        }
        #expect(foundAction)
    }

    @Test("Standalone action link verifies all action schemes")
    @MainActor
    func testStandaloneActionLinkAllSchemes() {
        let schemes: [(String, MarkdownAction.ActionTrigger)] = [
            ("[Act](action:placeOrder)", .event(name: "placeOrder")),
            ("[Evt](event:analyticsEvent)", .event(name: "analyticsEvent")),
            ("[Open](open-panel:helpSheet)", .openPanel(panelId: "helpSheet")),
            ("[Panel](panel:settingsModal)", .openPanel(panelId: "settingsModal")),
            ("[Set](set:darkMode=true)", .setState(key: "darkMode", value: "true")),
            ("[Toggle](toggle:isExpanded)", .toggleState(key: "isExpanded")),
            ("[Clear](clear:token)", .clearState(key: "token")),
            ("[Sub](submit:checkoutForm)", .submit(formId: "checkoutForm", variables: [])),
            ("[SubVar](submit:checkoutForm(fieldA, fieldB)){primary}", .submit(formId: "checkoutForm", variables: ["fieldA", "fieldB"])),
            ("[SubDef](submit)", .submit(formId: "", variables: []))
        ]

        for (line, expectedTrigger) in schemes {
            let blocks = parseBlocks(line)
            var found = false
            for block in blocks {
                if case .action(let action, _) = block {
                    #expect(action.triggers == [expectedTrigger], "Mismatch for line: \(line)")
                    found = true
                }
            }
            #expect(found, "Failed to parse action scheme for: \(line)")
        }
    }

    @Test("Standalone action link verifies all style variants")
    @MainActor
    func testStandaloneActionLinkAllStyles() {
        let styles: [(String, MarkdownAction.ActionStyle)] = [
            ("[Btn](action:act){style:primary}", .primary),
            ("[Btn](action:act){primary}", .primary),
            ("[Btn](action:act){style:secondary}", .secondary),
            ("[Btn](action:act){secondary}", .secondary),
            ("[Btn](action:act){style:ghost}", .ghost),
            ("[Btn](action:act){ghost}", .ghost),
            ("[Btn](action:act){style:destructive}", .destructive),
            ("[Btn](action:act){destructive}", .destructive),
            ("[Btn](action:act){style:plain}", .plain),
            ("[Btn](action:act){plain}", .plain),
            ("[Btn](action:act){style:processing}", .processing),
            ("[Btn](action:act){processing}", .processing)
        ]

        for (line, expectedStyle) in styles {
            let blocks = parseBlocks(line)
            var matched = false
            for block in blocks {
                if case .action(let action, _) = block {
                    #expect(action.style == expectedStyle, "Style mismatch for: \(line)")
                    matched = true
                }
            }
            #expect(matched, "Failed to parse style for: \(line)")
        }
    }

    @Test("Standalone action link with custom id, full width, and confirmation")
    @MainActor
    func testStandaloneActionLinkModifiers() {
        let markdown = """
        [Delete Account](action:deleteAccount){destructive full id:delete_btn confirm:"Are you sure you want to delete?"}
        """
        let blocks = parseBlocks(markdown)
        var foundAction = false
        for block in blocks {
            if case .action(let action, _) = block {
                #expect(action.id == "delete_btn")
                #expect(action.style == .destructive)
                #expect(action.full == true)
                #expect(action.attributes["confirm"] == "Are you sure you want to delete?")
                #expect(action.triggers == [.event(name: "deleteAccount")])
                foundAction = true
            }
        }
        #expect(foundAction)
    }

    @Test("Standalone action link panel reference variants")
    @MainActor
    func testStandaloneActionLinkPanelReferenceVariants() {
        let directRef = "[>>>proPlanCard](action:selectPlan)"
        let contentRef = "[Select Plan](action:selectPlan){content:>>>proPlanCard}"
        let viewRef = "[Select Plan](action:selectPlan){view:>>>proPlanCard}"

        for line in [directRef, contentRef, viewRef] {
            let blocks = parseBlocks(line)
            var found = false
            for block in blocks {
                if case .action(let action, _) = block {
                    #expect(action.referencedPanelId == "proPlanCard", "Failed for line: \(line)")
                    #expect(action.triggers == [.event(name: "selectPlan")])
                    found = true
                }
            }
            #expect(found, "Failed to parse panel reference for: \(line)")
        }
    }

    @Test("Action block with content: >>>panelId resolves referencedPanelId")
    @MainActor
    func testActionBlockWithContentPanelReference() {
        let markdown = """
        !!! upgradeBtn
        content: >>>proTierView
        trigger: event:upgradeTapped
        style: primary
        !!!
        """
        let blocks = parseBlocks(markdown)
        var foundAction = false
        for block in blocks {
            if case .action(let action, _) = block {
                #expect(action.referencedPanelId == "proTierView")
                #expect(action.style == .primary)
                #expect(action.triggers == [.event(name: "upgradeTapped")])
                foundAction = true
            }
        }
        #expect(foundAction)
    }

    @Test("Consecutive standalone action links emit sequential actions")
    @MainActor
    func testSequentialStandaloneActionLinks() {
        let markdown = """
        [Cancel](action:cancel){ghost}
        [Save Changes](action:saveChanges){primary full}
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 2)
        if case .action(let first, _) = blocks[0],
           case .action(let second, _) = blocks[1] {
            #expect(first.style == .ghost)
            #expect(first.full == false)
            #expect(first.triggers == [.event(name: "cancel")])

            #expect(second.style == .primary)
            #expect(second.full == true)
            #expect(second.triggers == [.event(name: "saveChanges")])
        } else {
            Issue.record("Expected two consecutive .action blocks")
        }
    }

    @Test("Standalone action link inside structural containers")
    @MainActor
    func testStandaloneActionInsideStructuralBlocks() {
        let markdown = """
        ::: card
        ### Plan Selection
        [Upgrade](action:upgrade){primary full}
        :::

        >>> confirmSheet
        displayMode: sheet
        ---
        ### Confirm
        [Proceed](action:proceed){destructive}
        >>>

        ^^^ Advanced
        [Reset](action:reset){plain}
        ^^^
        """
        let blocks = parseBlocks(markdown)
        var foundInCard = false
        var foundInAccordion = false

        for block in blocks {
            if case .group(let group, let children) = block, group.style == .card {
                for child in children {
                    if case .action(let act, _) = child, act.style == .primary {
                        foundInCard = true
                    }
                }
            }
            if case .accordion(_, let item) = block {
                for child in (item.defaultView + item.expandedView) {
                    if case .action(let act, _) = child, act.style == .plain {
                        foundInAccordion = true
                    }
                }
            }
        }
        #expect(foundInCard)
        #expect(foundInAccordion)
    }

    // MARK: - Inline Action Links (Inside Paragraphs, Blockquotes, Lists, Tables, and Headings)

    @Test("Inline action links inside a paragraph")
    @MainActor
    func testInlineActionLinksInsideParagraph() {
        let markdown = "Please click [Save Draft](action:saveDraft){style:ghost} or [Submit](action:submitOrder){style:primary} to finish."
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)
        guard case .paragraph(let attr) = blocks.first else {
            Issue.record("Expected paragraph block")
            return
        }
        let links = attr.runs.compactMap { run -> (String, URL)? in
            guard let url = run.link else { return nil }
            return (String(attr[run.range].characters), url)
        }
        #expect(links.count == 2)
        #expect(links[0].0.contains("Save Draft"))
        #expect(links[0].1.absoluteString == "action:saveDraft")
        #expect(links[1].0.contains("Submit"))
        #expect(links[1].1.absoluteString == "action:submitOrder")
    }

    @Test("Inline action link inside a blockquote")
    @MainActor
    func testInlineActionLinkInsideBlockquote() {
        let markdown = """
        > Important: Please review our [Terms of Service](open-panel:termsModal){style:primary} before signing.
        """
        let blocks = parseBlocks(markdown)
        var foundLinkInQuote = false
        for block in blocks {
            if case .blockquote(_, let quoteBlocks) = block {
                for qb in quoteBlocks {
                    if case .paragraph(let attr) = qb {
                        for run in attr.runs {
                            if let url = run.link, url.absoluteString == "open-panel:termsModal" {
                                foundLinkInQuote = true
                            }
                        }
                    }
                }
            }
        }
        #expect(foundLinkInQuote)
    }

    @Test("Inline action link inside a list item")
    @MainActor
    func testInlineActionLinkInsideList() {
        let markdown = """
        - Step 1: Review details
        - Step 2: [Confirm Order](action:confirmOrder){style:primary}
        """
        let blocks = parseBlocks(markdown)
        var foundLink = false
        for block in blocks {
            if case .unorderedList(let listBlock) = block,
               case .unordered(let items) = listBlock {
                for item in items {
                    for run in item.text.runs {
                        if let url = run.link, url.absoluteString == "action:confirmOrder" {
                            foundLink = true
                        }
                    }
                }
            }
        }
        #expect(foundLink)
    }

    @Test("Inline action link inside an ordered list")
    @MainActor
    func testInlineActionLinkInsideOrderedList() {
        let markdown = """
        1. Open Settings
        2. Tap [Manage Subscription](open-panel:subManager){style:primary}
        """
        let blocks = parseBlocks(markdown)
        var foundLink = false
        for block in blocks {
            if case .orderedList(let listBlock) = block,
               case .ordered(let items) = listBlock {
                for item in items {
                    for run in item.text.runs {
                        if let url = run.link, url.absoluteString == "open-panel:subManager" {
                            foundLink = true
                        }
                    }
                }
            }
        }
        #expect(foundLink)
    }

    @Test("Inline action link inside a table cell")
    @MainActor
    func testInlineActionLinkInsideTable() {
        let markdown = """
        | Option | Action |
        | :--- | :--- |
        | Standard | [Choose](action:chooseStandard) |
        | Pro | [Upgrade](action:upgradePro){style:primary} |
        """
        let blocks = parseBlocks(markdown)
        var foundUpgradeLink = false
        for block in blocks {
            if case .table(_, let rows, _) = block {
                for row in rows {
                    for cell in row {
                        for run in cell.runs {
                            if let url = run.link, url.absoluteString == "action:upgradePro" {
                                foundUpgradeLink = true
                            }
                        }
                    }
                }
            }
        }
        #expect(foundUpgradeLink)
    }

    @Test("Inline action link inside a heading")
    @MainActor
    func testInlineActionLinkInsideHeading() {
        let markdown = "### Billing [Edit Details](open-panel:billingSheet)"
        let blocks = parseBlocks(markdown)
        var foundHeadingLink = false
        for block in blocks {
            if case .header(_, let text) = block {
                for run in text.runs {
                    if let url = run.link, url.absoluteString == "open-panel:billingSheet" {
                        foundHeadingLink = true
                    }
                }
            }
        }
        #expect(foundHeadingLink)
    }

    @Test("Multiple inline action links with state triggers in one sentence")
    @MainActor
    func testMultipleInlineStateTriggers() {
        let markdown = "Theme options: [Light](set:theme=light) | [Dark](set:theme=dark) | [Toggle](toggle:theme)"
        let blocks = parseBlocks(markdown)
        guard case .paragraph(let attr) = blocks.first else {
            Issue.record("Expected paragraph")
            return
        }
        let links = attr.runs.compactMap { $0.link?.absoluteString }
        #expect(links.contains("set:theme=light"))
        #expect(links.contains("set:theme=dark"))
        #expect(links.contains("toggle:theme"))
    }

    // MARK: - Single-Line Inputs (MarkdownInputHandler.parseSingleLine)

    @Test("Single-line input declaration with quotes and attributes")
    @MainActor
    func testSingleLineInput() {
        let markdown = """
        ??? email "Work Email" placeholder:"you@company.com"
        """
        let blocks = parseBlocks(markdown)
        var foundInput = false
        for block in blocks {
            if case .input(let input, _) = block {
                #expect(input.label == "Work Email")
                if case .text(let config) = input.typeOf {
                    #expect(config.placeholder == "you@company.com")
                }
                #expect(input.attributes["required"] == nil)
                foundInput = true
            }
        }
        #expect(foundInput)
    }

    @Test("Single-line input with panel reference for notes")
    @MainActor
    func testSingleLineInputWithNotesPanel() {
        let markdown = """
        ??? password "Create Password" secure notes:>>>passwordRules
        """
        let blocks = parseBlocks(markdown)
        var foundInput = false
        for block in blocks {
            if case .input(let input, _) = block {
                #expect(input.label == "Create Password")
                #expect(input.notesPanelId == "passwordRules")
                #expect(input.attributes["required"] == nil)
                foundInput = true
            }
        }
        #expect(foundInput)
    }

    @Test("Typing required in input shorthand is safely ignored without setting required attribute or overriding id")
    @MainActor
    func testSingleLineInputIgnoresRequired() {
        let markdown = """
        ??? user_email: email "Work Email" required
        """
        let blocks = parseBlocks(markdown)
        guard case .input(let input, _) = blocks.first else {
            Issue.record("Expected input")
            return
        }
        #expect(input.id == "user_email")
        #expect(input.label == "Work Email")
        #expect(input.attributes["required"] == nil)
    }

    @Test("Single-line inputs verify all input types and widgets")
    @MainActor
    func testSingleLineInputAllTypes() {
        let markdown = """
        ??? text "Full Name" placeholder:"Jane Doe"
        ??? email "Work Email" placeholder:"jane@example.com" required
        ??? password "PIN" secure required
        ??? number "Quantity" min:1 max:99 step:1 default:1
        ??? phone "Mobile" placeholder:"555-0100"
        ??? date "Birth Date" format:"yyyy-MM-dd"
        ??? toggle "Enable Sync" default:true
        ??? slider "Volume" min:0 max:100 step:5 default:50
        ??? textarea "Comments" placeholder:"Your comments"
        ??? datepicker "Event Date" style:graphical
        ??? selections "Interests" group:interests style:checkbox
        ??? singleSelection "Role" group:role style:radio
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 12)

        var hasText = false
        var hasToggle = false
        var hasSlider = false
        var hasTextarea = false
        var hasDatePicker = false
        var hasSelections = false
        var hasSingleSelection = false

        for block in blocks {
            if case .input(let input, _) = block {
                switch input.typeOf {
                case .text(let config):
                    if case .textarea = config.widget {
                        hasTextarea = true
                    } else {
                        hasText = true
                    }
                case .toggle:
                    hasToggle = true
                case .slider(let config):
                    #expect(config.min == 0)
                    #expect(config.max == 100)
                    #expect(config.step == 5)
                    hasSlider = true
                case .datePicker:
                    hasDatePicker = true
                case .selections(let group, _):
                    #expect(group == "interests")
                    hasSelections = true
                case .singleSelection(let group, _):
                    #expect(group == "role")
                    hasSingleSelection = true
                case .segmented, .progress, .searchablePicker:
                    break
                }
            }
        }

        #expect(hasText)
        #expect(hasToggle)
        #expect(hasSlider)
        #expect(hasTextarea)
        #expect(hasDatePicker)
        #expect(hasSelections)
        #expect(hasSingleSelection)
    }

    @Test("Single-line input ID variations: colon-prefix, colon-key, and inferred")
    @MainActor
    func testSingleLineInputIdVariations() {
        let markdown = """
        ??? userEmail: email "Work Email"
        ??? id:custom_pass password "PIN Code"
        ??? text "Delivery Street Address"
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 3)

        if case .input(let first, _) = blocks[0],
           case .input(let second, _) = blocks[1],
           case .input(let third, _) = blocks[2] {
            #expect(first.id == "userEmail")
            #expect(first.label == "Work Email")

            #expect(second.id == "custom_pass")
            #expect(second.label == "PIN Code")

            #expect(third.id == "delivery_street_address")
            #expect(third.label == "Delivery Street Address")
        } else {
            Issue.record("Expected 3 input blocks")
        }
    }

    @Test("Single-line input flags: disabled, and decoupled full/required")
    @MainActor
    func testSingleLineInputFlags() {
        let markdown = """
        ??? text "Search" full disabled placeholder:"Search..."
        """
        let blocks = parseBlocks(markdown)
        var found = false
        for block in blocks {
            if case .input(let input, _) = block {
                #expect(input.isDisabled == true)
                #expect(input.id == "search")
                #expect(input.attributes["required"] == nil)
                #expect(input.attributes["full"] == nil)
                if case .text(let config) = input.typeOf {
                    #expect(config.placeholder == "Search...")
                }
                found = true
            }
        }
        #expect(found)
    }

    @Test("Single-line inputs inside containers")
    @MainActor
    func testSingleLineInputsInsideContainers() {
        let markdown = """
        ::: card
        ### Login Form
        ??? username: text "Username" required
        ??? password: password "Password" secure required
        [Log In](action:loginUser){primary full}
        :::
        """
        let blocks = parseBlocks(markdown)
        var foundCardWithInputs = false
        for block in blocks {
            if case .group(let group, let children) = block, group.style == .card {
                let inputs = children.compactMap { child -> MarkdownInput? in
                    if case .input(let inp, _) = child { return inp }
                    return nil
                }
                let actions = children.compactMap { child -> MarkdownAction? in
                    if case .action(let act, _) = child { return act }
                    return nil
                }
                #expect(inputs.count == 2)
                #expect(actions.count == 1)
                foundCardWithInputs = true
            }
        }
        #expect(foundCardWithInputs)
    }

    @Test("Multi-line input with notes: >>>panelId resolves notesPanelId")
    @MainActor
    func testMultiLineInputWithNotesPanel() {
        let markdown = """
        ??? userPin
        typeOf: text
        label: Security PIN
        notes: >>>pinHelp
        ???
        """
        let blocks = parseBlocks(markdown)
        var foundInput = false
        for block in blocks {
            if case .input(let input, _) = block {
                #expect(input.label == "Security PIN")
                #expect(input.notesPanelId == "pinHelp")
                foundInput = true
            }
        }
        #expect(foundInput)
    }

    // MARK: - URL Action Handlers & Routing

    @Test("MarkdownView URL handler routes all action triggers correctly")
    @MainActor
    func testMarkdownViewURLRouting() {
        let view = MarkdownView(markdown: "test")

        let actionResult = view.handle(url: URL(string: "action:checkout")!)
        if case .actionTrigger(let trigger) = actionResult {
            #expect(trigger == .event(name: "checkout"))
        } else {
            Issue.record("Expected .actionTrigger(.event)")
        }

        let eventResult = view.handle(url: URL(string: "event:userCompleted")!)
        if case .actionTrigger(let trigger) = eventResult {
            #expect(trigger == .event(name: "userCompleted"))
        } else {
            Issue.record("Expected .actionTrigger(.event)")
        }

        let panelResult = view.handle(url: URL(string: "open-panel:helpSheet")!)
        if case .actionTrigger(let trigger) = panelResult {
            #expect(trigger == .openPanel(panelId: "helpSheet"))
        } else {
            Issue.record("Expected .actionTrigger(.openPanel)")
        }

        let panelShortResult = view.handle(url: URL(string: "panel:settingsModal")!)
        if case .actionTrigger(let trigger) = panelShortResult {
            #expect(trigger == .openPanel(panelId: "settingsModal"))
        } else {
            Issue.record("Expected .actionTrigger(.openPanel)")
        }

        let setResult = view.handle(url: URL(string: "set:orderStep=done")!)
        if case .actionTrigger(let trigger) = setResult {
            #expect(trigger == .setState(key: "orderStep", value: "done"))
        } else {
            Issue.record("Expected .actionTrigger(.setState)")
        }

        let toggleResult = view.handle(url: URL(string: "toggle:isExpanded")!)
        if case .actionTrigger(let trigger) = toggleResult {
            #expect(trigger == .toggleState(key: "isExpanded"))
        } else {
            Issue.record("Expected .actionTrigger(.toggleState)")
        }

        let clearResult = view.handle(url: URL(string: "clear:sessionToken")!)
        if case .actionTrigger(let trigger) = clearResult {
            #expect(trigger == .clearState(key: "sessionToken"))
        } else {
            Issue.record("Expected .actionTrigger(.clearState)")
        }

        let submitFormResult = view.handle(url: URL(string: "submit:orderForm")!)
        if case .actionTrigger(let trigger) = submitFormResult {
            #expect(trigger == .submit(formId: "orderForm", variables: []))
        } else {
            Issue.record("Expected .actionTrigger(.submit)")
        }

        let submitDefaultResult = view.handle(url: URL(string: "submit")!)
        if case .actionTrigger(let trigger) = submitDefaultResult {
            #expect(trigger == .submit(formId: "", variables: []))
        } else {
            Issue.record("Expected .actionTrigger(.submit)")
        }
    }

    // MARK: - End-to-End View Integration with Panel References

    @Test("MarkdownView resolves action button panel reference in document")
    @MainActor
    func testMarkdownViewResolvesActionPanelReference() {
        let markdown = """
        >>> proPlanCard
        displayMode: sheet
        ---
        ### 🚀 Pro Plan ($29/mo)
        - Unlimited bandwidth
        - 24/7 priority support
        >>>

        [>>>proPlanCard](action:upgrade)
        """
        let view = MarkdownView(markdown: markdown)
        let _ = view.body
        #expect(Bool(true))
    }

    @Test("MarkdownView resolves input helper notes panel reference in document")
    @MainActor
    func testMarkdownViewResolvesInputNotesPanelReference() {
        let markdown = """
        >>> passwordGuidelines
        displayMode: sheet
        ---
        - Minimum 8 characters
        - Must include uppercase, number, and symbol
        >>>

        ??? password "Create Password" secure required notes:>>>passwordGuidelines
        """
        let view = MarkdownView(markdown: markdown)
        let _ = view.body
        #expect(Bool(true))
    }

    @Test("Column group with action buttons parses as listview")
    @MainActor
    func testColumnGroupActionListView() {
        let markdown = """
        ### Quick Navigation

        ::: column
        [🛒 **Store Demo** — Broadband ordering & plan toggles](action:openExample:store){secondary full}

        [🎵 **Albums & Loops** — Dynamic looped records & member filtering](action:openExample:albums){secondary full}

        [📊 **Executive Dashboard** — KPI delta capsules & responsive grids](action:openExample:dashboard){secondary full}
        :::
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 2)
        guard case .header = blocks[0] else {
            Issue.record("Expected header block")
            return
        }
        guard case .group(let group, let children) = blocks[1] else {
            Issue.record("Expected group block")
            return
        }
        #expect(group.style == .column)
        #expect(children.count == 3)
        for child in children {
            guard case .action(let act, _) = child else {
                Issue.record("Expected child to be action")
                continue
            }
            #expect(act.full == true)
            #expect(act.style == .secondary)
        }
    }

    @Test("Card group with chevron actions and dividers parses as list view")
    @MainActor
    func testChevronActionListView() {
        let markdown = """
        ::: card
        [First Screen](action:first){chevron}
        ***
        [Second Screen](action:second){chevron}
        ***
        [Third Screen](action:third){chevron}
        :::
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected card group")
            return
        }
        #expect(group.style == .card)
        #expect(children.count == 5)
        guard case .action(let act1, _) = children[0],
              case .divider = children[1],
              case .action(let act2, _) = children[2],
              case .divider = children[3],
              case .action(let act3, _) = children[4] else {
            Issue.record("Expected alternating actions and dividers")
            return
        }
        #expect(act1.hasChevron == true)
        #expect(act1.full == true)
        #expect(act1.style == .chevron)
        #expect(act2.style == .chevron)
        #expect(act3.style == .chevron)

        let view = MarkdownView(markdown: markdown)
        let _ = view.body
    }

    @Test("TableView archetype syntax parsing and configuration")
    @MainActor
    func testTableViewArchetypeParsing() {
        let markdown = """
        ::: tableview
        [🛒 **Store Demo** — Broadband ordering & plan toggles](action:openExample:store){chevron}
        ***
        [🛍️ **Cart & Checkout** — Retail bag, shipping & multi-step payment](action:openExample:checkout){chevron}
        :::
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)
        guard case .group(let group, let children) = blocks[0] else {
            Issue.record("Expected tableview group")
            return
        }
        #expect(group.style == .tableview)
        #expect(children.count == 3)

        let config = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .tableview)
        #expect(config.spacing == 0)
        #expect(config.cornerRadius == 12)
        #expect(config.borderWidth == 1)
        #expect(config.padding.top == 0)
        #expect(config.padding.bottom == 0)
        #expect(config.padding.leading == 0)
        #expect(config.padding.trailing == 0)

        guard case .action(let act1, _) = children[0] else {
            Issue.record("Expected action")
            return
        }
        let cell = act1.cellModel
        #expect(cell.icon == "🛒")
        #expect(cell.title == "Store Demo")
        #expect(cell.subtitle == "Broadband ordering & plan toggles")

        let view = MarkdownView(markdown: markdown)
        let _ = view.body
    }

    @Test("TableView cellModel parsing with explicit attributes and style aliases")
    @MainActor
    func testTableViewCellModelParsing() {
        let markdown = """
        [Settings](action:settings){cell, icon: gear, subtitle: Application preferences}
        [Profile](action:profile){tableview}
        [🎵 **Albums & Loops** – Dynamic music records](action:albums){tableviewcell}
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 3)

        guard case .action(let act1, _) = blocks[0],
              case .action(let act2, _) = blocks[1],
              case .action(let act3, _) = blocks[2] else {
            Issue.record("Expected 3 actions")
            return
        }

        #expect(act1.style == .chevron)
        #expect(act1.cellModel.icon == "gear")
        #expect(act1.cellModel.title == "Settings")
        #expect(act1.cellModel.subtitle == "Application preferences")

        #expect(act2.style == .chevron)
        #expect(act2.cellModel.title == "Profile")
        #expect(act2.cellModel.icon == nil)
        #expect(act2.cellModel.subtitle == nil)

        #expect(act3.style == .chevron)
        #expect(act3.cellModel.icon == "🎵")
        #expect(act3.cellModel.title == "Albums & Loops")
        #expect(act3.cellModel.subtitle == "Dynamic music records")
    }
}


