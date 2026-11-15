//
//  MarkdownConditionalView.swift
//  MarkdownUI
//
import SwiftUI

struct MarkdownConditionalView: View {
    let item: MarkdownConditional
    @Environment(\.markdownValueById) private var conditionState

    var body: some View {
        switch item.kind {
        case .ifElse(let expr):
            let isTrue = expr.evaluate(state: conditionState.wrappedValue)
            if isTrue {
                MarkdownBlockView(block: item.trueView)
                    .onAppear {
                        if let announcement = item.announcement, !announcement.isEmpty {
                            let resolved = announcement.resolvingInterpolations(state: conditionState.wrappedValue)
                            MarkdownAccessibilityAnnouncer.announce(resolved)
                        }
                    }
            } else if !item.falseView.isEmpty {
                MarkdownBlockView(block: item.falseView)
            }
        case .switchCase(let varName):
            SwitchCaseView(item: item, varName: varName, conditionState: conditionState)
        }
    }
}

private struct SwitchCaseView: View {
    let item: MarkdownConditional
    let varName: String
    let conditionState: Binding<[String: MarkdownVariable]>

    @Environment(\.markdownStatusChangeHandlers) private var statusHandlers
    @AccessibilityFocusState private var isBranchFocused: Bool
    @State private var previousVal: String? = nil

    private var currentVal: String? {
        conditionState.wrappedValue[varName]?.stringValue
    }

    private var activeBranch: MarkdownConditionalBranch? {
        if let currentVal = currentVal {
            if let match = item.branches.first(where: {
                $0.caseValue.trimmingCharacters(in: .whitespaces).lowercased() == currentVal.trimmingCharacters(in: .whitespaces).lowercased()
            }) {
                return match
            }
        }
        // Fallback: if no variable set yet, default to first branch (or nil for defaultBlocks)
        if currentVal == nil, let first = item.branches.first {
            return first
        }
        return nil
    }

    private var activeBlocks: [ParsedBlockType] {
        if let activeBranch {
            return activeBranch.blocks
        }
        return item.falseView // defaultBlocks stored in falseView
    }

    private var activeCaseIdentifier: String {
        activeBranch?.caseValue ?? (currentVal ?? "default")
    }

    var body: some View {
        MarkdownBlockView(block: activeBlocks)
            .accessibilityElement(children: .contain)
            .accessibilityFocused($isBranchFocused)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.25), value: activeCaseIdentifier)
            .onAppear {
                if previousVal == nil {
                    previousVal = activeCaseIdentifier
                }
            }
            .onChange(of: activeCaseIdentifier) { newIdentifier in
                handleStatusChange(newIdentifier: newIdentifier)
            }
            .task(id: activeCaseIdentifier) {
                if let activeBranch,
                   let delay = activeBranch.transitionDelay,
                   let target = activeBranch.transitionTarget {
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    if !Task.isCancelled {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            conditionState.wrappedValue[varName] = .string(target)
                        }
                    }
                }
            }
    }

    private func handleStatusChange(newIdentifier: String) {
        // 1. Move VoiceOver focus to the newly revealed branch
        isBranchFocused = true

        let old = previousVal
        previousVal = newIdentifier

        // 2. Announce declarative markdown `announce:` text if present
        if let announcement = activeBranch?.announcement, !announcement.isEmpty {
            let resolved = announcement.resolvingInterpolations(state: conditionState.wrappedValue)
            MarkdownAccessibilityAnnouncer.announce(resolved)
        }

        // 3. Announce from host status handler if registered
        if let handler = statusHandlers[varName] {
            if let customText = handler(old, newIdentifier, conditionState.wrappedValue) {
                MarkdownAccessibilityAnnouncer.announce(customText)
            }
        }
    }
}
