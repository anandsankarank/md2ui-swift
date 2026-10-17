//
//  MarkdownTelemetricEvent.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//

import SwiftUI

public enum MarkdownActionTrigger: Sendable, Equatable, Hashable {
    case submit(formId: String)
    case openURL(url: URL)
    case openPanel(panelId: String)
    case event(name: String)
}

// MARK: - Action
public enum MarkdownTelemetricEvent: Sendable, Equatable, Hashable {
    case footnoteClicked(id: String)
    case actionTriggered(action: MarkdownActionTrigger)
    case inputChanged(
        id: String,
        type: MarkdownInput.InputType,
        change: MarkdownInput.MarkdownInputChange,
    )
    case accordionToggled(id: String, itemId: String, isExpanded: Bool)
}

// MARK: - Telemetric Event Handler (Environment)

private struct MarkdownTelemetricEventHandlerKey: EnvironmentKey {
    static let defaultValue: (@MainActor (MarkdownTelemetricEvent) -> Void)? = nil
}

extension EnvironmentValues {

    /// Handler invoked for every user interaction that produces a `MarkdownTelemetricEvent`.
    public var markdownTelemetricEventHandler: (@MainActor (MarkdownTelemetricEvent) -> Void)? {
        get { self[MarkdownTelemetricEventHandlerKey.self] }
        set { self[MarkdownTelemetricEventHandlerKey.self] = newValue }
    }

}

extension View {
    /// Registers a handler that receives every `MarkdownTelemetricEvent` fired within the hierarchy.
    public func onMarkdownTelemetricEvent(
        _ handler: @escaping @MainActor (MarkdownTelemetricEvent) -> Void
    ) -> some View {
        environment(\.markdownTelemetricEventHandler, handler)
    }
}
