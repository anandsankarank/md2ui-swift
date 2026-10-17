//
//  MarkdownActionEvent.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/1/26.
//
import SwiftUI

public enum MarkdownActionEvent: Sendable, Equatable, Hashable {
    case submit(id: String, [String: MarkdownVariable])
    case event(name: String, [String: MarkdownVariable] = [:])

    /// The form input and state variables present in `MarkdownView` when this event occurred.
    public var values: [String: MarkdownVariable] {
        switch self {
        case .submit(_, let vals): return vals
        case .event(_, let vals): return vals
        }
    }
}

// MARK: - Simple handler (existing — backward compatible)

struct MarkdownActionEventHandlerKey: EnvironmentKey {
    static let defaultValue: (@MainActor (MarkdownActionEvent) async -> Bool)? = nil
}

extension EnvironmentValues {
    var markdownActionEventHandler: (@MainActor (MarkdownActionEvent) async -> Bool)? {
        get { self[MarkdownActionEventHandlerKey.self] }
        set { self[MarkdownActionEventHandlerKey.self] = newValue }
    }
}

extension View {
    public func onMarkdownActionEvent(
        _ handler: @escaping @MainActor (MarkdownActionEvent) async -> Bool
    ) -> some View {
        environment(\.markdownActionEventHandler, handler)
    }
}

// MARK: - setData-aware handler

/// An async callback the host app calls to write variables and data back into
/// `MarkdownView`'s live variable scope. Safe to call from any point during an
/// async event handler — before, during, or after a network call.
///
/// Supports strings, numbers, booleans, arrays, and nested JSON objects (which get flattened
/// to dot-notation keys like `receipt.id`).
///
/// Each call is dispatched on `@MainActor` and triggers an animated state update,
/// so `||| switch` and `{{interpolation}}` blocks react instantly.
public typealias MarkdownSetData = @MainActor (String, MarkdownInputData) async -> Void

/// Backward-compatible typealias for `MarkdownSetData`.
public typealias MarkdownSetState = MarkdownSetData

struct MarkdownActionEventHandlerWithStateKey: EnvironmentKey {
    static let defaultValue: (@MainActor (MarkdownActionEvent, @escaping MarkdownSetData) async -> Bool)? = nil
}

extension EnvironmentValues {
    var markdownActionEventHandlerWithState: (@MainActor (MarkdownActionEvent, @escaping MarkdownSetData) async -> Bool)? {
        get { self[MarkdownActionEventHandlerWithStateKey.self] }
        set { self[MarkdownActionEventHandlerWithStateKey.self] = newValue }
    }
}

extension View {
    /// Handles markdown `event:` and `submit:` actions, providing an async `setData`
    /// callback that writes variables and data back into `MarkdownView`'s live variable scope.
    ///
    /// The `setData` callback can be called any number of times — it is safe to call
    /// before, during, and after asynchronous work (e.g. network calls). Each call
    /// triggers an animated update of `||| switch` branches and `{{interpolation}}`
    /// tokens inside the document.
    ///
    /// ```swift
    /// MarkdownView(markdown: content, values: $orderData)
    ///     .onMarkdownActionEvent { event, setData in
    ///         guard case .event("placeQuickOrder", _) = event else { return false }
    ///         // Read form variables directly from the event:
    ///         let email = event.values["email"]?.stringValue ?? ""
    ///
    ///         await setData("orderState", "processing")
    ///         let receipt = await OrderService.place(email: email)
    ///         await setData("receipt", [
    ///             "id": receipt.id,
    ///             "total": receipt.formattedTotal
    ///         ])
    ///         await setData("orderState", "completed")
    ///         return true
    ///     }
    /// ```
    ///
    /// - Note: When both `onMarkdownActionEvent(_:)` (simple) and this overload are
    ///   attached, this overload takes priority for `event:` and `submit:` triggers.
    public func onMarkdownActionEvent(
        _ handler: @escaping @MainActor (MarkdownActionEvent, @escaping MarkdownSetData) async -> Bool
    ) -> some View {
        environment(\.markdownActionEventHandlerWithState, handler)
    }
}

