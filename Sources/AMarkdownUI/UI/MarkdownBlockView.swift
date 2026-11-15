//
//  MarkdownBlockView.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/15/26.
//

import SwiftUI

struct MarkdownBlockView: View {
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownBlockStyle) private var blockStyle
    @Environment(\.markdownParentBlockType) private var parentBlockType
    @Environment(\.markdownLiveContentRegistry) private var liveContentRegistry
    @Environment(\.markdownPanelRegistry) private var panelRegistry
    @Environment(\.markdownValueById) private var values
    let block: [ParsedBlockType]
    var body: some View {
        renderDocumentBlocks(block)
    }

    struct IdentifiedBlock: Identifiable, Sendable {
        let id: String
        let block: ParsedBlockType

        static func generate(from blocks: [ParsedBlockType]) -> [IdentifiedBlock] {
            blocks.enumerated().map { index, block in
                let stableId: String = {
                    switch block {
                    case .action(let type, _):
                        return "action-\(type.id)"
                    case .input(let type, _):
                        return "input-\(type.id)"
                    case .group(let type, _):
                        return type.id.isEmpty ? "group-\(index)" : "group-\(type.id)"
                    case .accordion(let id, _):
                        return "accordion-\(id)"
                    case .panel(let type, _):
                        return "panel-\(type.id)"
                    case .footnoteDefinition(let id, _, _):
                        return "fn-\(id)"
                    case .conditional(let item):
                        return item.id.isEmpty ? "cond-\(index)" : "cond-\(item.id)"
                    case .header(let level, _):
                        return "header-\(level)-\(index)"
                    case .metric(let level, _, _):
                        return "metric-\(level)-\(index)"
                    case .paragraph:
                        return "p-\(index)"
                    case .unorderedList:
                        return "ul-\(index)"
                    case .orderedList:
                        return "ol-\(index)"
                    case .table:
                        return "table-\(index)"
                    case .codeBlock:
                        return "code-\(index)"
                    case .divider:
                        return "div-\(index)"
                    case .dividerFull:
                        return "divfull-\(index)"
                    case .blockquote:
                        return "quote-\(index)"
                    case .image(_, let url, _):
                        return "img-\(url)-\(index)"
                    case .media(let media):
                        return "media-\(media.kind.rawValue)-\(media.id)"
                    }
                }()
                return IdentifiedBlock(id: stableId, block: block)
            }
        }
    }

    private func identifiedBlocks(from blocks: [ParsedBlockType]) -> [IdentifiedBlock] {
        IdentifiedBlock.generate(from: blocks)
    }

    @ViewBuilder
    func renderBlocks(_ blocks: [ParsedBlockType]) -> some View {
        let items = identifiedBlocks(from: blocks)
        // Each item's previous sibling's spacing kind, precomputed as a pure transform of
        // `items` (no shared mutable state) so `MarkdownPairwiseSpacingModifier` can resolve
        // pairwise spacing rules regardless of how many times or what order SwiftUI evaluates
        // any given block's render path.
        let previousKinds: [MarkdownSpacingBlockKey?] = [nil] + items.dropLast().map { $0.block.spacingKey }
        let lastIndex = items.count - 1
        ForEach(Array(items.enumerated()), id: \.1.id) { index, item in
            let previousKind = previousKinds[index]
            let isInsideContainer: Bool = {
                guard let parent = parentBlockType else { return false }
                if case .content = parent { return false }
                return true
            }()
            let isIgnored: Bool = {
                switch item.block {
                case .divider, .dividerFull, .table:
                    return true
                case .group(let group, _):
                    return group.style == .carousel || group.style == .auto || group.style == .hero
                default:
                    return false
                }
            }()
            let isBleed: Bool = {
                switch item.block {
                case .dividerFull:
                    return isInsideContainer
                case .group(let group, _):
                    return group.style == .hero
                default:
                    return false
                }
            }()
            // A trailing action block (e.g. a "Select Plan" button at the end of a card) is
            // automatically pinned to the bottom of its container whenever that container ends
            // up taller than its content needs — no markdown attribute required. This only ever
            // changes anything when an ancestor (e.g. a carousel matching card heights to its
            // tallest sibling) gives the container leftover height; see `AdaptiveVerticalLayout`.
            let isBottomAlignedAction: Bool = {
                guard index == lastIndex else { return false }
                if case .action = item.block { return true }
                return false
            }()
            renderBlock(item.block)
                .id(item.id)
                .markdownIgnoreInContainerSizing(isIgnored)
                .markdownBleedLayout(isBleed)
                .markdownBottomAlignedInContainer(isBottomAlignedAction)
                .environment(\.markdownPreviousBlockKind, previousKind)
        }
    }

    // Separates footnote definitions from main content and renders them as a section at the bottom.
    @ViewBuilder
    func renderDocumentBlocks(_ blocks: [ParsedBlockType]) -> some View {
        let mainBlocks = blocks.filter { block in
            if case .footnoteDefinition = block { return false }
            if case .panel = block { return false }
            return true
        }
        renderBlocks(mainBlocks)
    }

    @ViewBuilder
    func renderBlock(_ block: ParsedBlockType) -> some View {
        switch block {
        case .header(let level, let text):
            let config = MarkdownBlockConfiguration(
                content: AnyView(
                    MarkdownTextView(text: text)
                ),
                type: .header(level: level),
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .metric(let level, let text, let delta):
            let metricView = MarkdownMetricView(level: level, text: text, delta: delta)
            let config = MarkdownBlockConfiguration(
                content: AnyView(metricView),
                type: .header(level: level),
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .paragraph(let text):
            let config = MarkdownBlockConfiguration(
                content: AnyView(
                    MarkdownTextView(text: text)
                ),
                type: .paragraph,
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .unorderedList(let block):
            let resolved = block.resolvedWithPalettes(fontPalette: fontPalette, colorPalette: colorPalette)
            let config = MarkdownBlockConfiguration(
                content: AnyView(
                    MarkdownListBlockView(block: resolved)
                ),
                type: .unorderedList,
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .orderedList(let block):
            let resolved = block.resolvedWithPalettes(fontPalette: fontPalette, colorPalette: colorPalette)
            let config = MarkdownBlockConfiguration(
                content: AnyView(
                    MarkdownListBlockView(block: resolved)
                ),
                type: .orderedList,
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .table(let headers, let rows, let alignments):
            let config = MarkdownBlockConfiguration(
                content: AnyView(
                    MarkdownTableView(headers: headers, rows: rows, alignments: alignments)
                ),
                type: .table,
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .codeBlock(let language, let code):
            let config = MarkdownBlockConfiguration(
                content: AnyView(
                    Text(code)
                ),
                type: .codeBlock(language: language),
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .group(let type, let blocks):
            if type.style.isChart {
                let colorMode: MarkdownChartColorMode = {
                    let colorAttr = (type.attributes["color"] ?? type.attributes["palette"] ?? "").lowercased()
                    if colorAttr == "same" || colorAttr == "same-color" || colorAttr == "samecolor" || colorAttr == "single" {
                        return .sameColor
                    } else if colorAttr == "monochrome" || colorAttr == "mono" || colorAttr == "shades" {
                        return .monochrome
                    }
                    return .standard
                }()

                let selectionVar = type.attributes["selection"] ?? type.attributes["bind"]
                let triggers: [String] = {
                    var list: [String] = []
                    if let onSelect = type.attributes["onSelect"] {
                        list.append(contentsOf: onSelect.split(separator: Character(";")).map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
                    }
                    if let triggerAttr = type.attributes["trigger"] {
                        list.append(contentsOf: triggerAttr.split(separator: Character(";")).map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
                    }
                    return list
                }()
                let isInteractive = type.attributes["interactive"]?.lowercased() == "true" || selectionVar != nil || !triggers.isEmpty

                if let tableIndex = blocks.firstIndex(where: { if case .table = $0 { return true }; return false }),
                   case .table(let headers, let rows, let alignments) = blocks[tableIndex],
                   let chartData = MarkdownChartParser.buildChartData(
                       type: type.style.chartType,
                       colorMode: colorMode,
                       headers: headers,
                       rows: rows,
                       alignments: alignments,
                       selectionVariable: selectionVar,
                       triggers: triggers,
                       isInteractive: isInteractive
                   ) {
                    let nonTableBlocks = blocks.enumerated().filter { $0.offset != tableIndex }.map { $0.element }
                    let chartContent = VStack(alignment: .leading, spacing: 12) {
                        if !nonTableBlocks.isEmpty {
                            renderBlocks(nonTableBlocks)
                        }
                        MarkdownChartView(data: chartData)
                    }
                    let config = MarkdownBlockConfiguration(
                        content: AnyView(chartContent),
                        type: .chart(chartData)
                    )
                    blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
                } else {
                    #if DEBUG
                    let _ = {
                        let reason: String = {
                            if !blocks.contains(where: { if case .table = $0 { return true }; return false }) {
                                return "missing tabular data (| ... | ... |)"
                            } else {
                                return "table contains no valid numeric data columns"
                            }
                        }()
                        print("[MarkdownUI Warning] Group '\(type.id.isEmpty ? type.style.rawValue : type.id)' specified chart style '\(type.style.rawValue)', but could not build chart (\(reason)). Falling back to standard container rendering.")
                    }()
                    #endif
                    let config = MarkdownBlockConfiguration(
                        content: AnyView(renderBlocks(blocks)),
                        type: .group(type)
                    )
                    blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
                        .environment(\.markdownGroupItemCount, blocks.count)
                }
            } else {
                let childContent: AnyView = {
                    // Strict Option 2 policy: only groups styled with `style: liveContent` can be replaced.
                    // If consuming application attempts to replace any non-liveContent group, it is strictly ignored.
                    if type.style == .liveContent,
                       let entry = liveContentRegistry[type.id],
                       let dynamicView = entry.build() {
                        return AnyView(
                            dynamicView
                                .accessibilityElement(children: .contain)
                                .transition(.opacity)
                        )
                    } else {
                        return AnyView(
                            renderBlocks(blocks)
                        )
                    }
                }()

                let config = MarkdownBlockConfiguration(
                    content: childContent,
                    type: .group(type),
                )
                blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
                    .environment(\.markdownGroupItemCount, blocks.count)
                    .onAppear {
                        if let announcement = type.attributes["announce"] ?? type.attributes["accessibility"], !announcement.isEmpty {
                            let resolved = announcement.resolvingInterpolations(state: values.wrappedValue)
                            MarkdownAccessibilityAnnouncer.announce(resolved)
                        }
                    }
            }
        case .divider:
            let config = MarkdownBlockConfiguration(
                content: AnyView(EmptyView()),
                type: .divider,
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .dividerFull:
            let config = MarkdownBlockConfiguration(
                content: AnyView(EmptyView()),
                type: .dividerFull,
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .blockquote(_, let blocks):
            let config = MarkdownBlockConfiguration(
                content: AnyView(renderBlocks(blocks)),
                type: .blockquote,
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .image(let alt, let url, let attributes):
            let config = MarkdownBlockConfiguration(
                content: AnyView(MarkdownImageView(alt: alt, url: url)),
                type: .image(alt: alt, url: url, attributes: attributes)
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .media(let media):
            let mediaView: AnyView = {
                switch media.kind {
                case .video:
                    if let url = media.resolvedURL {
                        if MarkdownEmbedHelper.isVideoURL(url) && (url.absoluteString.contains("youtube") || url.absoluteString.contains("vimeo") || url.absoluteString.contains("youtu.be")) {
                            return AnyView(MarkdownEmbedView(url: media.resolvedEmbedURL ?? url))
                        }
                        return AnyView(MarkdownVideoView(url: url, autoplay: media.autoplay, loop: media.loop, muted: media.muted))
                    } else {
                        return AnyView(EmptyView())
                    }
                case .audio:
                    if media.resolvedURL != nil {
                        return AnyView(MarkdownAudioPlayerView(media: media))
                    } else {
                        return AnyView(EmptyView())
                    }
                case .embed:
                    if let url = media.resolvedEmbedURL ?? media.resolvedURL {
                        return AnyView(MarkdownEmbedView(url: url))
                    } else {
                        return AnyView(EmptyView())
                    }
                }
            }()
            let config = MarkdownBlockConfiguration(
                content: mediaView,
                type: .media(media)
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)

        case .action(let type, let blocks):
            let actionLabel: AnyView = {
                if !blocks.isEmpty {
                    return AnyView(
                        renderBlocks(blocks)
                            .environment(\.markdownParentBlockType, .button(style: type.style, full: type.full))
                    )
                } else if let panelId = type.referencedPanelId,
                          let panel = panelRegistry.definition(for: panelId) {
                    return AnyView(
                        MarkdownView(markdown: panel.rawMarkdown)
                            .environment(\.markdownParentBlockType, .button(style: type.style, full: type.full))
                    )
                } else if !type.rawBody.isEmpty {
                    return AnyView(
                        MarkdownTextView(text: AttributedString(type.rawBody))
                            .environment(\.markdownParentBlockType, .button(style: type.style, full: type.full))
                    )
                }
                return AnyView(EmptyView())
            }()
            let config = MarkdownBlockConfiguration(
                content: AnyView(
                    MarkdownActionView(action: type, links: extractLinks(from: blocks)) {
                        actionLabel
                    }
                ),
                type: .button(style: type.style, full: type.full)
            )
            blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
        case .input(let type, let blocks):
            let inputNotes: AnyView? = {
                if !blocks.isEmpty {
                    return AnyView(renderBlocks(blocks))
                } else if let notesId = type.notesPanelId,
                          let panel = panelRegistry.definition(for: notesId) {
                    return AnyView(MarkdownView(markdown: panel.rawMarkdown))
                } else if !isStandardInputType(type), let label = type.label, !label.isEmpty {
                    return AnyView(Text(label))
                }
                return nil
            }()
            let inputContent = AnyView(
                MarkdownInputView(input: type) {
                    if let inputNotes {
                        inputNotes
                    } else {
                        EmptyView()
                    }
                }
            )
            let config = MarkdownBlockConfiguration(
                content: inputContent,
                type: inputBlockType(for: type),
                children: isStandardInputType(type) ? inputNotes : nil,
            )
            // Wrap in a bridge view so MarkdownTextAreaChrome / MarkdownTextFieldChrome
            // can read markdownInputLable and markdownInputError from their parent env.
            // Both modifiers are applied OUTSIDE MarkdownInputView (as parent wrappers),
            // so env injected inside MarkdownInputView cannot reach them.
            MarkdownInputStyleBridge(
                inputId: type.inputId,
                label: type.label,
                isDisabled: type.isDisabled,
                disabledCondition: type.disabledCondition,
                content: blockStyle.render(config, fallback: MarkdownBlockStyleKey.defaultValue)
            )
        case .conditional(let item):
            MarkdownConditionalView(item: item)
        case .accordion(let id, let item):
            MarkdownAccordionView(id: id, item: item)
        default:
            EmptyView()
        }
    }

    // Recursively collects all link runs from a block tree as (label, url) pairs.
    // Duplicate URLs are deduplicated. Square brackets are stripped from footnote
    // ref labels ([1] → 1) so VoiceOver announces them cleanly.
    // All URL schemes are included — markdown://, mailto:, https:// — each represents
    // a real user-intended action (open sheet, open mail, open URL).
    private func extractLinks(from blocks: [ParsedBlockType]) -> [(label: String, url: URL)] {
        var seen = Set<URL>()
        var result: [(label: String, url: URL)] = []

        func collect(_ blocks: [ParsedBlockType]) {
            for block in blocks {
                let attr: AttributedString?
                switch block {
                case .paragraph(let a):               attr = a
                case .header(_, let a), .metric(_, let a, _): attr = a
                default:                              attr = nil
                }
                if let attr {
                    for run in attr.runs {
                        guard let url = run.link, seen.insert(url).inserted else { continue }
                        let raw = String(attr[run.range].characters).trimmingCharacters(in: .whitespaces)
                        let label = raw.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
                        if !label.isEmpty { result.append((label, url)) }
                    }
                }
                switch block {
                case .group(_, let children), .action(_, let children):
                    collect(children)
                default: break
                }
            }
        }

        collect(blocks)
        return result
    }



    private func isStandardInputType(_ input: MarkdownInput) -> Bool {
        switch input.typeOf {
        case .selections, .singleSelection: return false
        default: return true
        }
    }

    private func inputBlockType(for input: MarkdownInput) -> MarkdownBlockType {
        switch input.typeOf {
        case .selections(_, let style):      return .selections(style: style, full: false)
        case .singleSelection(_, let style): return .singleSelection(style: style, full: false)
        case .text(let config):
            if case .textarea = config.widget {
                return .inputArea(
                    placeHolder: config.placeholder,
                    full: false,
                    style: input.style
                )
            } else {
                return .inputField(style: input.style, full: false)
            }
        case .slider(let config):
            return .slider(style: input.style, full: false, config: config)
        case .datePicker(let config):
            return .datePicker(style: input.style, config: config, full: false)
        case .toggle:
            return .toggle(style: input.style, full: false)
        case .segmented(let config):
            return .segmented(style: input.style, full: false, config: config)
        case .progress(let config):
            return .progress(style: input.style, full: false, config: config)
        case .searchablePicker(let config):
            return .searchablePicker(style: input.style, full: false, config: config)
        }
    }
}

extension MarkdownListItem {
    @MainActor
    func resolvedWithPalettes(fontPalette: MarkdownFontPalette, colorPalette: MarkdownColorPalette) -> MarkdownListItem {
        MarkdownListItem(
            text: text.resolvedWithPalettes(fontPalette: fontPalette, colorPalette: colorPalette),
            index: index,
            children: children?.resolvedWithPalettes(fontPalette: fontPalette, colorPalette: colorPalette)
        )
    }
}

extension MarkdownListBlock {
    @MainActor
    func resolvedWithPalettes(fontPalette: MarkdownFontPalette, colorPalette: MarkdownColorPalette) -> MarkdownListBlock {
        switch self {
        case .unordered(let items):
            return .unordered(items: items.map { $0.resolvedWithPalettes(fontPalette: fontPalette, colorPalette: colorPalette) })
        case .ordered(let items):
            return .ordered(items: items.map { $0.resolvedWithPalettes(fontPalette: fontPalette, colorPalette: colorPalette) })
        }
    }
}
