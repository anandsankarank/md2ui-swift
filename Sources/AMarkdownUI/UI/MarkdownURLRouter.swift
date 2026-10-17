//
//  MarkdownURLRouter.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/16/26.
//

import Foundation

enum URLHandlingResult {
    case systemAction(URL)
    case footer(MarkdownFootnoteData)
    case actionTrigger(MarkdownAction.ActionTrigger)
    case actionTriggers([MarkdownAction.ActionTrigger])
}

enum MarkdownURLRouter {
    static func handle(
        url: URL,
        footnoteRegistry: MarkdownRegistry<MarkdownFootnoteData> = MarkdownRegistry()
    ) -> URLHandlingResult {
        if url.scheme == "markdown",
           url.host == "footnote",
           let id = url.query(for: "id"),
           let entry = footnoteRegistry.definition(for: id) {
            return .footer(entry)
        }

        // Delegate to unified trigger parser in ActionHandler
        let raw = url.absoluteString.removingPercentEncoding ?? url.absoluteString
        let triggers = ActionHandler.parseTriggers(raw, allowBareEvent: false, allowBareURL: false)
        if triggers.count == 1, let single = triggers.first {
            return .actionTrigger(single)
        } else if triggers.count > 1 {
            return .actionTriggers(triggers)
        }

        return .systemAction(url)
    }
}

// MARK: - URL extension for query parameter extraction

extension URL {
    func query(for key: String) -> String? {
        URLComponents(url: self, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == key }?
            .value
    }
}
