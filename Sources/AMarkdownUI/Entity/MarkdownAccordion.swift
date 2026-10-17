//
//  MarkdownAccordionItem.swift
//  MarkdownUI
//
import Foundation

public struct MarkdownAccordion: Sendable {
    let id: String
    let initiallyOpen: Bool
    let style: MarkdownAccordion.Style
    let defaultView: [ParsedBlockType]   // always visible trigger row
    let expandedView: [ParsedBlockType]  // revealed when expanded

    public enum Style:  Sendable, Equatable, Hashable {
        case chevron
        case showMore
        case custom(String)

        public static func markdownAccorditionStyle(from string: String) -> Style {
            switch string.lowercased() {
            case "chevron":
                return .chevron
            case "showmore":
                return .showMore
            default:
                return .custom(string)
            }
        }
    }

}
