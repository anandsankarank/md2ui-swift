//
//  MarkdownBlockSpacingTests.swift
//  MarkdownUITests
//

import Testing
@testable import AMarkdownUI

@Suite("Pairwise Block Spacing")
struct MarkdownBlockSpacingTests {

    @Test func unconfiguredRulesResolveToNilEverywhere() {
        let rules = MarkdownBlockSpacingRules()
        #expect(rules.spacing(from: .kind(.paragraph), to: .kind(.paragraph)) == nil)
        #expect(rules.spacing(from: .anyHeader, to: .kind(.paragraph)) == nil)
    }

    @Test func exactPairMatchWins() {
        let rules = MarkdownBlockSpacingRules()
            .rule(.kind(.paragraph), .kind(.paragraph), 16)
            .rule(.kind(.paragraph), .kind(.unorderedList), 8)

        #expect(rules.spacing(from: .kind(.paragraph), to: .kind(.paragraph)) == 16)
        #expect(rules.spacing(from: .kind(.paragraph), to: .kind(.unorderedList)) == 8)
        #expect(rules.spacing(from: .kind(.paragraph), to: .kind(.orderedList)) == nil)
    }

    @Test func specificHeaderLevelMatchesBeforeWildcard() {
        let rules = MarkdownBlockSpacingRules()
            .rule(.header(level: 1), .kind(.paragraph), 24)
            .rule(.anyHeader, .kind(.paragraph), 16)

        // H1 specifically -> the exact rule (24), not the wildcard (16).
        #expect(rules.spacing(from: .header(level: 1), to: .kind(.paragraph)) == 24)
        // H2 has no exact rule, falls back to the wildcard.
        #expect(rules.spacing(from: .header(level: 2), to: .kind(.paragraph)) == 16)
    }

    @Test func wildcardHeaderToHeaderCoversEveryLevelPair() {
        let rules = MarkdownBlockSpacingRules()
            .rule(.anyHeader, .anyHeader, 8)

        #expect(rules.spacing(from: .header(level: 1), to: .header(level: 2)) == 8)
        #expect(rules.spacing(from: .header(level: 3), to: .header(level: 6)) == 8)
    }

    @Test func laterRuleRegistrationOverridesEarlierOne() {
        let rules = MarkdownBlockSpacingRules()
            .rule(.kind(.paragraph), .kind(.paragraph), 16)
            .rule(.kind(.paragraph), .kind(.paragraph), 20)

        #expect(rules.spacing(from: .kind(.paragraph), to: .kind(.paragraph)) == 20)
    }

    @Test func generalizedCollapsesHeaderLevelsOnly() {
        #expect(MarkdownSpacingBlockKey.header(level: 1).generalized == .anyHeader)
        #expect(MarkdownSpacingBlockKey.header(level: 6).generalized == .anyHeader)
        #expect(MarkdownSpacingBlockKey.anyHeader.generalized == .anyHeader)
        #expect(MarkdownSpacingBlockKey.kind(.paragraph).generalized == .kind(.paragraph))
    }

    @Test func markdownBlockTypeSpacingKeyPreservesHeaderLevel() {
        #expect(MarkdownBlockType.header(level: 1).spacingKey == .header(level: 1))
        #expect(MarkdownBlockType.header(level: 4).spacingKey == .header(level: 4))
        #expect(MarkdownBlockType.paragraph.spacingKey == .kind(.paragraph))
        #expect(MarkdownBlockType.unorderedList.spacingKey == .kind(.unorderedList))
    }

    @Test func parsedBlockTypeSpacingKeyMapsEveryCase() {
        #expect(ParsedBlockType.header(level: 2, text: "").spacingKey == .header(level: 2))
        #expect(ParsedBlockType.paragraph(text: "").spacingKey == .kind(.paragraph))
        #expect(ParsedBlockType.divider.spacingKey == .kind(.divider))
        #expect(ParsedBlockType.dividerFull.spacingKey == .kind(.dividerFull))
        #expect(ParsedBlockType.blockquote(rawMarkdown: "", blocks: []).spacingKey == .kind(.blockquote))
    }

    // MARK: - Styled kinds (group / action / input)

    @Test func styledKeyGeneralizesToPlainKind() {
        let styled = MarkdownSpacingBlockKey.styled(kind: .group, style: .card)
        #expect(styled.generalized == .kind(.group))
    }

    @Test func groupBlockTypePreservesItsStyle() {
        #expect(MarkdownBlockType.group(MarkdownGroup(style: .card)).spacingKey == .styled(kind: .group, style: .card))
        #expect(MarkdownBlockType.group(MarkdownGroup(style: .hero)).spacingKey == .styled(kind: .group, style: .hero))
    }

    @Test func actionBlockTypePreservesItsStyle() {
        let primary = MarkdownAction(id: "a", triggers: [], style: .primary)
        let ghost = MarkdownAction(id: "b", triggers: [], style: .ghost)
        #expect(MarkdownBlockType.button(style: .primary, full: false).spacingKey == .styled(kind: .button, style: .primary))
        #expect(MarkdownBlockType.button(style: .ghost, full: false).spacingKey == .styled(kind: .button, style: .ghost))
        // The raw ParsedBlockType.action case extracts the same style before resolution.
        #expect(ParsedBlockType.action(type: primary, blocks: []).spacingKey == .styled(kind: .button, style: .primary))
        #expect(ParsedBlockType.action(type: ghost, blocks: []).spacingKey == .styled(kind: .button, style: .ghost))
    }

    @Test func inputBlockTypeDistinguishesWidgetKind() {
        let toggle = MarkdownInput(id: "t", typeOf: .toggle(.init()))
        let slider = MarkdownInput(id: "s", typeOf: .slider(.init(min: 0, max: 100, step: 1)))

        #expect(toggle.spacingKey == .styled(kind: .toggle, style: .default))
        #expect(slider.spacingKey == .styled(kind: .slider, style: .default))
        #expect(toggle.spacingKey != slider.spacingKey)

        #expect(ParsedBlockType.input(type: toggle, blocks: []).spacingKey == toggle.spacingKey)
    }

    @Test func groupStyleRuleFallsBackToPlainGroupKindWhenUnmatched() {
        let rules = MarkdownBlockSpacingRules()
            .rule(.styled(kind: .group, style: .card), .kind(.paragraph), 20)
            .rule(.kind(.group), .kind(.paragraph), 12)

        let cardKey = MarkdownSpacingBlockKey.styled(kind: .group, style: .card)
        let heroKey = MarkdownSpacingBlockKey.styled(kind: .group, style: .hero)

        // Exact "card" rule wins over the generic group fallback.
        #expect(rules.spacing(from: cardKey, to: .kind(.paragraph)) == 20)
        // "hero" has no exact rule, falls back to the plain .group rule.
        #expect(rules.spacing(from: heroKey, to: .kind(.paragraph)) == 12)
    }
}
