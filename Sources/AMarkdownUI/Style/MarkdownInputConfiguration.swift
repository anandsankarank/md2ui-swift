//
//  MarkdownInputConfiguration.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/13/26.
//

import SwiftUI

/// Configuration model passed to host-application custom form input style renderers.
@MainActor
public struct MarkdownInputConfiguration {
    /// Unique input identifier (e.g. `??? verificationCode`).
    public let id: String
    /// The input widget type name (e.g. `"text"`, `"toggle"`, `"slider"`).
    public let typeOf: String
    /// The parsed style identifier (e.g. `app:splitOtp`).
    public let style: MarkdownStyleIdentifier
    /// Optional field label text.
    public let label: String?
    /// All dynamic key-value properties defined in the input header before `---`.
    public let attributes: [String: String]
    /// Pre-rendered helper notes declared after `---`.
    public let notes: AnyView?
    /// Structured inner body content declared between `---` and `???`.
    public let body: MarkdownCustomBody
    /// Whether the input is disabled (`disabled: true`).
    public let isDisabled: Bool
    /// Reactive validation error message populated from `///` rules upon form validation failure.
    public let errorMessage: String?
    /// Two-way reactive binding to the document's variable state for this input field.
    public let value: Binding<String>

    public init(
        id: String,
        typeOf: String,
        style: MarkdownStyleIdentifier,
        label: String?,
        attributes: [String: String],
        notes: AnyView?,
        body: MarkdownCustomBody = MarkdownCustomBody(""),
        isDisabled: Bool,
        errorMessage: String?,
        value: Binding<String>
    ) {
        self.id = id
        self.typeOf = typeOf
        self.style = style
        self.label = label
        self.attributes = attributes
        self.notes = notes
        self.body = body
        self.isDisabled = isDisabled
        self.errorMessage = errorMessage
        self.value = value
    }
}

public typealias MarkdownCustomInputStyleResolver = @MainActor (MarkdownInputConfiguration) -> AnyView?

struct MarkdownCustomInputStylesKey: EnvironmentKey {
    static let defaultValue: [String: MarkdownCustomInputStyleResolver] = [:]
}

extension EnvironmentValues {
    public var markdownCustomInputStyles: [String: MarkdownCustomInputStyleResolver] {
        get { self[MarkdownCustomInputStylesKey.self] }
        set { self[MarkdownCustomInputStylesKey.self] = newValue }
    }
}

extension View {
    /// Registers a custom form input style renderer for a namespaced or custom style identifier (e.g. `"app:splitOtp"`).
    ///
    /// - Parameters:
    ///   - identifier: The style identifier matching the markdown `style: [namespace:]name` attribute.
    ///   - transform: A closure producing the custom SwiftUI view for this input configuration.
    public func registerMarkdownInputStyle<V: View>(
        _ identifier: String,
        @ViewBuilder transform: @escaping @MainActor (MarkdownInputConfiguration) -> V
    ) -> some View {
        transformEnvironment(\.markdownCustomInputStyles) { styles in
            let key = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
            styles[key] = { config in AnyView(transform(config)) }
        }
    }
}
