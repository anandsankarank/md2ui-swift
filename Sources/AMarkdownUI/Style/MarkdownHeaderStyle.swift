//
//  MarkdownHeaderStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//

import SwiftUI

struct MarkdownHeaderStyle: ViewModifier {
    @Environment(\.markdownParentBlockType) private var parentBlockType
    @Environment(\.markdownGroupAlignment) private var groupAlignment
    let level: Int
    func body(content: Content) -> some View {
        let textAlignment: TextAlignment = {
            if case .button(let style, _) = parentBlockType {
                switch style {
                case .ghost, .plain: return .leading
                default: return .center
                }
            }
            if case .group = parentBlockType {
                return groupAlignment
            }
            return .leading
        }()

        content
            .frame(alignment: textAlignment.frameAlignment)
            .multilineTextAlignment(textAlignment)
            .font(font(for: level))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    func font(for level: Int) -> Font {
        switch level {
        case 1: return .largeTitle
        case 2: return .title
        case 3: return .title2
        case 4: return .title3
        case 5: return .headline
        default: return .subheadline
        }
    }
}

extension View {
    /// Customises how bold and italic spans are rendered inside any MarkdownView in the view hierarchy.
    public func markdownHeader(_ level: Int) -> some View {
        self.modifier(MarkdownHeaderStyle(level: level))
    }
}
