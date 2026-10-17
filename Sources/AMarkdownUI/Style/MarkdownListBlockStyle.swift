//
//  MarkdownListBlockStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/15/26.
//
import SwiftUI

struct MarkdownListBlockStyle: ViewModifier {
    let type: MarkdownListBlockType

    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            content
        }
    }
}

extension View {
    /// Applies the default list-item decoration (marker + optional nested children indent).
    /// Call this inside a custom `.markdownBlockStyle` closure or your own `ViewModifier`
    /// to build on top of the default rendering while changing only what you need.
    public func markdownListBlock(type: MarkdownListBlockType) -> some View {
        self.modifier(MarkdownListBlockStyle(type: type))
    }
}
