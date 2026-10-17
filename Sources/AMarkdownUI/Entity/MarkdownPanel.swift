//
//  MarkdownPanel.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/6/26.
//
import SwiftUI

public struct MarkdownPanel: Equatable, Hashable, Sendable {
    public enum DisplayMode: String, Sendable {
        case sheet
        case page
        case alert
        // Explicit lowercase rawValue: `.mode(for:)` lowercases the input before matching,
        // but Swift synthesizes "actionSheet" verbatim for a camelCase case name otherwise.
        case actionSheet = "actionsheet"

        static func mode(for string: String?) -> DisplayMode {
            guard let string else { return .sheet }
            return DisplayMode(rawValue: string.lowercased()) ?? .sheet
        }
    }

    public let id: String
    public let title: String?
    public let displayMode: DisplayMode

    public init(
        id: String,
        title: String? = nil,
        displayMode: DisplayMode = .sheet
    ) {
        self.id = id
        self.title = title
        self.displayMode = displayMode
    }
}
