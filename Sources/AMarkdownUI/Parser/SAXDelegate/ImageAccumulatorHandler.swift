//
//  ImageAccumulatorHandler.swift
//  MarkdownUI
//

struct ImageAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .image = tag { return true }
        return false
    }
    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .image(let alt, let url, let attributes) = tag else { return }
        context.pushBlock(.image(alt: alt, url: url, attributes: attributes))
    }
    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {}
}
