//
//  MarkdownBlockConfiguration.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/9/26.
//
import SwiftUI

@MainActor
public struct MarkdownBlockConfiguration {
    public let content: AnyView
    public let type: MarkdownBlockType
    /// Nested children view (non-nil only for list items that have sub-lists).
    /// Styles use this to control indentation; pass nil when there are no children.
    public let children: AnyView?

    public init(content: AnyView, type: MarkdownBlockType, children: AnyView? = nil) {
        self.content = content
        self.type = type
        self.children = children
    }
}
