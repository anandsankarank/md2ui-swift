//
//  MarkdownPageStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/7/26.
//
import SwiftUI

struct MarkdownPageStyle: ViewModifier {
    let title: String?
    func body(content: Content) -> some View {
        ScrollView {
            content
                .markdownPadding()
        }
        .navigationTitle(title ?? "")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
    }
}

extension View {
    /// Customises how bold and italic spans are rendered inside any MarkdownView in the view hierarchy.
    public func markdownPage(_ title: String? = nil) -> some View {
        self.modifier(MarkdownPageStyle(title: title))
    }
}
