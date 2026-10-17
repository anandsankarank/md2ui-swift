//
//  MarkdownTextView.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/15/26.
//

import SwiftUI

struct MarkdownTextView: View {
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownVariableState) private var variableState
    @Environment(\.openURL) private var openURL
    let text: AttributedString

    @State private var appearDate: Date = Date()

    // Collects every link run in the attributed string as a (label, url) pair.
    // Square brackets are stripped from footnote ref labels ([1] → 1).
    // Duplicate URLs are deduplicated; runs with empty labels are skipped.
    private var linkActions: [(label: String, url: URL)] {
        var seen = Set<URL>()
        return text.runs.compactMap { run -> (String, URL)? in
            guard let url = run.link, seen.insert(url).inserted else { return nil }
            let raw = String(text[run.range].characters).trimmingCharacters(in: .whitespaces)
            let label = raw.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
            return label.isEmpty ? nil : (label, url)
        }
    }

    var body: some View {
        if text.hasLiveTimer {
            TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
                renderedText(now: timeline.date)
            }
        } else {
            renderedText(now: Date())
        }
    }

    @ViewBuilder
    private func renderedText(now: Date) -> some View {
        let resolved = text
            .resolvingInterpolations(state: variableState, now: now, referenceDate: appearDate)
            .resolvedWithPalettes(fontPalette: fontPalette, colorPalette: colorPalette)
        let actions = linkActions
        // Apply custom actions only when 2+ links exist.
        // A single link in a Text is already tappable via SwiftUI's built-in link handling.
        if actions.count > 1 {
            Text(resolved)
                .modifier(LinkActionsModifier(links: actions, openURL: openURL))
        } else {
            Text(resolved)
        }
    }
}

// Registers one VoiceOver custom action per link so users can activate each
// link individually through the Actions rotor without needing to split the Text.
struct LinkActionsModifier: ViewModifier {
    let links: [(label: String, url: URL)]
    let openURL: OpenURLAction

    func body(content: Content) -> some View {
        links.reduce(AnyView(content)) { view, link in
            let url = link.url
            return AnyView(
                view.accessibilityAction(named: link.label) {
                    openURL(url)
                }
            )
        }
    }
}
