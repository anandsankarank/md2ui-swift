//
//  MarkdownFootnoteData.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/9/26.
//
import Foundation

struct MarkdownFootnoteData: Identifiable, Hashable, Sendable {
    let id: String
    let number: Int
    let text: AttributedString
}
