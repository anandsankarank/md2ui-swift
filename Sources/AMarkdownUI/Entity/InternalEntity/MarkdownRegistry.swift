//
//  MarkdownRegistry.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/9/26.
//
import Foundation

struct MarkdownRegistry<Entry: Identifiable & Hashable & Sendable>: Sendable {
    var definitions: [String: Entry] = [:]

    func definition(for id: String) -> Entry? {
        definitions[id]
    }
}
