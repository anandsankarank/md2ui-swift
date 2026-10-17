//
//  MarkdownPresentationCoordinator.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import SwiftUI

@MainActor
enum MarkdownPresentationCoordinator {

    // MARK: - Alert / Action Sheet Classification

    // Builds the registry entry for a `>>>` panel. For `.alert`/`.actionSheet` panels, the raw
    // body is parsed once up front (independent of the deferred render-time nested MarkdownView
    // parse) purely to classify it as native-presentable or requiring the rich fallback overlay.
    static func makePanelData(panel: MarkdownPanel, rawMarkdown: String) -> MarkdownPanelData {
        guard panel.displayMode == .alert || panel.displayMode == .actionSheet else {
            return MarkdownPanelData(panel: panel, rawMarkdown: rawMarkdown)
        }
        let innerParser = MarkdownSAXParser(markdown: rawMarkdown)
        let innerAccumulator = MarkdownUIAccumulator()
        innerParser.delegate = innerAccumulator
        innerParser.parse()

        var messageBlocks: [ParsedBlockType] = []
        var actions: [MarkdownPanelData.ActionButton] = []
        for block in innerAccumulator.UIBlocks {
            if case .action(let action, let labelBlocks) = block {
                actions.append(MarkdownPanelData.ActionButton(action: action, label: plainText(from: labelBlocks)))
            } else {
                messageBlocks.append(block)
            }
        }
        let requiresRich = messageBlocks.contains { block in
            if case .paragraph = block { return false }
            return true
        }
        let message = messageBlocks.compactMap { block -> String? in
            if case .paragraph(let text) = block { return String(text.characters) }
            return nil
        }.joined(separator: "\n\n")

        if actions.isEmpty {
            // Safety net: a pure-info alert with no `!!!` block still needs a way to dismiss.
            actions = [MarkdownPanelData.ActionButton(
                action: MarkdownAction(id: "\(panel.id)-ok", triggers: []),
                label: "OK"
            )]
        }

        return MarkdownPanelData(
            panel: panel,
            rawMarkdown: rawMarkdown,
            requiresRichPresentation: requiresRich,
            plainTextMessage: message,
            actions: actions
        )
    }

    // Reduces a parsed block tree to plain text — used for alert/action-sheet messages and
    // button labels, since native alert/action-sheet chrome cannot reliably render rich content.
    static func plainText(from blocks: [ParsedBlockType]) -> String {
        blocks.compactMap { block -> String? in
            switch block {
            case .paragraph(let text), .header(_, let text), .metric(_, let text, _):
                return String(text.characters)
            default:
                return nil
            }
        }.joined(separator: " ")
    }

    // Escape-key fallback for the strictly-modal rich dialog: fires the ghost/secondary
    // (cancel-role) action if one exists, then dismisses; otherwise consumes and does nothing,
    // since the dialog cannot be dismissed without an explicit choice.
    static func dismissRichDialogViaEscape(
        entry: MarkdownPanelData,
        executeAction: @escaping @Sendable (MarkdownAction.ActionTrigger) async -> Void,
        onDismiss: () -> Void
    ) {
        guard let cancelButton = entry.actions.first(where: {
            $0.action.style == .ghost || $0.action.style == .secondary
        }) else { return }
        for trigger in cancelButton.action.triggers {
            Task { await executeAction(trigger) }
        }
        onDismiss()
    }
}
