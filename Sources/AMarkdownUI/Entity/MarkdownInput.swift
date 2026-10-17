//
//  MarkdownInput.swift
//  MarkdownUI
//
import Foundation

public struct MarkdownInput: Equatable, Hashable, Sendable {
    public let id: String
    public let typeOf: InputType
    public let label: String?
    public let isDisabled: Bool
    public let style: InputStyle
    public let attributes: [String: String]
    /// Raw inner body content declared inside the input block (e.g. helper notes or custom payload).
    public let rawBody: String
    /// Structured inner body container.
    public var body: MarkdownCustomBody {
        MarkdownCustomBody(rawBody)
    }
    public let styleIdentifier: MarkdownStyleIdentifier
    /// Optional panel ID referenced for helper notes (e.g. `notes: >>>panelId`).
    public let notesPanelId: String?
    /// Dynamic rule expression that determines when this input is disabled (e.g. `disabled: !hasLicense`).
    public let disabledCondition: MarkdownRuleExpr?
    /// Validation rules authored directly on this input.
    public let validationRules: [MarkdownInputValidationRule]

    /// Evaluates whether this input is currently disabled based on static flags and dynamic state.
    public func isEffectivelyDisabled(state: [String: MarkdownVariable]) -> Bool {
        if isDisabled { return true }
        if let disabledCondition, disabledCondition.evaluate(state: state) { return true }
        return false
    }

    public init(
        id: String,
        typeOf: InputType,
        label: String? = nil,
        isDisabled: Bool = false,
        disabledCondition: MarkdownRuleExpr? = nil,
        validationRules: [MarkdownInputValidationRule] = [],
        style: InputStyle = .default,
        attributes: [String: String] = [:],
        rawBody: String = "",
        notesPanelId: String? = nil,
        styleIdentifier: MarkdownStyleIdentifier? = nil
    ) {
        self.id = id
        self.typeOf = typeOf
        self.label = label
        self.isDisabled = isDisabled
        self.disabledCondition = disabledCondition
        self.validationRules = validationRules
        self.rawBody = rawBody
        if let notesPanelId {
            self.notesPanelId = notesPanelId
        } else if let target = attributes["notes"], target.hasPrefix(">>>") {
            self.notesPanelId = String(target.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        } else {
            self.notesPanelId = nil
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

    public enum InputStyle: Equatable, Hashable, Sendable {
        case `default`
        case custom(name: String, attributes: [String: String])

        public static func custom(_ name: String, attributes: [String: String] = [:]) -> InputStyle {
            .custom(name: name, attributes: attributes)
        }

        public var rawValue: String {
            switch self {
            case .default: return "default"
            case .custom(let name, _): return name
            }
        }

        public static func == (lhs: InputStyle, rhs: InputStyle) -> Bool {
            switch (lhs, rhs) {
            case (.default, .default):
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

        public static func style(for string: String, attributes: [String: String] = [:]) -> InputStyle {
            let trimmed = string.trimmingCharacters(in: .whitespaces)
            switch trimmed.lowercased() {
            case "", "default":
                return .default
            default:
                return .custom(name: trimmed, attributes: attributes)
            }
        }
    }

    var inputId: String {
        switch typeOf {
        case .selections(let groupName, _): return groupName
        case .singleSelection(let groupName, _): return groupName
        default: return id
        }
    }

    public enum InputType: Equatable, Hashable, Sendable {
        case selections(group: String, style: SelectionsStyle)
        case singleSelection(group: String, style: SingleSelectionStyle)
        case text(TextConfig)
        case slider(SliderConfig)
        case toggle(ToggleConfig)
        case datePicker(DatePickerConfig)
        case segmented(SegmentedConfig)
        case progress(ProgressConfig)
        case searchablePicker(SearchablePickerConfig)

        var groupName: String {
            switch self {
            case .selections(let group, _):      return group
            case .singleSelection(let group, _): return group
            default:                             return ""
            }
        }
    }

    public enum SelectionsStyle: Equatable, Hashable, Sendable {
        case `default`
        case card
        case custom(String)

        static func style(for string: String) -> SelectionsStyle {
            switch string.trimmingCharacters(in: .whitespaces).lowercased() {
            case "card":        return .card
            case "", "default": return .default
            default:            return .custom(string.trimmingCharacters(in: .whitespaces))
            }
        }
    }

    public enum SingleSelectionStyle: Equatable, Hashable, Sendable {
        case `default`
        case card
        case custom(String)

        static func style(for string: String) -> SingleSelectionStyle {
            switch string.trimmingCharacters(in: .whitespaces).lowercased() {
            case "card":        return .card
            case "", "default": return .default
            default:            return .custom(string.trimmingCharacters(in: .whitespaces))
            }
        }
    }

    public enum MarkdownInputChange: Equatable, Hashable, Sendable {
        case selected
        case deselected
    }
}

// MARK: - Standard Input Config Types

public struct TextConfig: Equatable, Hashable, Sendable {
    public enum ValueType: String, Equatable, Hashable, Sendable {
        case string, email, phone, number, decimal, date
    }

    public enum Widget: Equatable, Hashable, Sendable {
        /// Digit mask applied while typing — `#` is a digit placeholder, other characters are literals.
        /// Meaningful for `phone` and `date` value types. Example: `(###) ###-####` or `##/##/####`
        case text(
            valueType: ValueType,
            isSecure: Bool,
            inputMask: String?
        )
        case textarea
    }
    public let widget: Widget
    public let placeholder: String?
    public var valueType: ValueType {
        if case let .text(valueType, _, _) = widget {
            return valueType
        }
        return .string
    }
}

public struct SliderConfig: Equatable, Hashable, Sendable {
    public let min: Double
    public let max: Double
    public let step: Double
    public let labels: [SliderLabel]?
    /// Initial value from `default:` (clamped to `min...max`). Falls back to `min` when omitted.
    public let defaultValue: Double?

    public init(min: Double, max: Double, step: Double, labels: [SliderLabel]? = nil, defaultValue: Double? = nil) {
        self.min = min
        self.max = max
        self.step = step
        self.labels = labels
        self.defaultValue = defaultValue.map { Swift.max(min, Swift.min(max, $0)) }
    }
}

public struct SliderLabel: Equatable, Hashable, Sendable {
    public let position: Double?
    public let text: String
}

public struct ToggleConfig: Equatable, Hashable, Sendable {
    /// Initial value from `default:` (e.g. `default=true`). Falls back to `false` when omitted.
    public let defaultValue: Bool?

    public init(defaultValue: Bool? = nil) {
        self.defaultValue = defaultValue
    }
}

public struct DatePickerConfig: Equatable, Hashable, Sendable {
    public enum Style: String, Equatable, Hashable, Sendable {
        case date, time, datetime
    }

    public let minDate: Date?
    public let maxDate: Date?
    public let style: Style
    /// DateFormatter format string controlling what is stored in MarkdownVariable.
    /// When set, MarkdownVariable stores a formatted string (e.g. "2024-12-25") instead of a Date.
    /// Example: `yyyy-MM-dd`, `MM/dd/yyyy`, `dd-MM-yyyy HH:mm`
    public let outputFormat: String?
}

public struct SegmentedConfig: Equatable, Hashable, Sendable {
    public let options: [String]
    public let defaultValue: String?

    public init(options: [String], defaultValue: String? = nil) {
        self.options = options
        self.defaultValue = defaultValue
    }
}

public struct ProgressConfig: Equatable, Hashable, Sendable {
    public let value: Double
    public let total: Double
    public let unit: String?
    public let valueExpr: String?
    public let totalExpr: String?

    public init(
        value: Double = 0.0,
        total: Double = 100.0,
        unit: String? = nil,
        valueExpr: String? = nil,
        totalExpr: String? = nil
    ) {
        self.value = value
        self.total = total
        self.unit = unit
        self.valueExpr = valueExpr
        self.totalExpr = totalExpr
    }
}

public struct MarkdownPickerOption: Identifiable, Hashable, Equatable, Sendable {
    public let id: String
    public let label: String

    public init(id: String, label: String) {
        self.id = id
        self.label = label
    }
}

public struct SearchablePickerConfig: Equatable, Hashable, Sendable {
    public let optionsKey: String
    public let placeholder: String

    public init(optionsKey: String, placeholder: String = "Search...") {
        self.optionsKey = optionsKey
        self.placeholder = placeholder
    }
}

