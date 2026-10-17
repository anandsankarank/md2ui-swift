//
//  LiveTimersAndSkeletonTests.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/27/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("Live Timers & Loading Shimmer Tests")
@MainActor
struct LiveTimersAndSkeletonTests {

    private func parseBlocks(_ markdown: String) -> [ParsedBlockType] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks
    }

    private func resolvedText(_ markdown: String, state: [String: MarkdownVariable]) -> String? {
        let blocks = parseBlocks(markdown)
        guard let first = blocks.first, case .paragraph(let attr) = first else { return nil }
        return String(attr.resolvingInterpolations(state: state).characters)
    }

    // MARK: - 1. Live Timers: relativeTime & relative

    @Test("relativeTime format with past date")
    func testRelativeTimePastDate() {
        let twoMinutesAgo = Date().addingTimeInterval(-120)
        let state: [String: MarkdownVariable] = ["lastSync": .date(twoMinutesAgo)]
        let text = resolvedText("Last synced: {{ lastSync | relativeTime }}", state: state)
        #expect(text == "Last synced: 2m ago")
    }

    @Test("relative alias with ISO8601 string")
    func testRelativeAliasISO8601() {
        let isoStr = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-3600))
        let state: [String: MarkdownVariable] = ["updated": .string(isoStr)]
        let text = resolvedText("Updated {{ updated || relative }}", state: state)
        #expect(text == "Updated 1h ago")
    }

    @Test("relativeTime within recent threshold returns 'just now'")
    func testRelativeTimeJustNow() {
        let fiveSecondsAgo = Date().addingTimeInterval(-5)
        let state: [String: MarkdownVariable] = ["sync": .date(fiveSecondsAgo)]
        let text = resolvedText("Status: {{ sync | relativeTime }}", state: state)
        #expect(text == "Status: just now")
    }

    @Test("relativeTime with relative numeric offset in seconds")
    func testRelativeTimeNumericOffset() {
        let state: [String: MarkdownVariable] = ["offset": .number(-180)]
        let text = resolvedText("Sent {{ offset | relativeTime }}", state: state)
        #expect(text == "Sent 3m ago")
    }

    // MARK: - 2. Live Timers: countdown

    @Test("countdown format with remaining seconds (MM:SS)")
    func testCountdownRemainingSeconds() {
        let state: [String: MarkdownVariable] = ["remaining": .number(299)]
        let text = resolvedText("Expires in: {{ remaining | countdown }}", state: state)
        #expect(text == "Expires in: 04:59")
    }

    @Test("countdown format with hours (HH:MM:SS)")
    func testCountdownHours() {
        let state: [String: MarkdownVariable] = ["remaining": .number(3665)]
        let text = resolvedText("Sale ends: {{ remaining || countdown }}", state: state)
        #expect(text == "Sale ends: 01:01:05")
    }

    @Test("countdown clamps to 00:00 when expired")
    func testCountdownExpiredClampsToZero() {
        let stateNegative: [String: MarkdownVariable] = ["remaining": .number(-10)]
        let textNeg = resolvedText("Time left: {{ remaining | countdown }}", state: stateNegative)
        #expect(textNeg == "Time left: 00:00")

        let statePastDate: [String: MarkdownVariable] = ["target": .date(Date().addingTimeInterval(-60))]
        let textPast = resolvedText("Time left: {{ target | countdown }}", state: statePastDate)
        #expect(textPast == "Time left: 00:00")
    }

    @Test("countdown with future target Date")
    func testCountdownFutureDate() {
        let target = Date().addingTimeInterval(120)
        let state: [String: MarkdownVariable] = ["saleEndsAt": .date(target)]
        let text = resolvedText("Ends in: {{ saleEndsAt || countdown }}", state: state)
        #expect(text == "Ends in: 02:00" || text == "Ends in: 01:59")
    }

    @Test("countdown ticks down dynamically as time advances")
    func testCountdownLiveTickDecrement() {
        let base = Date()
        let state: [String: MarkdownVariable] = ["remaining": .number(120)]
        let blocks = parseBlocks("Time left: {{ remaining | countdown }}")
        guard case .paragraph(let attr) = blocks[0] else {
            Issue.record("Expected paragraph"); return
        }

        #expect(attr.hasLiveTimer == true)

        // At t0: 120s -> 02:00
        let atT0 = String(attr.resolvingInterpolations(state: state, now: base, referenceDate: base).characters)
        #expect(atT0 == "Time left: 02:00")

        // At t0 + 1s: 119s -> 01:59
        let atT1 = String(attr.resolvingInterpolations(state: state, now: base.addingTimeInterval(1), referenceDate: base).characters)
        #expect(atT1 == "Time left: 01:59")

        // At t0 + 65s: 55s -> 00:55
        let atT65 = String(attr.resolvingInterpolations(state: state, now: base.addingTimeInterval(65), referenceDate: base).characters)
        #expect(atT65 == "Time left: 00:55")

        // At t0 + 130s: expired -> 00:00
        let atT130 = String(attr.resolvingInterpolations(state: state, now: base.addingTimeInterval(130), referenceDate: base).characters)
        #expect(atT130 == "Time left: 00:00")
    }

    @Test("hasLiveTimer returns false for standard text without live timers")
    func testHasLiveTimerFalseForStatic() {
        let blocks = parseBlocks("Hello {{ name }} with {{ price | currency }}")
        guard case .paragraph(let attr) = blocks[0] else {
            Issue.record("Expected paragraph"); return
        }
        #expect(attr.hasLiveTimer == false)
    }

    // MARK: - 3. Loading Shimmer: ::: skeleton archetype

    @Test("standalone skeleton group archetype")
    func testStandaloneSkeletonGroup() {
        let markdown = """
        ::: skeleton
        ### Loading Title
        Loading description text
        :::
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        guard case .group(let group, let innerBlocks) = blocks[0] else {
            Issue.record("Expected .group, got \(blocks[0])")
            return
        }
        #expect(group.style == .skeleton)
        #expect(innerBlocks.count == 2)
    }

    @Test("compound card+skeleton container without condition")
    func testCompoundCardSkeleton() {
        let markdown = """
        ::: card+skeleton
        ### Order Details
        Loading summary...
        :::
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        guard case .group(let group, let innerBlocks) = blocks[0] else {
            Issue.record("Expected .group, got \(blocks[0])")
            return
        }
        #expect(group.style == .card)
        #expect(group.attributes["layout"] == "skeleton")
        #expect(innerBlocks.count == 2)
    }

    // MARK: - 4. Loading Shimmer: Compound card+skeleton with Automatic Condition Fallback

    @Test("card+skeleton with if: condition creates trueView and skeleton falseView")
    func testCardSkeletonWithIfCondition() {
        let markdown = """
        ::: card+skeleton if:!isLoading
        ### Order #1042
        Shipped via FedEx Express
        :::
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        // Outer container is a conditional
        guard case .conditional(let item) = blocks[0] else {
            Issue.record("Expected .conditional, got \(blocks[0])")
            return
        }

        // True view contains the live card (layout is not skeleton)
        #expect(item.trueView.count == 1)
        guard case .group(let liveGroup, let liveInner) = item.trueView[0] else {
            Issue.record("Expected .group in trueView")
            return
        }
        #expect(liveGroup.style == .card)
        #expect(liveGroup.attributes["layout"] != "skeleton")
        #expect(liveGroup.attributes["skeleton-fallback"] == nil)
        #expect(liveInner.count == 2)

        // False view automatically contains the skeleton card with identical child blocks!
        #expect(item.falseView.count == 1)
        guard case .group(let skeletonGroup, let skeletonInner) = item.falseView[0] else {
            Issue.record("Expected .group in falseView")
            return
        }
        #expect(skeletonGroup.style == .card)
        #expect(skeletonGroup.attributes["layout"] == "skeleton")
        #expect(skeletonInner.count == 2)
    }

    @Test("card+skeleton with unless: condition creates trueView and skeleton falseView")
    func testCardSkeletonWithUnlessCondition() {
        let markdown = """
        ::: card+skeleton unless:isLoading
        ### Live Account
        Balance: $4,500.00
        :::
        """
        let blocks = parseBlocks(markdown)
        #expect(blocks.count == 1)

        guard case .conditional(let item) = blocks[0] else {
            Issue.record("Expected .conditional, got \(blocks[0])")
            return
        }

        // True view: live card
        guard case .group(let liveGroup, _) = item.trueView[0] else {
            Issue.record("Expected live group")
            return
        }
        #expect(liveGroup.style == .card)
        #expect(liveGroup.attributes["layout"] != "skeleton")

        // False view: skeleton card
        guard case .group(let skeletonGroup, _) = item.falseView[0] else {
            Issue.record("Expected skeleton group")
            return
        }
        #expect(skeletonGroup.style == .card)
        #expect(skeletonGroup.attributes["layout"] == "skeleton")
    }

    @Test("Theme configuration provides default card tokens for skeleton style")
    func testSkeletonThemeConfiguration() {
        let theme = MarkdownGroupThemeConfiguration.defaultConfiguration(for: .skeleton)
        #expect(theme.layout == .skeleton)
        #expect(theme.cornerRadius == 12)
        #expect(theme.borderWidth == 1)
        #expect(theme.backgroundToken == .cardBackground)
    }
}
