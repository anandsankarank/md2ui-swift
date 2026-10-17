//
//  MarkdownSheetStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/7/26.
//
import SwiftUI

struct MarkdownSheetStyle: ViewModifier {
    let title: String?
    @Environment(\.dismiss) private var dismiss
    func body(content: Content) -> some View {
        NavigationStack {
            ScrollView {
                content
                    .markdownPadding()
            }
            #if os(iOS)
            .background(Color(uiColor: .systemBackground))
            #else
            .background(Color(nsColor: .windowBackgroundColor))
            #endif
            .navigationTitle(title ?? "")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

extension View {
    /// Customises how bold and italic spans are rendered inside any MarkdownView in the view hierarchy.
    public func markdownSheet(_ title: String? = nil) -> some View {
        self.modifier(MarkdownSheetStyle(title: title))
    }
}
