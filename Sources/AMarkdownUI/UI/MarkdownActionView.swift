//
//  MarkdownActionView.swift
//  MarkdownUI
//
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Environment Keys

struct MarkdownActionKey: EnvironmentKey {
    static let defaultValue: (@MainActor (MarkdownAction.ActionTrigger) async -> Bool)? = nil
}

// Each card instance gets a stable UUID so duplicate action URLs don't cause
// multiple cards to reclaim focus simultaneously.
struct MarkdownFocusRestore: Equatable {
    var count: Int = 0
    var target: UUID? = nil
}

private struct MarkdownFocusRestoreKey: EnvironmentKey {
    static let defaultValue = MarkdownFocusRestore()
}

// MarkdownView injects this callback; MarkdownActionView calls it with its UUID on tap.
private struct MarkdownBlockActivationKey: EnvironmentKey {
    static let defaultValue: (@MainActor (UUID) -> Void)? = nil
}

extension EnvironmentValues {

    var markdownAction: (@MainActor (MarkdownAction.ActionTrigger) async -> Bool)? {
        get { self[MarkdownActionKey.self] }
        set { self[MarkdownActionKey.self] = newValue }
    }

    var markdownFocusRestore: MarkdownFocusRestore {
        get { self[MarkdownFocusRestoreKey.self] }
        set { self[MarkdownFocusRestoreKey.self] = newValue }
    }
    var markdownBlockActivation: (@MainActor (UUID) -> Void)? {
        get { self[MarkdownBlockActivationKey.self] }
        set { self[MarkdownBlockActivationKey.self] = newValue }
    }
}

// MARK: - Action View (buttons only — inputs use MarkdownInputView)
struct MarkdownActionView<Label: View>: View {
    let action: MarkdownAction
    // Links extracted from the card's block content. Registered as VoiceOver custom
    // actions because .accessibilityElement(children: .combine) suppresses all child
    // link spans, making them unreachable without the Actions rotor entries.
    let links: [(label: String, url: URL)]
    let label: () -> Label
    @Environment(\.markdownAction) private var markdownAction
    @Environment(\.markdownBlockActivation) private var blockActivation
    @Environment(\.markdownFocusRestore) private var focusRestore
    @Environment(\.openURL) private var openURL
    @Environment(\.markdownCustomActionStyles) private var customActionStyles
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownFillContainerWidth) private var fillContainerWidth
    @Environment(\.markdownValueById) private var values
    #if os(iOS) || os(tvOS) || os(visionOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @AccessibilityFocusState private var isFocused: Bool

    private var isEffectivelyDisabled: Bool {
        if action.style == .processing && action.triggers.isEmpty { return true }
        return action.isEffectivelyDisabled(state: values.wrappedValue)
    }

    private var shouldFillWidth: Bool {
        if action.full { return true }
        if layoutContext == .horizontal || layoutContext == .flex {
            return false
        }
        if layoutContext == .grid || layoutContext == .auto {
            return true
        }
        if action.style == .ghost || action.style == .plain {
            return false
        }
        if fillContainerWidth {
            return true
        }
        #if os(iOS) || os(tvOS) || os(visionOS)
        return horizontalSizeClass == .compact
        #else
        return false
        #endif
    }

    @ViewBuilder
    var body: some View {
        if let customView = resolveCustomAction() {
            customView
                .disabled(isEffectivelyDisabled)
                .opacity(isEffectivelyDisabled ? 0.45 : 1.0)
                .accessibilityElement(children: .combine)
                .accessibilityFocused($isFocused)
                .modifier(LinkActionsModifier(links: links, openURL: openURL))
                .onChange(of: focusRestore) { restore in
                    handleFocusRestore(restore)
                }
                .layoutPriority(layoutContext == .horizontal ? 1 : 0)
        } else {
            Button(
                action: {
                    guard !isEffectivelyDisabled else { return }
                    handleButtonTap()
                },
                label: {
                    if action.style == .chevron, action.referencedPanelId == nil {
                        MarkdownActionCellContentView(cell: action.cellModel)
                    } else {
                        label()
                            .multilineTextAlignment(action.resolvedAlignment)
                            .contentShape(Rectangle())
                    }
                }
            )
            .disabled(isEffectivelyDisabled)
            .opacity(isEffectivelyDisabled ? 0.45 : 1.0)
            .accessibilityElement(children: .combine)
            .accessibilityFocused($isFocused)
            // Register each embedded link as a custom action so VoiceOver users can
            // activate them individually through the Actions rotor.
            .modifier(LinkActionsModifier(links: links, openURL: openURL))
            .onChange(of: focusRestore) { restore in
                handleFocusRestore(restore)
            }
            .layoutPriority(layoutContext == .horizontal ? 1 : 0)
        }
    }

    private func resolveCustomAction() -> AnyView? {
        guard case .custom(let name, let attrs) = action.style else {
            return nil
        }
        let styleId = MarkdownStyleIdentifier(name)
        guard let resolver = customActionStyles[styleId.rawValue] ?? customActionStyles[styleId.name] else {
            return nil
        }

        let triggers = action.triggers.map { trigger -> String in
            switch trigger {
            case .submit(let formId, let variables):
                return variables.isEmpty ? "submit:\(formId)" : "submit:\(formId),variables:\(variables.joined(separator: ","))"
            case .openURL(let url):
                return "open-url:\(url.absoluteString)"
            case .openURLTemplate(let template):
                return "open-url:\(template)"
            case .openPanel(let panelId):
                return "open-panel:\(panelId)"
            case .event(let name):
                return "event:\(name)"
            case .setState(let key, let value):
                return "set:\(key)=\(value)"
            case .toggleState(let key):
                return "toggle:\(key)"
            case .clearState(let key):
                return "clear:\(key)"
            case .insertItem(let arrayKey, let payload):
                return "insert:\(arrayKey)=\(payload)"
            case .removeItem(let arrayKey, let match):
                return "remove:\(arrayKey)[\(match)]"
            }
        }
        let config = MarkdownActionConfiguration(
            id: action.id,
            style: styleId,
            attributes: attrs.isEmpty ? action.attributes : attrs,
            triggers: triggers,
            isFullWidth: shouldFillWidth,
            label: AnyView(label()),
            body: action.body,
            perform: { performAction() }
        )

        return resolver(config)
    }

    func handleButtonTap() {
        performAction()
    }

    func handleFocusRestore(_ restore: MarkdownFocusRestore) {
        if restore.target == action.uuid {
            isFocused = true
        }
    }

    func performAction(handler: ((@MainActor (MarkdownAction.ActionTrigger) async -> Bool))? = nil) {
        if let announcement = action.attributes["announce"] ?? action.attributes["accessibility"], !announcement.isEmpty {
            let resolved = announcement.resolvingInterpolations(state: values.wrappedValue)
            MarkdownAccessibilityAnnouncer.announce(resolved)
        }
        let actionClosure = handler ?? markdownAction
        guard let actionClosure else { return }
        blockActivation?(action.uuid)
        Task {
            for trigger in action.triggers {
                let result = await actionClosure(trigger)
                if !result { break }
            }
        }
    }
}

// MARK: - TableView Cell Content View

struct MarkdownActionCellContentView: View {
    let cell: MarkdownActionCellModel

    var body: some View {
        HStack(spacing: 12) {
            if let icon = cell.icon, !icon.isEmpty {
                MarkdownActionIconView(icon: icon)
                    .frame(width: 28, height: 28, alignment: .center)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(LocalizedStringKey(cell.title))
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if let subtitle = cell.subtitle, !subtitle.isEmpty {
                    Text(LocalizedStringKey(subtitle))
                        .font(.system(size: 13))
                        .foregroundStyle(Color.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
        }
    }
}

struct MarkdownActionIconView: View {
    let icon: String

    var body: some View {
        if icon.contains(where: { $0.isEmoji }) {
            Text(icon)
                .font(.system(size: 20))
        } else {
            #if canImport(UIKit)
            if UIImage(systemName: icon) != nil {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
            } else {
                Text(icon)
                    .font(.system(size: 16, weight: .medium))
            }
            #elseif canImport(AppKit)
            if NSImage(systemSymbolName: icon, accessibilityDescription: nil) != nil {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
            } else {
                Text(icon)
                    .font(.system(size: 16, weight: .medium))
            }
            #else
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
            #endif
        }
    }
}
