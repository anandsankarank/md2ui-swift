//
//  LoopHandler.swift
//  MarkdownUI
//

// Handles ~~~ dataKey ... ~~~ and ~~~ dataKey as alias ... ~~~ loop fences.
// Expands a template once per record in the named @@@dataKey or @dataKey array.
//
//   ~~~ albums as album
//   ::: album-{{$loop.index}}
//   style: card
//   bg-image: {{album.image}}
//   ---
//   ### {{album.title}}
//   {{album.description}}
//   :::
//   ~~~
//
// Without an alias, record fields are exposed at root scope (backward compat):
//   ~~~ albums
//   ### {{title}}
//   ~~~
//
// Loops may nest: an inner `~~~ key as alias ~~~` inside an outer loop's body resolves `key`
// against the outer item's own fields first (e.g. `~~~ question.options as option` reads the
// `options` array declared on each `question` record), falling back to a top-level `@key([...])`
// array if no such field exists at the current nesting level. The inner body sees both its own
// alias and every enclosing loop's alias simultaneously.
//
// $loop metadata namespace (canonical) — always reflects the INNERMOST active loop:
//   {{$loop.index}}   — 0-based position of the current record
//   {{$loop.index1}}  — 1-based position
//   {{$loop.count}}   — total number of records in the dataset
//   {{$loop.isFirst}} — true for the first record
//   {{$loop.isLast}}  — true for the last record
//   {{$loop.isEven}}  — true when index is even (0, 2, 4…)
//   {{$loop.isOdd}}   — true when index is odd (1, 3, 5…)
//
// Outer-scope access:
//   {{@key}}          — outer @key(value) variable, bypasses record fields
//   {{root.key}}      — alias for @key (root namespace accessor)
//
// Conditionals referencing only $loop.* fields are evaluated at expansion time
// and produce no runtime conditional node. All other conditionals (field
// comparisons) are token-substituted and forwarded as normal. A loop-scoped
// conditional's body may itself contain a nested loop.
final class LoopHandler: MarkdownLineHandler, MarkdownResettableHandler, MarkdownFinalizableHandler {
    unowned let parser: any MarkdownParserContext

    // Collection state for the OUTERMOST loop fence currently being gathered. Lines are
    // collected as raw text (streaming, one at a time) until the matching closing `~~~` is
    // found — `nestDepth` tracks how many nested `~~~ key [as alias]` openers have been seen
    // so a bare `~~~` that actually closes an INNER loop doesn't end collection early.
    private var activeDataKey: String? = nil
    private var activeAlias: String? = nil
    private var templateLines: [String] = []
    private var nestDepth = 0
    private var isExpanding = false

    // Reserved field names that are expansion-time only (loop metadata).
    private static let loopBuiltins: Set<String> = [
        "$loop.index", "$loop.index1", "$loop.count",
        "$loop.isFirst", "$loop.isLast", "$loop.isEven", "$loop.isOdd"
    ]

    // A parsed template: a flat line, or a nested loop fence with its own recursively parsed body.
    private indirect enum TemplateNode {
        case line(String)
        case loop(key: String, alias: String?, body: [TemplateNode])
    }

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() {
        activeDataKey = nil; activeAlias = nil
        templateLines = []; nestDepth = 0; isExpanding = false
    }

    func finalize() {
        guard activeDataKey != nil else { return }
        expandLoop()
        activeDataKey = nil; activeAlias = nil; templateLines = []; nestDepth = 0
    }

    func handle(line: String, trimmed: String) -> Bool {
        guard !isExpanding else { return false }

        if activeDataKey != nil {
            if trimmed.hasPrefix("~~~") {
                if trimmed == "~~~" {
                    if nestDepth > 0 {
                        nestDepth -= 1
                        templateLines.append(line)
                        return true
                    }
                    expandLoop()
                    activeDataKey = nil; activeAlias = nil; templateLines = []; nestDepth = 0
                    return true
                } else if trimmed.count > 3 {
                    let rest = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    if !rest.isEmpty {
                        nestDepth += 1
                    }
                    templateLines.append(line)
                    return true
                }
            }
            templateLines.append(line)
            return true
        }

        guard trimmed.hasPrefix("~~~"), trimmed.count > 3 else { return false }
        let rest = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        guard !rest.isEmpty else { return false }

        // Parse optional alias: "dataKey as alias"
        let aliasParts = rest.components(separatedBy: " as ")
        let key = aliasParts[0].trimmingCharacters(in: .whitespaces)
        let alias = aliasParts.count > 1 ? aliasParts[1].trimmingCharacters(in: .whitespaces) : nil
        guard !key.isEmpty else { return false }

        parser.closeImplicitBlocks()
        activeDataKey = key; activeAlias = alias; templateLines = []; nestDepth = 0
        return true
    }

    // MARK: - Expansion

    private func expandLoop() {
        guard let dataKey = activeDataKey else { return }
        let records = parser.parsedRecords[dataKey] ?? []
        isExpanding = true
        defer { isExpanding = false }

        let nodes = Self.parseTemplate(templateLines)
        let count = records.count
        let base = outerScopeState()
        for (index, record) in records.enumerated() {
            let itemState = buildItemState(baseState: base, record: record, alias: activeAlias, index: index, count: count)
            expandNodes(nodes, state: itemState)
            parser.closeImplicitBlocks()
        }
    }

    // Outer-scope @key(value) variables, also accessible as {{@key}} or {{root.key}}. This is
    // the base every loop level (outermost and nested) starts from before layering its own
    // aliased record fields and $loop.* metadata on top.
    private func outerScopeState() -> [String: MarkdownVariable] {
        var state: [String: MarkdownVariable] = [:]
        for (k, v) in parser.parsedVariables {
            state[k] = v
            state["@\(k)"] = v
            state["root.\(k)"] = v
        }
        return state
    }

    // Layers one record's aliased fields and this level's $loop.* metadata on top of
    // `baseState` (the enclosing scope — either the outer-scope variables for a top-level loop,
    // or the immediately enclosing loop's full item state for a nested loop). $loop.* always
    // reflects the innermost loop, overwriting whatever the enclosing level set.
    private func buildItemState(
        baseState: [String: MarkdownVariable],
        record: [String: MarkdownVariable],
        alias: String?,
        index: Int,
        count: Int
    ) -> [String: MarkdownVariable] {
        var state = baseState

        if let alias {
            for (k, v) in record {
                if k.isEmpty {
                    state[alias] = v
                } else {
                    state["\(alias).\(k)"] = v
                }
            }
        } else {
            for (k, v) in record {
                if !k.isEmpty {
                    state[k] = v
                }
            }
        }

        let isFirst = index == 0, isLast = index == count - 1
        state["$loop.index"]   = .number(Double(index))
        state["$loop.index1"]  = .number(Double(index + 1))
        state["$loop.count"]   = .number(Double(count))
        state["$loop.isFirst"] = .bool(isFirst)
        state["$loop.isLast"]  = .bool(isLast)
        state["$loop.isEven"]  = .bool(index % 2 == 0)
        state["$loop.isOdd"]   = .bool(index % 2 != 0)

        return state
    }

    // Resolves the records for a (possibly nested) loop key: a field on the current state
    // (e.g. "question.options", an array-valued field bound by an enclosing loop's alias)
    // takes priority, falling back to a top-level @key([...]) array so a nested loop can also
    // reference an entirely separate top-level dataset.
    private func resolveRecords(forKey key: String, state: [String: MarkdownVariable]) -> [[String: MarkdownVariable]] {
        if let value = state[key] {
            return value.asLoopRecords()
        }
        return parser.parsedRecords[key] ?? []
    }

    // Recursively expands a parsed template tree. `state` carries everything visible at this
    // nesting level: outer-scope @-variables, every enclosing loop's aliased fields, and the
    // current (innermost) $loop.* metadata. ||| blocks whose expressions reference ONLY $loop.*
    // built-ins are evaluated here at expansion time — their body (which may itself contain a
    // nested loop) is only expanded when the condition holds. All other ||| blocks are
    // token-substituted and forwarded as runtime conditional lines, unchanged.
    private func expandNodes(_ nodes: [TemplateNode], state: [String: MarkdownVariable]) {
        var i = 0
        while i < nodes.count {
            switch nodes[i] {
            case .line(let line):
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("|||"), trimmed.count > 3 {
                    let exprStr = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    if isLoopScopedExpression(exprStr) {
                        let include = MarkdownRuleExprParser.parse(exprStr)?.evaluate(state: state) ?? false
                        // Collect the true-branch and (optional) else: false-branch separately,
                        // mirroring ConditionalHandler's binary if/else — "else:" must occupy its
                        // own line and only splits the zone at this nesting level.
                        var trueBranch: [TemplateNode] = []
                        var falseBranch: [TemplateNode] = []
                        var inElseBranch = false
                        i += 1
                        while i < nodes.count {
                            if case .line(let innerLine) = nodes[i] {
                                let innerTrimmed = innerLine.trimmingCharacters(in: .whitespaces)
                                if innerTrimmed == "|||" { break }
                                if innerTrimmed == "else:" {
                                    inElseBranch = true
                                    i += 1
                                    continue
                                }
                            }
                            if inElseBranch {
                                falseBranch.append(nodes[i])
                            } else {
                                trueBranch.append(nodes[i])
                            }
                            i += 1
                        }
                        expandNodes(include ? trueBranch : falseBranch, state: state)
                    } else {
                        parser.processLine(line.resolvingInterpolations(state: state))
                    }
                } else {
                    parser.processLine(line.resolvingInterpolations(state: state))
                }
            case .loop(let key, let alias, let body):
                // Flush whatever preceded this nested loop within the current body first, so
                // its first record doesn't merge into the prior line's paragraph.
                parser.closeImplicitBlocks()
                let records = resolveRecords(forKey: key, state: state)
                let count = records.count
                for (index, record) in records.enumerated() {
                    let itemState = buildItemState(baseState: state, record: record, alias: alias, index: index, count: count)
                    expandNodes(body, state: itemState)
                    parser.closeImplicitBlocks()
                }
            }
            i += 1
        }
    }

    // MARK: - Template parsing

    // Converts the flat, raw-collected template lines into a tree, recursing into nested
    // `~~~ key [as alias] ... ~~~` fences so expansion can walk them structurally instead of
    // re-scanning text. Nesting depth is implicit in the recursion itself.
    private static func parseTemplate(_ lines: [String]) -> [TemplateNode] {
        var index = 0
        return parseTemplateNodes(lines, index: &index)
    }

    private static func parseTemplateNodes(_ lines: [String], index: inout Int) -> [TemplateNode] {
        var nodes: [TemplateNode] = []
        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed == "~~~" {
                // Matching close for whichever loop called us; the caller consumes this line.
                return nodes
            }

            if trimmed.hasPrefix("~~~"), trimmed.count > 3 {
                let rest = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                if !rest.isEmpty {
                    let aliasParts = rest.components(separatedBy: " as ")
                    let key = aliasParts[0].trimmingCharacters(in: .whitespaces)
                    let alias = aliasParts.count > 1 ? aliasParts[1].trimmingCharacters(in: .whitespaces) : nil
                    if !key.isEmpty {
                        index += 1
                        let body = parseTemplateNodes(lines, index: &index)
                        if index < lines.count { index += 1 } // consume the matching closing "~~~"
                        nodes.append(.loop(key: key, alias: alias, body: body))
                        continue
                    }
                }
            }

            nodes.append(.line(line))
            index += 1
        }
        return nodes
    }

    // An expression is loop-scoped when ALL referenced fields are in the reserved
    // $loop / legacy built-in set. Mixed expressions (e.g. _index%2=0 && someField=abc)
    // are runtime so the conditional node is emitted and evaluated at render time.
    private func isLoopScopedExpression(_ expr: String) -> Bool {
        guard let ast = MarkdownRuleExprParser.parse(expr) else { return false }
        return ast.referencedFields().isSubset(of: Self.loopBuiltins)
    }
}

extension MarkdownVariable {
    // Converts an `.array` variable into loop-record form, mirroring how DataVariableHandler
    // converts a top-level `@key([...])` array into `parser.parsedRecords[key]`: object elements
    // flatten to their own keyed fields; scalar elements bind directly to the loop alias via the
    // empty-string key (plus a "value" key as an explicit alternative). Used by LoopHandler so a
    // nested loop can iterate an array-valued field on an enclosing loop's own record the same
    // way a top-level loop iterates a top-level array.
    func asLoopRecords() -> [[String: MarkdownVariable]] {
        guard case .array(let items) = self else { return [] }
        var records: [[String: MarkdownVariable]] = []
        for item in items {
            if case .object = item {
                records.append(item.flatten())
            } else {
                records.append(["": item, "value": item])
            }
        }
        return records
    }
}
