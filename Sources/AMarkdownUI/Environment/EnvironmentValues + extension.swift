//
//  EnvironmentValues + extension.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/4/26.
//

import SwiftUI

// MARK: - Input Environment Values
private struct MarkdownInputErrorKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

struct MarkdownInputErrorsKey: EnvironmentKey {
    static let defaultValue: Binding<[String: String]> = .constant([:])
}

private struct MarkdownValueKey: EnvironmentKey {
    static let defaultValue: Binding<MarkdownVariable>? = nil
}

private struct MarkdownInputLabelKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

private struct MarkdownSelectedKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct MarkdownIsLastElementInTheGroupKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct MarkdownVariableStateKey: EnvironmentKey {
    static let defaultValue: [String: MarkdownVariable] = [:]
}

private struct MarkdownValueByIdKey: EnvironmentKey {
    static let defaultValue: Binding<[String: MarkdownVariable]>? = nil
}
public extension EnvironmentValues {
    var markdownInputError: String? {
        get { self[MarkdownInputErrorKey.self] }
        set { self[MarkdownInputErrorKey.self] = newValue }
    }

    var markdownInputErrors: Binding<[String: String]> {
        get { self[MarkdownInputErrorsKey.self] }
        set { self[MarkdownInputErrorsKey.self] = newValue }
    }

    var markdownValue: Binding<MarkdownVariable>? {
        get { self[MarkdownValueKey.self] }
        set { self[MarkdownValueKey.self] = newValue }
    }

    var markdownInputLabel: String? {
        get { self[MarkdownInputLabelKey.self] }
        set { self[MarkdownInputLabelKey.self] = newValue }
    }

    @available(*, deprecated, renamed: "markdownInputLabel")
    var markdownInputLable: String? {
        get { self.markdownInputLabel }
        set { self.markdownInputLabel = newValue }
    }

    var markdownIsSelected: Bool {
        get { self[MarkdownSelectedKey.self] }
        set { self[MarkdownSelectedKey.self] = newValue }
    }

    var markdownIsLastElementInTheGroup: Bool {
        get { self[MarkdownIsLastElementInTheGroupKey.self] }
        set { self[MarkdownIsLastElementInTheGroupKey.self] = newValue }
    }

    var markdownValueById: Binding<[String: MarkdownVariable]> {
        get { self[MarkdownValueByIdKey.self] ?? .constant([:]) }
        set { self[MarkdownValueByIdKey.self] = newValue }
    }

    internal var markdownHostValuesBinding: Binding<[String: MarkdownVariable]>? {
        get { self[MarkdownValueByIdKey.self] }
        set { self[MarkdownValueByIdKey.self] = newValue }
    }

    var markdownVariableState: [String: MarkdownVariable] {
        get { self[MarkdownVariableStateKey.self] }
        set { self[MarkdownVariableStateKey.self] = newValue }
    }

    var markdownIsDarkBackground: Bool {
        get { self[MarkdownIsDarkBackgroundKey.self] }
        set { self[MarkdownIsDarkBackgroundKey.self] = newValue }
    }

    var markdownBackgroundLuminance: Double? {
        get { self[MarkdownBackgroundLuminanceKey.self] }
        set { self[MarkdownBackgroundLuminanceKey.self] = newValue }
    }

    internal var markdownPanelRegistry: MarkdownRegistry<MarkdownPanelData> {
        get { self[MarkdownPanelRegistryKey.self] }
        set { self[MarkdownPanelRegistryKey.self] = newValue }
    }
}

struct MarkdownPanelRegistryKey: EnvironmentKey {
    static let defaultValue: MarkdownRegistry<MarkdownPanelData> = MarkdownRegistry()
}

// MARK: - Dynamic Live Content

public struct MarkdownLiveContentEntry: @unchecked Sendable {
    public let build: @MainActor () -> AnyView?

    public init(build: @escaping @MainActor () -> AnyView?) {
        self.build = build
    }
}

public struct MarkdownLiveContentRegistryKey: EnvironmentKey {
    public static let defaultValue: [String: MarkdownLiveContentEntry] = [:]
}

extension EnvironmentValues {
    public var markdownLiveContentRegistry: [String: MarkdownLiveContentEntry] {
        get { self[MarkdownLiveContentRegistryKey.self] }
        set { self[MarkdownLiveContentRegistryKey.self] = newValue }
    }
}

// MARK: - Optional View Unwrapping Helper

/// Internal protocol adopted by `Optional<V: View>` that enables runtime detection
/// of Optional-wrapped Views without knowing the concrete wrapped type at the call site.
///
/// This is necessary because `@ViewBuilder`'s `buildOptional` produces
/// `Optional<Content>` as the concrete `Content` type when a single `if` without
/// `else` is used. The outer `content()` call then returns
/// `Optional<Optional<Content>>`, and a naïve `if let` binds the inner Optional
/// (non-nil as a value) and wraps it in `AnyView` — silently rendering `EmptyView`.
@MainActor
protocol _OptionalViewProtocol {
    /// Returns `AnyView` if the Optional holds a concrete view, or `nil` otherwise.
    func _erasedView() -> AnyView?
}

extension Optional: _OptionalViewProtocol where Wrapped: View {
    @MainActor
    func _erasedView() -> AnyView? {
        switch self {
        case .none:
            return nil
        case .some(let view):
            // If Wrapped is itself Optional<View>, recurse one level deeper.
            if let nested = view as? any _OptionalViewProtocol {
                return nested._erasedView()
            }
            return AnyView(view)
        }
    }
}

/// Recursively unwraps any `Optional<View>` layers and returns the innermost concrete
/// `AnyView`, or `nil` if the chain resolves to `.none` at any level.
@MainActor
func _unwrapOptionalView<V: View>(_ value: V?) -> AnyView? {
    guard let value else { return nil }
    if let optional = value as? any _OptionalViewProtocol {
        return optional._erasedView()
    }
    return AnyView(value)
}

extension View {

    /// Provides dynamic replacement content for a `MarkdownGroup` styled with `style: liveContent` matching `id`.
    ///
    /// When the closure returns a non-nil view, it replaces the live region. When the closure returns `nil`
    /// (i.e. `content()` resolves to `Optional.none`), the original markdown content renders unchanged.
    ///
    /// **Important — `@ViewBuilder` nil propagation:** Inside a `@ViewBuilder` closure, writing
    /// `nil as SomeView?` does **not** produce `Optional.none`. SwiftUI's `Optional<View>` conformance
    /// makes it render as `EmptyView`, so `content()` receives a non-nil `AnyView(EmptyView())` — which
    /// silently replaces the live region with an invisible view.
    ///
    /// The correct idiom for conditional replacement is a **single `if` without `else`** at the top level:
    ///
    /// ```swift
    /// MarkdownView(markdown: content)
    ///     .markdownLiveContent("orderContainer") {
    ///         if orderState != .prompt {   // no else → buildOptional returns nil for .prompt
    ///             renderLiveContent()
    ///         }
    ///     }
    /// ```
    ///
    /// In accordance with strict live content policy, groups not marked with `style: liveContent`
    /// will not be replaced even if an entry is registered for their id.
    public func markdownLiveContent<Content: View>(
        _ id: String,
        @ViewBuilder content: @escaping @MainActor () -> Content?
    ) -> some View {
        transformEnvironment(\.markdownLiveContentRegistry) { registry in
            registry[id] = MarkdownLiveContentEntry {
                // `Content` may itself be `Optional<SomeView>` when the @ViewBuilder closure
                // uses a single `if` without `else` (buildOptional). In that case `content()`
                // returns `Optional<Optional<SomeView>>` and a plain `if let` would bind the
                // inner Optional — which is non-nil as a value but renders as EmptyView.
                // `_unwrapOptionalView` recursively peels Optional layers until it finds a
                // concrete View or a genuine nil, ensuring the original markdown renders for
                // the "no replacement" state.
                let result: Content? = content()
                return _unwrapOptionalView(result)
            }
        }
    }
}

// MARK: - Background Contrast Environment Values
public struct MarkdownIsDarkBackgroundKey: EnvironmentKey {
    public static let defaultValue: Bool = false
}

public struct MarkdownBackgroundLuminanceKey: EnvironmentKey {
    public static let defaultValue: Double? = nil
}

// MARK: - Two-Way Data Binding & Injection

public extension View {
    /// Binds a two-way dictionary of `MarkdownVariable` to `MarkdownView`.
    ///
    /// Changes in the host `@State` are immediately reflected in the rendered markdown,
    /// and user inputs or document actions write back directly to the host state in real time.
    ///
    /// ```swift
    /// @State private var mdData: [String: MarkdownVariable] = ["orderState": "ready"]
    ///
    /// MarkdownView(markdown: content)
    ///     .markdownValueById($mdData)
    /// ```
    func markdownValueById(_ binding: Binding<[String: MarkdownVariable]>) -> some View {
        environment(\.markdownValueById, binding)
    }

    /// Injects a static dictionary of `MarkdownVariable` into `MarkdownView`.
    func markdownValueById(_ values: [String: MarkdownVariable]) -> some View {
        environment(\.markdownValueById, .constant(values))
    }

    /// Registers an accessibility announcement callback for a state variable in `||| switch`.
    /// When the state changes, if the closure returns a non-nil string, it is automatically
    /// announced to VoiceOver / screen readers.
    ///
    /// ```swift
    /// MarkdownView(markdown: content)
    ///     .onMarkdownStatusChange("orderState") { oldState, newState, values in
    ///         switch newState {
    ///         case "processing": return "Order is being placed. Please wait."
    ///         case "completed":  return "Order confirmed. Total: \(values["receipt.total"]?.stringValue ?? "")."
    ///         default:           return nil
    ///         }
    ///     }
    /// ```
    func onMarkdownStatusChange(
        _ variable: String,
        handler: @escaping MarkdownStatusChangeHandler
    ) -> some View {
        transformEnvironment(\.markdownStatusChangeHandlers) { handlers in
            handlers[variable] = handler
        }
    }
}

// MARK: - Status Change Accessibility Hook

public typealias MarkdownStatusChangeHandler = @MainActor (_ oldState: String?, _ newState: String?, _ values: [String: MarkdownVariable]) -> String?

public struct MarkdownStatusChangeHandlersKey: EnvironmentKey {
    public static let defaultValue: [String: MarkdownStatusChangeHandler] = [:]
}

public struct MarkdownIsInsideTableViewKey: EnvironmentKey {
    public static let defaultValue: Bool = false
}

// MARK: - Pairwise Block Spacing

/// The spacing classification of the immediately preceding sibling block, or `nil` for the
/// first block in a sequence. Published by `MarkdownBlockView` for each block to read.
public struct MarkdownPreviousBlockKindKey: EnvironmentKey {
    public static let defaultValue: MarkdownSpacingBlockKey? = nil
}

/// The active pairwise spacing table, or `nil` when the host hasn't configured one (the
/// default) — in which case no block adds any extra top padding.
public struct MarkdownBlockSpacingRulesKey: EnvironmentKey {
    public static let defaultValue: MarkdownBlockSpacingRules? = nil
}

public extension EnvironmentValues {
    var markdownPreviousBlockKind: MarkdownSpacingBlockKey? {
        get { self[MarkdownPreviousBlockKindKey.self] }
        set { self[MarkdownPreviousBlockKindKey.self] = newValue }
    }

    var markdownBlockSpacingRules: MarkdownBlockSpacingRules? {
        get { self[MarkdownBlockSpacingRulesKey.self] }
        set { self[MarkdownBlockSpacingRulesKey.self] = newValue }
    }
}

public extension View {
    /// Configures an explicit pairwise spacing table so adjacent blocks of specific kinds
    /// (e.g. a header followed by a paragraph) get extra top padding beyond the container's
    /// default spacing. Unmatched pairs are unaffected — an unconfigured document (the
    /// default) renders exactly as it did before this modifier existed.
    ///
    /// ```swift
    /// MarkdownView(markdown: content)
    ///     .markdownBlockSpacingRules(
    ///         MarkdownBlockSpacingRules()
    ///             .rule(.kind(.paragraph), .kind(.paragraph), 16)
    ///             .rule(.kind(.paragraph), .kind(.unorderedList), 8)
    ///             .rule(.anyHeader, .kind(.paragraph), 16)
    ///             .rule(.anyHeader, .anyHeader, 8)
    ///     )
    /// ```
    func markdownBlockSpacingRules(_ rules: MarkdownBlockSpacingRules) -> some View {
        environment(\.markdownBlockSpacingRules, rules)
    }
}

public struct MarkdownTableViewHasIconsKey: EnvironmentKey {
    public static let defaultValue: Bool = false
}

public struct MarkdownTableMinSingleLineCharsKey: EnvironmentKey {
    public static let defaultValue: CGFloat = 10.0
}

public struct MarkdownTableCellPaddingKey: EnvironmentKey {
    public static let defaultValue: CGFloat? = nil
}

public extension EnvironmentValues {
    var markdownTableMinSingleLineChars: CGFloat {
        get { self[MarkdownTableMinSingleLineCharsKey.self] }
        set { self[MarkdownTableMinSingleLineCharsKey.self] = newValue }
    }

    var markdownTableCellPadding: CGFloat? {
        get { self[MarkdownTableCellPaddingKey.self] }
        set { self[MarkdownTableCellPaddingKey.self] = newValue }
    }

    var markdownStatusChangeHandlers: [String: MarkdownStatusChangeHandler] {
        get { self[MarkdownStatusChangeHandlersKey.self] }
        set { self[MarkdownStatusChangeHandlersKey.self] = newValue }
    }

    var markdownIsInsideTableView: Bool {
        get { self[MarkdownIsInsideTableViewKey.self] }
        set { self[MarkdownIsInsideTableViewKey.self] = newValue }
    }

    var markdownTableViewHasIcons: Bool {
        get { self[MarkdownTableViewHasIconsKey.self] }
        set { self[MarkdownTableViewHasIconsKey.self] = newValue }
    }

    var markdownSearchOptionsProviders: [String: MarkdownSearchOptionsProvider] {
        get { self[MarkdownSearchOptionsProvidersKey.self] }
        set { self[MarkdownSearchOptionsProvidersKey.self] = newValue }
    }

    var markdownSearchablePickerConfiguration: MarkdownSearchablePickerConfiguration {
        get { self[MarkdownSearchablePickerConfigurationKey.self] }
        set { self[MarkdownSearchablePickerConfigurationKey.self] = newValue }
    }
}

// MARK: - Searchable Picker Host Integration

public typealias MarkdownSearchOptionsProvider = @Sendable (String) async throws -> [MarkdownPickerOption]

public struct MarkdownSearchOptionsProvidersKey: EnvironmentKey {
    public static let defaultValue: [String: MarkdownSearchOptionsProvider] = [:]
}

public struct MarkdownSearchablePickerConfiguration: Equatable, Sendable {
    public var debounceDuration: Duration
    public var minimumQueryLength: Int

    public init(
        debounceDuration: Duration = .milliseconds(300),
        minimumQueryLength: Int = 1
    ) {
        self.debounceDuration = debounceDuration
        self.minimumQueryLength = minimumQueryLength
    }
}

public struct MarkdownSearchablePickerConfigurationKey: EnvironmentKey {
    public static let defaultValue: MarkdownSearchablePickerConfiguration = MarkdownSearchablePickerConfiguration()
}

public extension View {
    /// Registers an asynchronous search options provider for host-delegated searchable picker resolution.
    func onMarkdownSearchOptions(
        _ key: String,
        handler: @escaping MarkdownSearchOptionsProvider
    ) -> some View {
        transformEnvironment(\.markdownSearchOptionsProviders) { providers in
            providers[key] = handler
        }
    }

    /// Configures debouncing and minimum query length for searchable pickers.
    func markdownSearchablePickerConfiguration(
        debounceDuration: Duration = .milliseconds(300),
        minimumQueryLength: Int = 1
    ) -> some View {
        environment(
            \.markdownSearchablePickerConfiguration,
            MarkdownSearchablePickerConfiguration(
                debounceDuration: debounceDuration,
                minimumQueryLength: minimumQueryLength
            )
        )
    }
}




// MARK: - Adaptive Dynamic Type Layout

/// Controls whether `.row`/`.grid`/`.auto` group layouts adapt their column count and
/// wrapping behavior to the current Dynamic Type size. Defaults to `true`. Set to `false`
/// to opt out and render every type size with the original fixed geometry.
public struct MarkdownAdaptiveDynamicTypeLayoutKey: EnvironmentKey {
    public static let defaultValue: Bool = true
}

public extension EnvironmentValues {
    var markdownAdaptiveDynamicTypeLayout: Bool {
        get { self[MarkdownAdaptiveDynamicTypeLayoutKey.self] }
        set { self[MarkdownAdaptiveDynamicTypeLayoutKey.self] = newValue }
    }
}

public extension View {
    /// Enables or disables Dynamic Type-aware adaptation of `.row`/`.grid`/`.auto` group
    /// layouts (column count scaling, grid-to-list collapse at large accessibility sizes,
    /// row-to-stack reflow, and minimum per-item width in flex rows). Defaults to `true`.
    func markdownAdaptiveDynamicTypeLayout(_ enabled: Bool = true) -> some View {
        environment(\.markdownAdaptiveDynamicTypeLayout, enabled)
    }

    /// Configures the minimum single-line character count threshold required for a table column
    /// to qualify for horizontal layout without wrapping (defaults to 10 characters).
    func markdownTableMinSingleLineChars(_ count: CGFloat) -> some View {
        environment(\.markdownTableMinSingleLineChars, count)
    }

    /// Configures horizontal cell padding for table cells (defaults to 8pt on mobile, 12pt on desktop).
    func markdownTableCellPadding(_ padding: CGFloat) -> some View {
        environment(\.markdownTableCellPadding, padding)
    }
}
