//
//  MarkdownGroupConfiguration.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/13/26.
//

import SwiftUI

/// Configuration model passed to host-application custom group style renderers.
@MainActor
public struct MarkdownGroupConfiguration {
    /// Identifier specified in the markdown header (e.g. `::: myChart`), or empty string if omitted.
    public let id: String
    /// The parsed style identifier (e.g. `app:lineChart`).
    public let style: MarkdownStyleIdentifier
    /// All dynamic key-value properties defined in the group header before `---`.
    public let attributes: [String: String]
    /// Pre-rendered child markdown blocks as a SwiftUI View.
    public let content: AnyView
    /// Structured inner body content providing ergonomic accessors for lines, key-values, tables, and JSON.
    public let body: MarkdownCustomBody

    public init(
        id: String,
        style: MarkdownStyleIdentifier,
        attributes: [String: String],
        content: AnyView,
        body: MarkdownCustomBody
    ) {
        self.id = id
        self.style = style
        self.attributes = attributes
        self.content = content
        self.body = body
    }
}

public typealias MarkdownCustomGroupStyleResolver = @MainActor (MarkdownGroupConfiguration) -> AnyView?

struct MarkdownCustomGroupStylesKey: EnvironmentKey {
    static let defaultValue: [String: MarkdownCustomGroupStyleResolver] = [:]
}

extension EnvironmentValues {
    public var markdownCustomGroupStyles: [String: MarkdownCustomGroupStyleResolver] {
        get { self[MarkdownCustomGroupStylesKey.self] }
        set { self[MarkdownCustomGroupStylesKey.self] = newValue }
    }
}

extension View {
    /// Registers a custom group style renderer for a namespaced or custom style identifier (e.g. `"app:lineChart"` or `"statCard"`).
    ///
    /// - Parameters:
    ///   - identifier: The style identifier matching the markdown `style: [namespace:]name` attribute.
    ///   - transform: A closure producing the custom SwiftUI view for this group block configuration.
    public func registerMarkdownGroupStyle<V: View>(
        _ identifier: String,
        @ViewBuilder transform: @escaping @MainActor (MarkdownGroupConfiguration) -> V
    ) -> some View {
        transformEnvironment(\.markdownCustomGroupStyles) { styles in
            let key = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
            styles[key] = { config in AnyView(transform(config)) }
        }
    }
}
