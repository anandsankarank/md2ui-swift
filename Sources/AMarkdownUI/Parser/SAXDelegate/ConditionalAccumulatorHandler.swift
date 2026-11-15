//
//  ConditionalAccumulatorHandler.swift
//  MarkdownUI
//

final class ConditionalAccumulatorHandler: MarkdownAccumulatorHandler {
    private struct PendingItem {
        let id: String
        let exprString: String
        var trueBlocks: [ParsedBlockType] = []
        var branches: [MarkdownConditionalBranch] = []
        var defaultBlocks: [ParsedBlockType] = []
        var currentCaseValue: String?
        var currentCaseDelay: Double?
        var currentCaseTarget: String?
        var currentCaseAnnouncement: String?
        var announcement: String? = nil
    }

    private var pendingItems: [PendingItem] = []
    private var completedItems: [MarkdownConditional] = []

    func canHandle(_ tag: MarkdownTag) -> Bool {
        switch tag {
        case .conditional, .conditionalTrue, .conditionalFalse, .conditionalCase, .conditionalDefault:
            return true
        default:
            return false
        }
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .conditional(let id, let exprString, let announcement):
            pendingItems.append(PendingItem(id: id, exprString: exprString, announcement: announcement))
        case .conditionalTrue, .conditionalFalse:
            context.blockStack.append([])
        case .conditionalCase(let value, let delay, let target, let announcement):
            if !pendingItems.isEmpty {
                pendingItems[pendingItems.count - 1].currentCaseValue = value
                pendingItems[pendingItems.count - 1].currentCaseDelay = delay
                pendingItems[pendingItems.count - 1].currentCaseTarget = target
                pendingItems[pendingItems.count - 1].currentCaseAnnouncement = announcement
            }
            context.blockStack.append([])
        case .conditionalDefault:
            context.blockStack.append([])
        default:
            break
        }
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        switch tag {
        case .conditionalTrue:
            let blocks = context.blockStack.count > 1 ? context.blockStack.removeLast() : []
            if !pendingItems.isEmpty {
                pendingItems[pendingItems.count - 1].trueBlocks = blocks
            }

        case .conditionalFalse(let id):
            let falseBlocks = context.blockStack.count > 1 ? context.blockStack.removeLast() : []
            guard !pendingItems.isEmpty else { return }
            let pending = pendingItems.removeLast()
            let item = MarkdownConditional(
                id: id,
                expr: MarkdownRuleExprParser.parse(pending.exprString) ?? .truthy(""),
                trueView: pending.trueBlocks,
                falseView: falseBlocks,
                announcement: pending.announcement
            )
            completedItems.append(item)

        case .conditionalCase(let value, let delay, let target, let announcement):
            let blocks = context.blockStack.count > 1 ? context.blockStack.removeLast() : []
            guard !pendingItems.isEmpty else { return }
            let index = pendingItems.count - 1
            let actualValue = value.isEmpty ? (pendingItems[index].currentCaseValue ?? "") : value
            let actualDelay = delay ?? pendingItems[index].currentCaseDelay
            let actualTarget = target ?? pendingItems[index].currentCaseTarget
            let actualAnnounce = announcement ?? pendingItems[index].currentCaseAnnouncement
            let branch = MarkdownConditionalBranch(
                caseValue: actualValue,
                transitionDelay: actualDelay,
                transitionTarget: actualTarget,
                announcement: actualAnnounce,
                blocks: blocks
            )
            pendingItems[index].branches.append(branch)

        case .conditionalDefault:
            let blocks = context.blockStack.count > 1 ? context.blockStack.removeLast() : []
            if !pendingItems.isEmpty {
                pendingItems[pendingItems.count - 1].defaultBlocks = blocks
            }

        case .conditional(let id, let exprString, _):
            if exprString.lowercased().hasPrefix("switch ") {
                let varName = String(exprString.dropFirst(7)).trimmingCharacters(in: .whitespaces)
                let pending = pendingItems.isEmpty ? nil : pendingItems.removeLast()
                let branches = pending?.branches ?? []
                let defaultBlocks = pending?.defaultBlocks ?? []
                let item = MarkdownConditional(
                    id: id,
                    variable: varName,
                    branches: branches,
                    defaultBlocks: defaultBlocks
                )
                context.pushBlock(.conditional(item: item))
            } else {
                let item: MarkdownConditional
                if !completedItems.isEmpty {
                    item = completedItems.removeLast()
                } else if !pendingItems.isEmpty {
                    let pending = pendingItems.removeLast()
                    let rawExpr = !pending.exprString.isEmpty ? pending.exprString : exprString
                    let parsedExpr = MarkdownRuleExprParser.parse(rawExpr) ?? .truthy("")
                    var trueBlocks = pending.trueBlocks
                    var falseBlocks: [ParsedBlockType] = []
                    if let firstGroup = trueBlocks.first,
                       case .group(let grp, let children) = firstGroup,
                       grp.attributes["skeleton-fallback"] == "true" {
                        var liveAttrs = grp.attributes
                        liveAttrs.removeValue(forKey: "skeleton-fallback")
                        let cleanLiveGroup = MarkdownGroup(
                            style: grp.style,
                            bgImage: grp.bgImage,
                            id: grp.id,
                            attributes: liveAttrs,
                            rawBody: grp.rawBody,
                            styleIdentifier: grp.styleIdentifier
                        )
                        trueBlocks[0] = .group(type: cleanLiveGroup, blocks: children)

                        var skeletonAttrs = liveAttrs
                        skeletonAttrs["layout"] = "skeleton"
                        let skeletonGroup = MarkdownGroup(
                            style: grp.style,
                            bgImage: grp.bgImage,
                            id: grp.id,
                            attributes: skeletonAttrs,
                            rawBody: grp.rawBody,
                            styleIdentifier: grp.styleIdentifier
                        )
                        falseBlocks = [.group(type: skeletonGroup, blocks: children)]
                    }
                    item = MarkdownConditional(
                        id: id,
                        expr: parsedExpr,
                        trueView: trueBlocks,
                        falseView: falseBlocks
                    )
                } else {
                    item = MarkdownConditional(id: id, expr: .truthy(""), trueView: [], falseView: [])
                }
                context.pushBlock(.conditional(item: item))
            }

        default:
            break
        }
    }
}
