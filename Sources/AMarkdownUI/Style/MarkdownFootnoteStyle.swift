//
//  MarkdownFootnoteStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/8/26.
//

import SwiftUI

struct MarkdownFootnoteStyle: ViewModifier {
    let title: String
    @Environment(\.dismiss) private var dismiss
    @State private var innerContentHeight: CGFloat = .zero

    func body(content: Content) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    content
                }
                .markdownPadding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    GeometryReader { geometry in
                        Color.clear
                            .task(id: geometry.size.height) {
                                innerContentHeight = geometry.size.height
                            }
                    }
                )
            }
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .imageScale(.medium)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
                #else
                ToolbarItem(placement: .automatic) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .imageScale(.medium)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
                #endif
            }
        }
        .presentationDetents([.height(innerContentHeight+56), .large])
    }
}

extension View {
    public func markdownFootnote(title: String) -> some View {
        self.modifier(MarkdownFootnoteStyle(title: title))
    }
}
