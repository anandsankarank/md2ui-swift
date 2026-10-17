//
//  MarkdownBlockquoteStyle.swift
//  MarkdownUI
//

import SwiftUI

struct MarkdownBlockquoteStyle: ViewModifier {
    func body(content: Content) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Rectangle()
                .fill(Color.secondary.opacity(0.4))
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 8) {
                content
            }
            .foregroundStyle(.secondary)
        }
    }
}

extension View {
    public func markdownBlockquote() -> some View {
        self.modifier(MarkdownBlockquoteStyle())
    }
}
