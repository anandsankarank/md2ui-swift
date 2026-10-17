//
//  MediaAccumulatorHandler.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import Foundation

struct MediaAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .media = tag { return true }
        return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .media(let media) = tag else { return }
        context.pushBlock(.media(media))
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {}
}
