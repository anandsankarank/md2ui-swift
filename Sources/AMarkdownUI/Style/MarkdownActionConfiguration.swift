//
//  MarkdownActionConfiguration.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/13/26.
//

import SwiftUI

/// Configuration model passed to host-application custom action / button style renderers.
@MainActor
public struct MarkdownActionConfiguration {
    /// Unique action identifier specified in the markdown header (e.g. `!!! submitBtn`).
    public let id: String
    /// The parsed style identifier (e.g. `app:pillWithIcon`).
    public let style: MarkdownStyleIdentifier
    /// All dynamic key-value properties defined in the action header before `---`.
    public let attributes: [String: String]
    /// Raw trigger definition strings attached to this action (e.g. `["submit: formId"]`).
    public let triggers: [String]
    /// Whether `full: true` was requested on the action.
    public let isFullWidth: Bool
    /// The rendered button label content declared between `---` and `!!!`.
    public let label: AnyView
    /// Structured inner body content declared between `---` and `!!!`.
    public let body: MarkdownCustomBody
    /// Closure executing all bound triggers in document order.
    public let perform: () -> Void

    public init(
        id: String,
        style: MarkdownStyleIdentifier,
        attributes: [String: String],
        triggers: [String],
        isFullWidth: Bool,
        label: AnyView,
        body: MarkdownCustomBody = MarkdownCustomBody(""),
        perform: @escaping () -> Void
    ) {
        self.id = id
        self.style = style
        self.attributes = attributes
        self.triggers = triggers
        self.isFullWidth = isFullWidth
        self.label = label
        self.body = body
        self.perform = perform
    }
}

public typealias MarkdownCustomActionStyleResolver = @MainActor (MarkdownActionConfiguration) -> AnyView?

struct MarkdownCustomActionStylesKey: EnvironmentKey {
    static let defaultValue: [String: MarkdownCustomActionStyleResolver] = [:]
}

extension EnvironmentValues {
    public var markdownCustomActionStyles: [String: MarkdownCustomActionStyleResolver] {
        get { self[MarkdownCustomActionStylesKey.self] }
        set { self[MarkdownCustomActionStylesKey.self] = newValue }
    }
}

extension View {
    /// Registers a custom action / button style renderer for a namespaced or custom style identifier (e.g. `"app:pillWithIcon"`).
    ///
    /// - Parameters:
    ///   - identifier: The style identifier matching the markdown `style: [namespace:]name` attribute.
    ///   - transform: A closure producing the custom SwiftUI view for this action configuration.
    public func registerMarkdownActionStyle<V: View>(
        _ identifier: String,
        @ViewBuilder transform: @escaping @MainActor (MarkdownActionConfiguration) -> V
    ) -> some View {
        transformEnvironment(\.markdownCustomActionStyles) { styles in
            let key = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
            styles[key] = { config in AnyView(transform(config)) }
        }
    }
}
