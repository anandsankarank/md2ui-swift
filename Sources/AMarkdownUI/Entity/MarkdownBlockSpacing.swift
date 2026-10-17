//
//  MarkdownBlockSpacing.swift
//  MarkdownUI
//

import SwiftUI

/// A coarse classification used as one side of a pairwise spacing lookup.
///
/// Mirrors `MarkdownBlockKind`, but preserves two extra levels of detail that spacing rules
/// commonly need to distinguish:
/// - **Header level** — an H1 followed by a paragraph vs. an H2 followed by a paragraph.
///   `.anyHeader` is a wildcard matching any level when no level-specific rule exists.
/// - **Group/action/input style** — a `card` group followed by a paragraph vs. a `hero` group
///   followed by a paragraph; a `primary` button vs. a `ghost` button; a `toggle` input vs. a
///   `slider` input. `.styled` carries both the kind (`.group`, `.button`, `.toggle`, …) and its
///   style archetype, and generalizes down to the plain `.kind` when no style-specific rule exists.
public enum MarkdownSpacingBlockKey: Hashable, Sendable {
    case header(level: Int)
    case anyHeader
    case styled(kind: MarkdownBlockKind, style: MarkdownBlockStyleTarget)
    case kind(MarkdownBlockKind)

    /// Collapses a specific header level or group/action/input style down to its wildcard
    /// (`.anyHeader`) or plain-kind (`.kind`) form, used for fallback lookups.
    var generalized: MarkdownSpacingBlockKey {
        switch self {
        case .header:
            return .anyHeader
        case .styled(let kind, _):
            return .kind(kind)
        case .anyHeader, .kind:
            return self
        }
    }
}

/// The `(previous, current)` key for a pairwise spacing rule.
public struct MarkdownSpacingPair: Hashable, Sendable {
    public let previous: MarkdownSpacingBlockKey
    public let current: MarkdownSpacingBlockKey

    public init(previous: MarkdownSpacingBlockKey, current: MarkdownSpacingBlockKey) {
        self.previous = previous
        self.current = current
    }
}

/// A table of explicit top-padding overrides keyed by the `(previous block, current block)` pair.
///
/// Rules are additive on top of whatever spacing the enclosing container already applies —
/// unmatched pairs add no padding at all, so an empty `MarkdownBlockSpacingRules` is a complete
/// no-op. Register one with `.markdownBlockSpacingRules(_:)`.
public struct MarkdownBlockSpacingRules: Sendable {
    private var rules: [MarkdownSpacingPair: CGFloat] = [:]

    public init() {}

    /// Adds (or replaces) the top padding applied to a `current` block when it immediately
    /// follows a `previous` block. Returns `self` for chaining.
    @discardableResult
    public func rule(_ previous: MarkdownSpacingBlockKey, _ current: MarkdownSpacingBlockKey, _ topPadding: CGFloat) -> Self {
        var copy = self
        copy.rules[MarkdownSpacingPair(previous: previous, current: current)] = topPadding
        return copy
    }

    /// Resolves the extra top padding for `current` given the `previous` sibling's kind.
    /// Tries an exact match first, then falls back to the wildcard header generalization on
    /// either side. Returns `nil` when no rule applies (callers should add no padding).
    public func spacing(from previous: MarkdownSpacingBlockKey, to current: MarkdownSpacingBlockKey) -> CGFloat? {
        if let exact = rules[MarkdownSpacingPair(previous: previous, current: current)] {
            return exact
        }
        let generalizedPrevious = previous.generalized
        let generalizedCurrent = current.generalized
        guard generalizedPrevious != previous || generalizedCurrent != current else { return nil }
        return rules[MarkdownSpacingPair(previous: generalizedPrevious, current: generalizedCurrent)]
    }
}

extension MarkdownBlockType {
    /// The spacing classification for this block, used to resolve pairwise spacing rules.
    ///
    /// For blocks that carry a style archetype (groups, buttons, accordions, and every input
    /// widget), this preserves it via `.styled` so a consuming app can register spacing rules
    /// distinguishing e.g. a `card` group from a `hero` group, or a `toggle` input from a
    /// `slider` input — not just "any group" / "any input".
    var spacingKey: MarkdownSpacingBlockKey {
        switch self {
        case .header(let level):
            return .header(level: level)
        default:
            if let target = styleTarget {
                return .styled(kind: kind, style: target)
            }
            return .kind(kind)
        }
    }
}

extension MarkdownInput {
    /// The spacing classification for this input, mirroring the kind/style combination its
    /// resolved `MarkdownBlockType` (`.toggle`, `.slider`, `.inputField`, …) would carry.
    var spacingKey: MarkdownSpacingBlockKey {
        switch typeOf {
        case .selections(_, let selectionsStyle):
            return .styled(kind: .selections, style: MarkdownBlockStyleTarget(selectionsStyle))
        case .singleSelection(_, let singleSelectionStyle):
            return .styled(kind: .singleSelection, style: MarkdownBlockStyleTarget(singleSelectionStyle))
        case .text(let config):
            let kind: MarkdownBlockKind
            if case .textarea = config.widget {
                kind = .inputArea
            } else {
                kind = .inputField
            }
            return .styled(kind: kind, style: MarkdownBlockStyleTarget(style))
        case .slider:
            return .styled(kind: .slider, style: MarkdownBlockStyleTarget(style))
        case .toggle:
            return .styled(kind: .toggle, style: MarkdownBlockStyleTarget(style))
        case .datePicker:
            return .styled(kind: .datePicker, style: MarkdownBlockStyleTarget(style))
        case .segmented:
            return .styled(kind: .segmented, style: MarkdownBlockStyleTarget(style))
        case .progress:
            return .styled(kind: .progress, style: MarkdownBlockStyleTarget(style))
        case .searchablePicker:
            return .styled(kind: .searchablePicker, style: MarkdownBlockStyleTarget(style))
        }
    }
}

extension ParsedBlockType {
    /// The spacing classification for this parsed block, used by `MarkdownBlockView` to publish
    /// each sibling's kind for the *next* sibling to read via `markdownPreviousBlockKind`.
    var spacingKey: MarkdownSpacingBlockKey {
        switch self {
        case .header(let level, _):
            return .header(level: level)
        case .metric(let level, _, _):
            return .header(level: level)
        case .paragraph:
            return .kind(.paragraph)
        case .unorderedList:
            return .kind(.unorderedList)
        case .orderedList:
            return .kind(.orderedList)
        case .table:
            return .kind(.table)
        case .codeBlock:
            return .kind(.codeBlock)
        case .group(let type, _):
            return .styled(kind: .group, style: MarkdownBlockStyleTarget(type.style))
        case .footnoteDefinition:
            return .kind(.footnote)
        case .panel:
            return .kind(.panel)
        case .action(let type, _):
            return .styled(kind: .button, style: MarkdownBlockStyleTarget(type.style))
        case .input(let type, _):
            return type.spacingKey
        case .divider:
            return .kind(.divider)
        case .dividerFull:
            return .kind(.dividerFull)
        case .blockquote:
            return .kind(.blockquote)
        case .image:
            return .kind(.image)
        case .media:
            return .kind(.media)
        case .accordion:
            return .kind(.accordion)
        case .conditional:
            // A conditional's real rendered content depends on which branch is active, so it
            // has no fixed kind of its own; fall back to `.content` as a neutral default.
            return .kind(.content)
        }
    }
}

/// Reads the previous sibling's kind and the active spacing table from the environment and
/// applies the resolved top padding, if any, to the current block.
struct MarkdownPairwiseSpacingModifier: ViewModifier {
    let currentKind: MarkdownSpacingBlockKey
    @Environment(\.markdownPreviousBlockKind) private var previousKind
    @Environment(\.markdownBlockSpacingRules) private var rules

    func body(content: Content) -> some View {
        let extraTop = previousKind.flatMap { rules?.spacing(from: $0, to: currentKind) } ?? 0
        content.padding(.top, extraTop)
    }
}
