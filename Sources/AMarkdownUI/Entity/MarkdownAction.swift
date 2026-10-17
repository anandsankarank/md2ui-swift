//
//  MarkdownAction.swift
//  MarkdownUI
//
import Foundation
import SwiftUI

public struct MarkdownAction: Equatable, Hashable, Sendable {
    public let uuid: UUID = .init()
    public let id: String
    public let triggers: [ActionTrigger]
    public let style: ActionStyle
    public let full: Bool
    public let attributes: [String: String]
    /// Raw inner body content declared inside the action block.
    public let rawBody: String
    /// Structured inner body container.
    public var body: MarkdownCustomBody {
        MarkdownCustomBody(rawBody)
    }
    public let styleIdentifier: MarkdownStyleIdentifier
    /// Optional panel ID referenced for rich view content (e.g. `content: >>>panelId`).
    public let referencedPanelId: String?
    /// Whether the action is statically disabled.
    public let isDisabled: Bool
    /// Dynamic rule expression that determines when this action is disabled (e.g. `disabled: headphoneQty <= 1`).
    public let disabledCondition: MarkdownRuleExpr?

    public init(
        id: String,
        triggers: [ActionTrigger],
        style: ActionStyle = .secondary,
        full: Bool = false,
        isDisabled: Bool = false,
        disabledCondition: MarkdownRuleExpr? = nil,
        attributes: [String: String] = [:],
        rawBody: String = "",
        referencedPanelId: String? = nil,
        styleIdentifier: MarkdownStyleIdentifier? = nil
    ) {
        self.id = id
        self.triggers = triggers
        self.full = full
        self.isDisabled = isDisabled
        self.disabledCondition = disabledCondition
        self.rawBody = rawBody
        if let referencedPanelId {
            self.referencedPanelId = referencedPanelId
        } else if let target = attributes["content"] ?? attributes["view"] ?? attributes["label"],
                  target.hasPrefix(">>>") {
            self.referencedPanelId = String(target.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        } else {
            self.referencedPanelId = nil
        }
        if case .custom(let name, let customAttrs) = style {
            let merged = customAttrs.isEmpty ? attributes : customAttrs
            self.attributes = merged
            self.style = .custom(name: name, attributes: merged)
            self.styleIdentifier = styleIdentifier ?? MarkdownStyleIdentifier(name)
        } else {
            self.style = style
            self.attributes = attributes
            self.styleIdentifier = styleIdentifier ?? MarkdownStyleIdentifier(style.rawValue)
        }
    }

    /// Evaluates whether this action is currently disabled based on static flags and dynamic state.
    public func isEffectivelyDisabled(state: [String: MarkdownVariable]) -> Bool {
        if isDisabled { return true }
        if let disabledCondition, disabledCondition.evaluate(state: state) { return true }
        return false
    }

    /// The effective alignment derived from the semantic `style`:
    /// CTA pill buttons (`primary`, `secondary`, `destructive`) center content;
    /// text actions (`ghost`, `plain`) align to `.leading`.
    public var resolvedAlignment: TextAlignment {
        switch style {
        case .ghost, .plain, .chevron:
            return .leading
        default:
            return .center
        }
    }

    /// Whether the action displays a trailing disclosure chevron (e.g. for navigation list rows).
    public var hasChevron: Bool {
        style == .chevron || attributes["chevron"]?.lowercased() == "true" || attributes["chevron"] != nil
    }

    // MARK: - Nested Types

    /// Visual emphasis level of the button.
    public enum ActionStyle: Equatable, Hashable, Sendable {
        case primary
        case secondary
        /// Minimal button with no background or border — just text and padding.
        case ghost
        case destructive
        case plain
        case processing
        /// iOS-style navigation list item row with leading text and trailing disclosure chevron.
        case chevron
        /// A host-app-defined style name with arbitrary dynamic properties.
        case custom(name: String, attributes: [String: String])

        public static func custom(_ name: String, attributes: [String: String] = [:]) -> ActionStyle {
            .custom(name: name, attributes: attributes)
        }

        public var rawValue: String {
            switch self {
            case .primary: return "primary"
            case .secondary: return "secondary"
            case .ghost: return "ghost"
            case .destructive: return "destructive"
            case .plain: return "plain"
            case .processing: return "processing"
            case .chevron: return "chevron"
            case .custom(let name, _): return name
            }
        }

        public static func == (lhs: ActionStyle, rhs: ActionStyle) -> Bool {
            switch (lhs, rhs) {
            case (.primary, .primary), (.secondary, .secondary), (.ghost, .ghost),
                 (.destructive, .destructive), (.plain, .plain), (.processing, .processing),
                 (.chevron, .chevron):
                return true
            case (.custom(let lName, let lAttrs), .custom(let rName, let rAttrs)):
                guard lName.lowercased() == rName.lowercased() else { return false }
                if !lAttrs.isEmpty && !rAttrs.isEmpty {
                    return lAttrs == rAttrs
                }
                return true
            default:
                return false
            }
        }

        public func hash(into hasher: inout Hasher) {
            switch self {
            case .custom(let name, _):
                hasher.combine(name.lowercased())
            default:
                hasher.combine(rawValue)
            }
        }

        /// Maps this style to a native SwiftUI `ButtonRole` for alert/action-sheet presentation
        /// (see the `displayMode: alert`/`actionSheet` panel role table in SYNTAX.md).
        public var swiftUIRole: ButtonRole? {
            switch self {
            case .destructive: return .destructive
            case .ghost, .secondary: return .cancel
            case .primary, .plain, .processing, .chevron, .custom: return nil
            }
        }

        public static func style(for string: String, attributes: [String: String] = [:]) -> ActionStyle {
            let v = string.trimmingCharacters(in: .whitespaces)
            guard !v.isEmpty else { return .secondary }

            if v.contains(":") {
                return .custom(name: v, attributes: attributes)
            }

            switch v.lowercased() {
            case "primary":                             return .primary
            case "secondary":                           return .secondary
            case "ghost":                               return .ghost
            case "destructive":                         return .destructive
            case "plain":                               return .plain
            case "processing", "process":               return .processing
            case "chevron", "list", "navigation", "cell", "tableview", "tableviewcell": return .chevron
            default:                                    return .custom(name: v, attributes: attributes)
            }
        }
    }

    public enum ActionTrigger: Codable, Equatable, Hashable, Sendable {
        case submit(formId: String, variables: [String])
        case openURL(url: URL)
        // URL containing {{key}} tokens — resolved against variable state at trigger time.
        case openURLTemplate(template: String)
        case openPanel(panelId: String)
        case event(name: String)
        case setState(key: String, value: String)
        case toggleState(key: String)
        case clearState(key: String)
        case insertItem(arrayKey: String, payload: String)
        case removeItem(arrayKey: String, match: String)
    }
}

public struct MarkdownActionCellModel: Equatable, Hashable, Sendable {
    public let icon: String?
    public let title: String
    public let subtitle: String?

    public init(icon: String? = nil, title: String, subtitle: String? = nil) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
    }
}

extension MarkdownAction {
    public var cellModel: MarkdownActionCellModel {
        let explicitIcon = attributes["icon"]
        let explicitSubtitle = attributes["subtitle"] ?? attributes["detail"] ?? attributes["desc"]

        var text = rawBody.trimmingCharacters(in: .whitespacesAndNewlines)
        var detectedIcon: String? = explicitIcon

        // Detect leading emoji if no explicit icon
        if detectedIcon == nil, let firstChar = text.first, firstChar.isEmoji {
            detectedIcon = String(firstChar)
            text = String(text.dropFirst()).trimmingCharacters(in: .whitespaces)
        }

        var detectedTitle = text
        var detectedSubtitle = explicitSubtitle

        if detectedSubtitle == nil {
            let separators = ["\n", " — ", " – ", " -- ", " - ", " | "]
            for sep in separators {
                if let range = text.range(of: sep) {
                    detectedTitle = String(text[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                    let sub = String(text[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                    if !sub.isEmpty {
                        detectedSubtitle = sub
                    }
                    break
                }
            }
        }

        if detectedTitle.hasPrefix("**") && detectedTitle.hasSuffix("**") && detectedTitle.count >= 4 {
            detectedTitle = String(detectedTitle.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespaces)
        }

        return MarkdownActionCellModel(
            icon: detectedIcon,
            title: detectedTitle,
            subtitle: detectedSubtitle
        )
    }
}

extension Character {
    public var isEmoji: Bool {
        guard let firstScalar = unicodeScalars.first else { return false }
        return firstScalar.properties.isEmoji &&
            (firstScalar.properties.isEmojiPresentation ||
             unicodeScalars.count > 1 ||
             firstScalar.value >= 0x203C)
    }
}

