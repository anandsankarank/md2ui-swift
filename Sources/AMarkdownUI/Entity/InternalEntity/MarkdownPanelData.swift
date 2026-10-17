//
//  MarkdownPanelData.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/9/26.
//
import Foundation

struct MarkdownPanelData: Identifiable, Hashable, Sendable {
    /// A top-level `!!!` action inside an `alert`/`actionSheet` panel body, paired with its
    /// plain-text label (native alert/action-sheet chrome cannot reliably render rich content).
    struct ActionButton: Hashable, Sendable {
        let action: MarkdownAction
        let label: String
    }

    let panel: MarkdownPanel
    let rawMarkdown: String
    /// `true` when the panel body (excluding `!!!` actions) contains anything beyond plain
    /// paragraphs — tables, lists, inputs, groups, etc. Only meaningful for `.alert`/`.actionSheet`
    /// panels; always `false` for `.sheet`/`.page`, which never route through native presentation.
    let requiresRichPresentation: Bool
    /// Paragraph text from the panel body, joined by `"\n\n"`. Only meaningful when
    /// `requiresRichPresentation == false`.
    let plainTextMessage: String
    /// Top-level `!!!` action blocks in the panel body, in document order.
    let actions: [ActionButton]

    var id: String { panel.id }

    init(
        panel: MarkdownPanel,
        rawMarkdown: String,
        requiresRichPresentation: Bool = false,
        plainTextMessage: String = "",
        actions: [ActionButton] = []
    ) {
        self.panel = panel
        self.rawMarkdown = rawMarkdown
        self.requiresRichPresentation = requiresRichPresentation
        self.plainTextMessage = plainTextMessage
        self.actions = actions
    }
}
