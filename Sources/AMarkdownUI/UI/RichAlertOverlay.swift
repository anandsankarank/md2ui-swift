//
//  RichAlertOverlay.swift
//  MarkdownUI
//

import SwiftUI

// Strictly-modal fallback presentation for `alert`/`actionSheet` panels whose body contains
// more than plain paragraphs + buttons (tables, lists, inputs, etc. — see
// `MarkdownPanelData.requiresRichPresentation`). Hosts the panel's raw markdown in an
// unmodified, self-contained nested `MarkdownView` — identical to how `sheet` panels already
// render — wrapped in chrome that cannot be dismissed except via one of its own `!!!` buttons.
struct RichAlertOverlay: View {
    let entry: MarkdownPanelData
    /// Fires whenever any `!!!` button inside the hosted dialog is tapped — a button tap
    /// always dismisses the dialog, regardless of what trigger it fired.
    let onAnyButtonTapped: () -> Void
    let onDismissViaEscape: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { } // swallow backdrop taps — never dismisses

            VStack(alignment: .leading, spacing: 0) {
                if let title = entry.panel.title, !title.isEmpty {
                    Text(title)
                        .font(.headline)
                        .padding(.horizontal)
                        .padding(.top)
                        .padding(.bottom, 12)
                    Divider()
                }
                ScrollView {
                    MarkdownView(markdown: entry.rawMarkdown, onAnyTriggerFired: { _ in onAnyButtonTapped() })
                        .padding()
                        // Tables are deliberately excluded from AdaptiveVerticalLayout's own
                        // width calculation (ADR 003 in ARCHITECTURE.md — so they never force a
                        // card to blow out on wide screens), so a dialog whose only other
                        // content is a couple of small buttons would otherwise resolve a width
                        // too narrow for its own table, wrapping cell text mid-word. This floor
                        // gives the table room without letting it dictate the container's width.
                        .markdownMinContentWidth(420)
                }
                .frame(maxHeight: 340)
            }
            .frame(maxWidth: 420)
            .background(.background, in: RoundedRectangle(cornerRadius: 16))
            .padding(24)
            .accessibilityAddTraits(.isModal)
        }
        .transition(.opacity)
        .escapeKeyDismissible(onEscape: onDismissViaEscape)
        .clearPresentationBackground()
    }
}

private extension View {
    // `.onKeyPress` requires iOS 17/macOS 14; the package's minimum deployment target is
    // iOS 16/macOS 13, so Escape-key handling degrades gracefully to a no-op below that.
    @ViewBuilder
    func escapeKeyDismissible(onEscape: @escaping () -> Void) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            self.onKeyPress(.escape) {
                onEscape()
                return .handled
            }
        } else {
            self
        }
    }

    // This view is hosted via `.fullScreenCover`, which otherwise gives it an opaque system
    // background — clearing it lets our own `Color.black.opacity(0.45)` scrim show the
    // underlying document faintly through the dim, matching a true overlay's appearance.
    // `.presentationBackground` requires iOS 16.4/macOS 13.3; below that the cover falls back
    // to its default opaque background (the scrim still renders, just without the see-through).
    @ViewBuilder
    func clearPresentationBackground() -> some View {
        if #available(iOS 16.4, macOS 13.3, *) {
            self.presentationBackground(.clear)
        } else {
            self
        }
    }
}
