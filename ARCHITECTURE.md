# MarkdownUI Architecture & Design Decisions

This document provides a comprehensive overview of the internal architecture, design principles, subsystem pipelines, and Architecture Decision Records (ADRs) for engineers maintaining and extending **MarkdownUI**.

For public API integration, installation, and usage examples, refer to [README.md](README.md).  
For the markdown syntax specification, refer to [SYNTAX.md](SYNTAX.md).

---

## 1. Architectural Principles & Goals

1. **High-Performance Streaming Pipeline**: Markdown is processed via a streaming SAX-style parser rather than constructing large, intermediate syntax trees. This provides low latency, predictable memory usage, and direct event piping into SwiftUI view builders.
2. **Autonomous Ergonomics (Zero Layout Parameters in Markdown)**: Content authors should write clean markdown without hardcoding pixel widths, column spans, or breakpoint triggers. The engine autonomously measures container width and applies ergonomic reading/form standards.
3. **Pure Semantic Parity**: Structural groupings (`:::`) use canonical semantic names (`row`, `column`, `grid`, `flow`, `carousel`, `auto`, `card`, `hero`, `plain`, `spacer`) across platforms (macOS, iOS, iPadOS) with zero shorthand aliases (`col`, `vertical`, `horizontal` were intentionally pruned to guarantee cross-platform predictability).
4. **Environment-Driven Styling**: All visual representations (typography, colors, backgrounds, borders, card styles, input controls, accordions) are decoupled from the parser and resolved through SwiftUI's environment and styling modifiers.
5. **Strict Thread Safety & Test Isolation**: Handlers, registry instances, and parser state are architected for thread safety, ensuring parallel unit and integration tests (`swift test`) execute reliably without cross-test race conditions.

---

## 2. High-Level Architecture Overview

```mermaid
graph TD
    A["Raw A-MDUI (.amdui / .mdui) String"] --> B["MarkdownSAXParser"]
    B --> C["MarkdownHandlerRegistry (Priority-Ordered Handlers)"]
    C --> D["Streaming SAX Events (MarkdownTag)"]
    D --> E["MarkdownUIAccumulator"]
    E --> F["[ParsedBlockType] Intermediate Representation"]
    F --> G["MarkdownBlockView"]
    G --> H["AdaptiveVerticalLayout (AdaptiveVStack)"]
    H --> I["SwiftUI View Modifiers & Block Styles"]
```

The rendering lifecycle is divided into five distinct phases:
1. **Lexing & Line Handling**: `MarkdownSAXParser` steps through lines and delegates to the first `MarkdownLineHandler` that claims the line syntax.
2. **Inline Processing**: Inline handlers identify and emit character ranges (bold, italic, code, links, interpolation, footnotes, custom styles).
3. **SAX Event Emission**: The parser notifies its delegate (`MarkdownSAXParserDelegate`) of opening/closing tags and character text.
4. **Block Accumulation**: `MarkdownUIAccumulator` structures SAX events into an intermediate representation (`[ParsedBlockType]`).
5. **Adaptive Layout & Rendering**: `MarkdownView` presents blocks within an `AdaptiveVerticalLayout` (`AdaptiveVStack`), where layout traits resolve dynamic content widths, clamping, and full-bleed banners.

---

## 3. Parser & Handler Subsystem (`Sources/MarkdownUI/Parser/`)

### 3.1 Streaming SAX Parser (`MarkdownSAXParser`)
Unlike traditional AST-based parsers that construct deep recursive tree hierarchies for an entire document before processing, `MarkdownSAXParser` processes the document line-by-line in a single forward pass:
* **Context Protocol**: Handlers interact with the parser through `any MarkdownParserContext`, abstracting document state, rule registration, variable stores, and tag emission.
* **Stateless Delegation**: Emits `.startElement(MarkdownTag)`, `.endElement(MarkdownTag)`, and `.characters(String)` to `MarkdownSAXParserDelegate`.

### 3.2 Handler Registry (`MarkdownHandlerRegistry`)
The parser delegates line matching to a chain of responsibility governed by `MarkdownHandlerRegistry`. Handlers are evaluated in a strict, deterministic priority order:

| Order | Handler Type | Trigger / Syntax | Responsibility |
| :---: | :--- | :--- | :--- |
| **1** | `MarkdownPanelHandler` | `>>> sheet`, `>>> page` | Top priority to intercept raw content inside modals/sheets before inner handlers execute. |
| **2** | `LoopHandler` | `~~~ items as item` | Consumes template loops and records iterations. |
| **3** | `DataVariableHandler` | `@dataset([ ... ])` | Pre-parses JSON arrays/objects into structured data variables. |
| **4** | `RuleDefinitionHandler` | `/// field: rule` | Compiles declarative validation rules into the rule registry. |
| **5** | `MarkdownInputHandler` | `??? id: text` | Interactive form inputs (multi-line blocks and single-line shorthands). |
| **6** | `AccordionHandler` | `^^^ id: title` | Collapsible disclosure sections. |
| **7** | `ConditionalHandler` | `<code>&#124;&#124;&#124; condition</code>` | State-driven conditional view blocks. |
| **8** | `ActionHandler` | `!!! button` | Multi-line action buttons and event triggers. |
| **9** | `CodeBlockHandler` | `<code>```code</code>` | Fenced code blocks with optional language specifier. |
| **10** | `EmptyLineHandler` | Empty / whitespace | Closes pending soft-breaks and unconstrained blocks. |
| **11** | `BlockquoteHandler` | `> quote` | Quotation blocks. |
| **12** | `GroupHandler` | `::: style` | Semantic container layout blocks (direct archetypes and anonymous containers). |
| **13** | `ListHandler` | `- `, `* `, `1. ` | Unordered and ordered lists with nested depth tracking. |
| **14** | `TableRowHandler` | `<code>&#124; A &#124; B &#124;</code>` | Pipe table rows with column alignment. |
| **15** | `FootnoteDefinitionHandler` | `[^id]: note` | Footnote definitions collected for document footer. |
| **16** | `HeaderHandler` | `# H1` .. `###### H6` | Headings. |
| **17** | `ImageHandler` | `![alt](url)` | Standalone block images. |
| **18** | `ActionLinkHandler` | `[Label](action:...){...}`, `... [Action]` | Standalone action links and single-line action rows with spacers (`...`) and equal split (`=`). |
| **19** | `DividerHandler` | `---`, `===` | Standard and full-bleed dividers. |
| **20** | `ParagraphHandler` | Any prose line | Fallback handler for all standard text lines. |

### 3.3 Implicit Close Handshake
Markdown blocks like tables and lists do not have closing tokens (like `:::`); they close implicitly when a new, mutually exclusive block begins or when a blank line occurs.
* Handlers conforming to `MarkdownImplicitCloseHandler` implement `close()`.
* When a new block starts (e.g. `CodeBlockHandler` or `ListHandler`), it calls `parser.closeImplicitBlocks(excluding: self)`.
* This cleanly terminates open tables or lists without requiring AST lookahead or backtracking.

### 3.4 Author Ergonomics & Shorthand Desugaring
To eliminate ceremonial boilerplate while preserving the streaming architecture:
* **`ActionLinkHandler` (Single-Line Action Rows & The 3 Golden Rules)**: Detects standalone lines containing single or multiple action links, flexible spacers (`...`), and equal-width operators (`=`). Desugars single-line button bars (split `[Cancel]{ghost} ... [Confirm]{primary}`, centered `... [Yes] [No] ...`, trailing `... [Submit]{primary}`, and equal split `[Decline] = [Accept]`) directly into streaming `MarkdownTag.action` and `MarkdownTag.group(.row / .auto / .spacer)` events without requiring multi-line `::: row` or `::: auto` blocks. Supports attribute style shorthands (`{primary}`, `{ghost}`) and quote-aware parameters (`confirm="..."`). Governed strictly by The 3 Golden Rules (see §7 ADR 015).
* **`HeaderHandler` (Metric KPI Cards & Delta Indicators — ADR 016)**: Detects trailing `{...}` delta attributes on ATX headings (e.g. `### $128,450 {+14.2%}`, `### 1.18% {-0.4% good}`, `### 99.98% {neutral}`). Tokenizes delta values, direction arrows (`↑`, `↓`, `→`), sentiment polarity (green/red/gray), period subtitles (`period="..."`), and numeral sizing overrides into streaming `MarkdownTag.metric` events. Desugars into `MarkdownMetricView` featuring an `HStack` with baseline alignment, `Spacer(minLength: 8)`, and rounded capsule trend badges with first-class VoiceOver accessibility traits.
* **`LinkInlineHandler`**: Extends standard link inline parsing to extract trailing bracket attributes (`{primary}`, `{destructive}`, `{ghost}`) inside paragraphs, lists, and table cells, styling the inline text and routing clicks via `MarkdownView.handle(url:)`.
* **Direct Archetypes & Anonymous Containers in `GroupHandler`**: Recognizes `:::` alone (assigning `.plain`) and `::: <archetype>` without requiring dummy IDs or `style: ...` / `---` headers. Employs identifier key validation so embedded action links and inline controls are immediately parsed as content.
* **Single-Line Form Inputs in `MarkdownInputHandler`**: Immediate tokenization and emission of `.startElement(.input)` and `.endElement(.input)` for 1-line declarations (`??? email "Work Email"`), bypassing multi-line stack allocation.

---

## 4. Adaptive Layout Engine (`Sources/MarkdownUI/Adaptive/`)

A core innovation of MarkdownUI is its **container-aware layout engine**, implemented in `AdaptiveVerticalLayout` (`AdaptiveVStack`).

```
Available Container Width (e.g. 1024pt iPad Landscape)
│
├─ Full-Bleed Banner (::: hero / ===) ──────────────────────────────────> Spans 100% (1024pt)
│
├─ Content Reading Measure (Paragraphs / Headings) ────> Clamped to 720pt
│
├─ Form Controls (::: auto or vertical ???) ───────────> Clamped to 540pt (Apple Form Sheet)
│
└─ Container-Following (Tables / Dividers / Buttons) ──> Matches 540pt / 720pt (No dead space)
```

### 4.1 Inner Width Resolution Algorithm (`computeResolvedInnerWidth`)
Standard SwiftUI `VStack` forces child views to either stretch unconstrained to the window edge or requires hardcoded frames. `AdaptiveVerticalLayout` calculates the optimal content column width dynamically:

1. **Filter Traits**:
   * Elements marked with `MarkdownBleedLayoutKey` (heroes, `===` dividers) are skipped during measurement.
   * Elements marked with `MarkdownIgnoreInContainerSizingKey` (dividers, tables, carousels) are skipped during measurement.
2. **Sample Content Sizing**:
   * Content-driving elements (paragraphs, headings, form inputs) are measured under unconstrained (`nil`) and constrained (`availableWidth`) proposals.
   * If an element stretches automatically (e.g. full-width button), its unconstrained intrinsic width is used to prevent artificial blowout.
3. **Resolve Clamping**:
   * `targetWidth = min(availableWidth, maxContentWidth)`.
   * If no explicit content width is found, it defaults to Apple's standard modal form measure (`min(availableWidth, 540)`).
   * If `maxContainerWidth` is configured via environment, `targetWidth = min(targetWidth, maxCap)`.

### 4.2 Layout Value Traits (`MarkdownLayoutTraits`)
Communication between child elements and `AdaptiveVerticalLayout` occurs via SwiftUI `LayoutValueKey`:

#### A. Container-Following (`markdownIgnoreInContainerSizing`)
```swift
public func markdownIgnoreInContainerSizing(_ ignore: Bool = true) -> some View
```
* **Purpose**: Elements like dividers (`---`), tables (`| ... |`), code blocks, and carousels naturally want to fill whatever container width is available. If they were allowed to dictate container width, they would force the container to stretch to the maximum display bounds on wide iPads and Macs.
* **Why it accepts `_ ignore: Bool = true`**:
  * **View Identity Preservation**: In `MarkdownBlockView` and `MarkdownGroupStyle`, blocks are rendered in dynamic loops. Passing a `Bool` variable (`.markdownIgnoreInContainerSizing(isIgnored)`) prevents SwiftUI view tree branching (`if / else`), preserving view identity, state, and animation smoothness.
  * **Consumer Override**: Developers can pass `.markdownIgnoreInContainerSizing(false)` on specific tables or views if they want the container to expand to fit wide tabular content.

#### B. Full-Bleed (`markdownBleedLayout`)
```swift
public func markdownBleedLayout(_ bleed: Bool = true) -> some View
```
* **Purpose**: Allows hero banners (`::: hero`) and full-width dividers (`===`) to ignore parent container insets and expand edge-to-edge across the screen.

### 4.3 Auto-Flex Algorithm (70% Threshold + Option B Flex-Grow)
When using `::: auto`, content dynamically partitions across rows without media queries or raw column parameters:
1. **70% Rule**: If an element's intrinsic width exceeds 70% of available width, it claims its own dedicated full-width row.
2. **Option B (Flex-Grow)**: Items requiring $\le 70\%$ share rows side-by-side. The remaining empty space on the row is distributed evenly (`flex-grow`), ensuring cards fill the horizontal measure cleanly on iPad while stacking seamlessly on iPhone.

### 4.4 Autonomous Grid Algorithm
When using `::: grid`:
1. **Dynamic Column Sizing**: Computes column count using a minimum cell width of 160pt: `columns = max(1, Int(availableWidth / minCellWidth))`.
2. **Per-Row Equal Heights**: Geometry readers record cell heights across each row and synchronize row heights, ensuring visually balanced cards regardless of differing text lengths.

### 4.5 Autonomous Layout & Zero Manual Layout Knobs (`columns`, `spacing`)
A core architectural tenet of MarkdownUI is that **Markdown markup must never embed manual layout parameters such as column counts or point-based spacing values**.
* **Responsiveness First**: Hardcoding `columns: 3` or `spacing: 16` breaks fluid adaptation across screen classes (e.g. 390pt iPhone vs. 500pt iPad Split View vs. 1400pt Mac desktop).
* **Automatic Column Allocation**: The layout engine dynamically allocates column counts based on container width and content measures (e.g., `grid` derives columns from available width and minimum cell width, while `auto` computes full-row vs. shared-row distribution via the 70% threshold rule).
* **Automatic Spacing Allocation**: Inter-element spacing is managed systematically through design system tokens (`MarkdownGroupTheme.spacing`, defaulting to Apple Human Interface Guidelines 16pt standard) rather than author-specified numbers in markdown. Consuming applications can tune spacing globally or per style archetype via `.markdownGroupTheme`.

### 4.6 Autonomous Action Sizing & Zero Manual Width Knobs (`full`)
In lockstep with the layout group philosophy, **Markdown action syntax intentionally rejects manual width flags (`full: true`, `{full}`)**.
* **Separation of Concerns**: Action markup declares intent (`!!! primary "Submit" action:order`), leaving spatial presentation to the rendering engine.
* **Context-Driven Width Allocation**:
  - In horizontal rows (`::: row`) & flow layouts (`::: flow`), buttons **hug their content** (`maxWidth: nil`), preventing sibling displacement.
  - In grids (`::: grid`), buttons **expand to fill the allocated grid cell** (`maxWidth: .infinity`).
  - In auto-flex containers (`::: auto`), `AdaptiveFlexLayout` measures intrinsic button width and applies the 70% threshold rule.
  - In cards (`::: card`, `::: hero`), primary, secondary, and destructive CTAs automatically **expand across card width** (`maxWidth: .infinity`), while ghost/plain links hug content.
  - At the root document level, primary actions expand on compact mobile screens for comfortable single-thumb reachability, and hug content on wide desktop screens to prevent awkward 1200pt wide button banners.

---

## 5. Reactive State, Data Binding & Evaluation (`Sources/MarkdownUI/Entity/`)

### 5.1 `@` Pre-Parsed Datasets & Isolated Lexing
Structured data blocks in markdown (`@albums([ ... ])`) are parsed during lexing and stored in `parser.parsedRecords`.
* **Lexer Isolation**: JSON blocks inside `@...` are captured before `CodeBlockHandler` or `ParagraphHandler` can misinterpret braces or colons.
* **Flattening**: Deeply nested JSON objects are flattened using dot-notation (`album.artist.name`) for direct interpolation.

### 5.2 Scoped Template Loops (`LoopHandler`)
Template loops (`~~~ albums as album`) expand body lines against each record in the dataset:
* **Iteration Aliasing**: Maps `album.property` to the current iteration's record values.
* **Primitive Array Support**: Supports primitive string/number arrays (e.g. `~~~ tags as tag`), exposing `{{tag}}` and `{{tag.value}}`.
* **Built-in Loop Variables**: Automatically injects `$loop.index` (0-based), `$loop.index1` (1-based), `$loop.count` (total records), `$loop.first` (Bool), `$loop.last` (Bool), `$loop.even` (Bool), and `$loop.odd` (Bool).
* **Live Reactive Updates**: Whenever array values in `values` / host `@State` change (items added, removed, reordered, or edited), `MarkdownView` detects the mutation via `arrayValuesSignature` and automatically re-expands the loop on screen without disrupting focus on input fields. Host runtime values take precedence over in-document `@key(...)` declarations.

### 5.3 Unified Rule AST Evaluator (`MarkdownRuleExpr`)
Validation rules (`/// field: rule`) and conditional blocks (`||| condition`) share one expression language, compiled by `MarkdownRuleExprParser` into an `indirect enum MarkdownRuleExpr`:
* **Logical**: `.and`, `.or`, `.not`, `.truthy(field)` — combinators and bare-field presence checks.
* **Equality**: `.equals(field, value)`, `.notEquals(field, value)` — literal string comparison.
* **Cross-Field**: `.equalsField(lhsField, rhsField)`, `.notEqualsField(lhsField, rhsField)` — compares one field's live value against another's (`field=@other`), used for patterns like password confirmation.
* **Set Membership**: `.inSet(field, values)`, `.notInSet(field, values)` — `field=[a,b,c]` / `field!=[a,b,c]`.
* **Regex**: `.regexMatch(field, pattern)`, `.regexNotMatch(field, pattern)` — `field~=pattern` / `field~!=pattern`.
* **Numeric Comparison**: `.numericLT`, `.numericGT`, `.numericLTE`, `.numericGTE` — `field<n`, `field>n`, `field<=n`, `field>=n` (`n` may be a literal or another data-variable name).
* **Selection Count**: `.countEQ`, `.countNEQ`, `.countLT`, `.countGT`, `.countLTE`, `.countGTE` — `field#=n` and friends, for checkbox/array selection counts.
* **Modulo**: `.moduloEquals(field, mod, value)`, `.moduloNotEquals(field, mod, value)` — `field%n=r` / `field%n!=r`.
* **Type-Coercive Evaluation**: Each node evaluates against a unified `[String: MarkdownVariable]` state dictionary, coercing booleans, strings, numbers, arrays, and dates as needed (e.g. array membership tests for checkbox groups, numeric parsing for comparisons).

### 5.4 Reactive State & Two-Way Binding Subsystem (`MarkdownVariable`)

State management in MarkdownUI follows a unified, bi-directional architecture designed around SwiftUI bindings:

1. **Recursive `MarkdownVariable` Tree**:
   `MarkdownVariable` is an `indirect enum` capable of representing both primitive values and arbitrary JSON object / array structures:
   ```swift
   public indirect enum MarkdownVariable: Hashable, Sendable, Equatable {
       case string(String)
       case number(Double)
       case bool(Bool)
       case date(Date)
       case object([String: MarkdownVariable])
       case array([MarkdownVariable])
   }
   ```
   - **Multi-Format ISO 8601 Date Parsing**: `MarkdownVariable.parseDate(_:)` handles standard ISO 8601 timestamps with timezone offsets (`±HH:mm`), UTC (`Z`), fractional seconds, and date-only (`YYYY-MM-DD`) formats conforming strictly to Swift 6 concurrency without global mutable formatters.
   - **Automatic Object Flattening**: Nested `.object` dictionaries are automatically flattened into dot-notation keys (e.g. `receipt.id`, `receipt.total`) for direct evaluation in `{{interpolation}}` tokens and rule ASTs (`MarkdownRuleExpr`).
   - **Swift Literal Conformances**: Conforms to `ExpressibleByDictionaryLiteral`, `ExpressibleByArrayLiteral`, `ExpressibleByStringLiteral`, `ExpressibleByIntegerLiteral`, `ExpressibleByFloatLiteral`, and `ExpressibleByBooleanLiteral`.

2. **Single Source of Truth (`effectiveValues`)**:
   `MarkdownView` eliminates duplicate state between the host application and the markdown document using priority resolution:
   ```swift
   private var effectiveValues: Binding<[String: MarkdownVariable]> {
       if let external = externalValues { return external }
       if let env = envValues { return env }
       return $internalValues
   }
   ```
   - **Controlled Mode**: `MarkdownView(markdown: doc, values: $hostValues)` or `.markdownValueById($hostValues)` directly connects to the host's `@State`. Any mutation from user typing, checkboxes, or `action:set:` updates the host state in real time.
   - **Uncontrolled Mode**: `MarkdownView(markdown: doc)` operates on its private `@State private var internalValues` seamlessly.
   - **Safe Default Merging**: When documents contain `@key(...)` defaults or form input initial values, host-provided state takes precedence. Uninitialized keys in host state are populated with document defaults so the host can inspect document state.
   - **Direct Mutation via `nonmutating set`**: Property `values: [String: MarkdownVariable]` exposes a `nonmutating set` that writes directly into `effectiveValues.wrappedValue`, eliminating manual copy loops and `onChange` dispatching.

3. **Live Reactivity Without AST Re-Parsing**:
   Subviews (interpolations in `MarkdownTextView`, conditionals in `MarkdownConditionalView`, form inputs in `MarkdownInputView`, and actions in `MarkdownActionView`) observe the environment keys `markdownValueById` and `markdownVariableState`. Keystrokes in text fields update the binding reactively without re-parsing the markdown AST or resetting view state.

---

## 6. View & Theme Architecture (`Sources/MarkdownUI/Style/`)

### 6.1 Environment Cascading Hierarchy
Styles and themes flow through SwiftUI's environment:
```
Default System Styles (Style/ directory)
  └─ Global Theme Overrides (.markdownGroupTheme, .markdownColorPalette)
      └─ Block-Targeted Modifiers (.markdownBlockStyle(.header), .markdownBlockStyle(.table))
          └─ Document Inline Attributes (::: card bg: brand)
```

### 6.2 Whole-Row Hit-Testing & Accessibility
All interactive disclosure and button rows (such as `.chevron` accordion triggers and action buttons) enforce whole-row hit testing:
* Buttons apply `.frame(maxWidth: .infinity, alignment: .leading)` and `.contentShape(Rectangle())` to both the label `HStack` and the outer `Button`.
* This ensures that clicks anywhere on transparent spacing between leading text and trailing chevrons reliably register interactions.

### 6.3 Namespaced Custom Style Architecture & Dynamic Properties
Consuming applications frequently need to render bespoke UI components (such as interactive charts, biometric PIN pads, or specialized CTA buttons) while guaranteeing zero collisions with future built-in styles.

* **Namespacing Convention (`MarkdownStyleIdentifier`)**:
  - Styles follow the `[namespace:]name` convention (e.g. `app:statCard`, `custom:splitOtp`, `app:pillWithIcon`).
  - Unprefixed identifiers (`card`, `hero`, `primary`, `default`) are reserved for built-in core archetypes.
  - Supports wildcard matching (`app:*`, `*`) and unprefixed fallback matching.
* **Parse-Time Categorization**:
  - The parser immediately segregates built-in archetypes from custom styles during the line-handling pass.
  - Dynamic key-value pairs declared in the header before `---` are parsed directly into an `attributes: [String: String]` dictionary.
  - Styles are embedded into enum cases with their associated attributes:
    - `MarkdownGroup.Style.custom(name: String, attributes: [String: String])`
    - `MarkdownAction.ActionStyle.custom(name: String, attributes: [String: String])`
    - `MarkdownInput.InputStyle.custom(name: String, attributes: [String: String])`
* **Zero Runtime Overhead**:
  - Eliminates multi-tier runtime fallback loops. View renderers perform a single pattern match:
    ```swift
    guard case .custom(let name, let attrs) = element.style else {
        // Built-in archetypes execute directly with ZERO dictionary lookups
    }
    ```

### 6.4 Unified `MarkdownCustomBody` Container
For custom elements containing arbitrary domain payloads (data points, CSV rows, or JSON configurations), raw markdown strings are wrapped in **`MarkdownCustomBody`**:
* **Universal Across Elements**: Provided identically in `MarkdownGroupConfiguration.body`, `MarkdownActionConfiguration.body`, and `MarkdownInputConfiguration.body`.
* **Zero-Boilerplate Accessors**:
  - `.raw`: The untouched text preserving exact indentation and line breaks.
  - `.lines` / `.trimmedLines`: Cleaned line arrays filtering empty lines and comment markers (`#`, `//`).
  - `.keyValues`: Pre-parsed dictionary from lines matching `key: value`.
  - `.table(delimiter:)`: 2D matrix of delimited rows (CSV, TSV, pipe-delimited).
  - `.decodeJSON<T: Decodable>(type:)`: Direct Decodable JSON deserialization with full error throwing.
* **Pattern A Best Practice**: Presentation and behavioral metadata (`title:`, `footer:`, `variant:`, `metric:`) is declared in header attributes before `---`. Domain payloads (data points, CSV, JSON) are placed after `---`.

### 6.5 Panel Delegation for Rich View Objects (`>>>panelId`)
When action buttons or form controls require rich presentation (e.g. interactive pricing cards with badges, or multi-line password requirement checklists), embedding nested Markdown inside button labels or input headers creates severe authoring ergonomics problems.

* **Panel ID References**:
  - In Actions: `content: >>>panelId` or `[>>>panelId](action:...)` sets `MarkdownAction.referencedPanelId`.
  - In Inputs: `notes: >>>panelId` or `notes=>>>panelId` sets `MarkdownInput.notesPanelId`.
* **Dynamic Environment Lookup**:
  - `MarkdownBlockView` queries `@Environment(\.markdownPanelRegistry)` using `panelRegistry.definition(for: panelId)`.
  - If resolved, it embeds `MarkdownView(markdown: panel.rawMarkdown)` inside the button's interactive content shape or the input's helper notes view.
* **Separation of Concerns**: Panels remain reusable named definition blocks; action buttons and form inputs remain clean, lightweight interactive controls.

---

## 7. Architecture Decision Records (ADRs)

### ADR 001: Streaming SAX-Style Parser over Monolithic Tree AST
* **Status**: Accepted
* **Context**: Traditional Markdown parsers build an in-memory Abstract Syntax Tree (AST) before rendering. For interactive, reactive UI with large datasets and forms, full AST reconstruction creates high memory churn and latency.
* **Decision**: Adopt a streaming SAX-style parser emitting events through a protocol context.
* **Consequences**: Fast single-pass parsing, streaming support, clean separation of handler logic. Required building stateless accumulation handlers (`MarkdownUIAccumulator`) to structure layout groups.

### ADR 002: Elimination of Layout Shorthands (`col`, `horizontal`, etc.)
* **Status**: Accepted
* **Context**: Early iterations supported aliases like `::: col`, `::: vertical`, `::: horizontal`, and `::: row`. Differing aliases caused confusion across multi-platform client teams and documentation redundancy.
* **Decision**: Prune all aliases and standardize on 10 canonical semantic styles: `row`, `column`, `grid`, `flow`, `carousel`, `auto`, `card`, `hero`, `plain`, `spacer`.
* **Consequences**: Exact 1:1 parity between documentation, parser, and runtime rendering. Eliminates ambiguous shorthand syntax.

### ADR 003: Container-Following Layout Traits (`markdownIgnoreInContainerSizing`)
* **Status**: Accepted
* **Context**: Dividers (`---`), tables, and carousels naturally want to stretch to whatever width is proposed. In custom vertical stacks, querying these elements' ideal width caused containers to blow out to the device edge on iPads and Macs, leaving empty space to the right of text.
* **Decision**: Introduce `MarkdownIgnoreInContainerSizingKey` and mark container-following elements. Omit these elements from the container's inner content width calculation.
* **Consequences**: Vertical containers tightly fit the reading and form measures of their content. Dividers and tables stretch cleanly to the resolved container width.

### ADR 004: Auto-Flex 70% Threshold Rule + Option B (Flex-Grow)
* **Status**: Accepted
* **Context**: On varying form factors (iPhone vs iPad), authors need elements to sit side-by-side when space permits, but wrap to full rows when content is substantial, without embedding CSS media queries in markdown.
* **Decision**: Implement a 70% threshold: items $> 70\%$ width claim full rows; items $\le 70\%$ share rows with even flex-grow space distribution.
* **Consequences**: Clean responsive layouts across iPhone, iPad Split View, and full-screen Mac without layout parameters in A-MDUI (`.amdui` / `.mdui`) files.

### ADR 005: Clamped Paragraph (720pt) and Form Input (540pt) Ergonomic Measures
* **Status**: Accepted
* **Context**: On 13-inch iPads and Mac displays, unconstrained paragraphs stretch to 1000+ points, causing eye-tracking fatigue. Form inputs stretch excessively, separating labels from toggle switches.
* **Decision**: Clamp unconstrained paragraphs to 720pt (65–75 characters per line) and vertical form inputs to 540pt (Apple HIG modal form sheet standard). Provide explicit `.markdownMaxParagraphWidth` and `.markdownMaxInputWidth` overrides.
* **Consequences**: Immediately beautiful, ergonomic typography and form layouts by default.

### ADR 006: Thread-Safe Atomic Handler Registry
* **Status**: Accepted
* **Context**: When running concurrent test suites (`swift test`), multiple threads execute parser operations simultaneously. Mutable static state in `MarkdownHandlerRegistry.shared` caused race conditions and intermittent test failures when tests registered temporary handlers.
* **Decision**: Encapsulate handler registrations with `NSLock`, perform atomic replacements in `resetToDefaults()`, and use non-intercepting dummy providers in test suites.
* **Consequences**: Zero test flakiness; 100% thread safety across 680+ parallel tests.

### ADR 007: Whole-Row ContentShape Hit Testing on Interactive Components
* **Status**: Accepted
* **Context**: In FAQ accordions and action triggers, users tapping the blank space between the label text and trailing chevron icon experienced dead clicks because SwiftUI `.plain` buttons ignore transparent spacers.
* **Decision**: Enforce `.frame(maxWidth: .infinity, alignment: .leading)` and `.contentShape(Rectangle())` on all interactive trigger rows.
* **Consequences**: Responsive, native-feeling tap targets across the entire width of rows.

### ADR 008: Parse-Time Custom Style Holding (`.custom(name, attributes)`) over Runtime 4-Tier Fallback Loop
* **Status**: Accepted
* **Context**: Early designs evaluated style resolution through a 4-tier runtime check in the SwiftUI `body` renderer (Exact match $\rightarrow$ Built-in $\rightarrow$ Unprefixed match $\rightarrow$ Fallback). This caused repeated dictionary lookups on every layout pass for standard elements like `.card` and `.primary`.
* **Decision**: Resolve style categorization deterministically at parse time: built-in archetypes resolve to built-in enum cases, while namespaced and unknown styles parse into `.custom(name:attributes:)`.
* **Consequences**: Zero runtime registry overhead for core archetypes; clean pattern matching for custom components.

### ADR 009: Unified `MarkdownCustomBody` Container for Custom Element Content
* **Status**: Accepted
* **Context**: Passing raw string bodies forced every consuming application to write custom line-splitting, key-value parsing, CSV table splitting, and JSON deserialization boilerplate.
* **Decision**: Create a shared struct `MarkdownCustomBody` with lazy computed accessors (`.raw`, `.lines`, `.trimmedLines`, `.keyValues`, `.table()`, `.decodeJSON()`) across Groups, Actions, and Form Inputs.
* **Consequences**: Zero boilerplate for consuming applications; consistent, type-safe data extraction across all custom UI elements.

### ADR 010: Standalone Action Links as Native Action Blocks (`ActionLinkHandler`)
* **Status**: Accepted
* **Context**: Authors writing interactive documents frequently need button actions (`action:`, `open-panel:`, `set:`, `submit:`). The standard MarkdownUI syntax (`!!! ... !!!`) requires 5+ lines of boilerplate per button. While standard Markdown links `[Label](url)` are concise, standard links inside paragraphs do not receive button capsule backgrounds, full-width expansion, or native touch feedback.
* **Decision**: Introduce `ActionLinkHandler` as a line-level handler that intercepts standalone lines matching `[Label](action:...){attributes}`. Emits a first-class `MarkdownTag.action` event, giving standalone links identical styling, alignment, and container width adaptation to `!!!` blocks. Action links inside prose remain inline links with URL event routing.
* **Consequences**: Authors can write standalone buttons in 1 line: `[Checkout](action:checkout){primary}`. Preserves 100% compatibility with standard links and multi-line `!!!` blocks.

### ADR 011: Named Panel Delegation for Rich View Objects (`>>>panelId`)
* **Status**: Accepted
* **Context**: Interactive action buttons often need to render rich cards (e.g. plan comparison cards, interactive media tiles) rather than simple text labels. Inlining complex multi-block Markdown inside action button fences or input helper notes creates syntactic ambiguity and nesting issues.
* **Decision**: Allow action elements and form inputs to reference named panel definitions (`>>>panelId`) via `content: >>>panelId`, `[>>>panelId](action:...)`, and `notes: >>>panelId` / `notes=>>>panelId`. When rendering, `MarkdownBlockView` resolves the panel from `@Environment(\.markdownPanelRegistry)` and embeds a child `MarkdownView`.
* **Consequences**: Rich view components can be authored once as panels and reused across multiple action buttons or form notes without AST pollution or code duplication.

### ADR 012: Anonymous Groups (`:::`) & Direct Archetypes
* **Status**: Accepted
* **Context**: Creating layout containers previously required an explicit ID and a `style: ...` attribute line followed by `---`. Authors had to invent dummy IDs (`::: g1 \n style: card \n ---`), creating clutter and slowing down authoring.
* **Decision**: Support direct archetypes (`::: card`, `::: row`, `::: grid`, `::: carousel`) directly on the fence line, and allow `:::` alone to default to `.plain` (transparent structural stack container). Validate attribute keys so embedded action links and inputs on subsequent lines are immediately parsed as content without requiring `---`.
* **Consequences**: Authoring layout containers is as simple as Markdown blockquotes. Eliminates dummy IDs and syntactic boilerplate across all layout archetypes.

### ADR 013: Exclusion of Manual Spacing and Column Attributes from Markdown Syntax
* **Status**: Accepted
* **Context**: Content authors or LLM generators sometimes attempt to inject raw CSS-like layout parameters (`columns: 3`, `spacing: 12`) into Markdown container blocks. Hardcoding explicit column counts or pixel/point spacings in Markdown documents severely degrades responsiveness across differing device classes (iPhone, iPad Split View, Mac desktop) and violates separation between content and layout presentation.
* **Decision**: Strictly disallow and exclude manual `columns` and `spacing` attributes from MarkdownUI group syntax. The layout system automatically allocates columns dynamically based on container width and child content measures ($minCellWidth = 160pt$ for `::: grid`, 70% flex-grow for `::: auto`), and resolves inter-element spacing from the design system theme (`theme.spacing`).
* **Consequences**: Documents remain 100% responsive across all window and screen sizes without author intervention. Consuming applications retain full centralized design token control via `.markdownGroupTheme`.

### ADR 014: Elimination of Manual `full` Width Attribute from Action Syntax
* **Status**: Accepted
* **Context**: Authors and LLMs were previously burdened with deciding when an action button should stretch full width (`full: true` or `{full: true}`). If `full: true` was placed inside a horizontal row, it broke the row layout; if omitted in a mobile card or dialog, it resulted in undersized tap targets.
* **Decision**: Completely eliminate `full` from Markdown action authoring syntax. The layout and styling engine autonomously calculates button width: hugging content in horizontal rows and flow layouts, expanding to fill cells in responsive grids, expanding across card width in cards/heroes and compact mobile screens, and hugging content for ghost/plain links.
* **Consequences**: Simplifies button markup for authors. Guarantees device-responsive behavior across mobile, tablet, and desktop without manual geometry overrides.

### ADR 015: Single-Line Multi-Action Rows with Flexible Spacers (`...`) and Equal Flex-Grow (`=`)
* **Status**: Accepted
* **Context**: Previously, laying out multiple buttons horizontally (such as split "Cancel / Confirm" dialog bars, centered confirmation buttons, or trailing "Submit" buttons) required nesting standalone actions inside multi-line container blocks (`::: row ... :::` or `::: auto ... :::`). For simple forms and alert cards, this added 4–6 lines of ceremony for just two buttons. Furthermore, authors needed a natural way to express alignment (trailing, centered, or split/space-between) and equal width distribution without exposing CSS layout properties or creating punctuation soup.
* **Decision**: Support standalone single-line multi-action rows governed strictly by **The 3 Golden Rules**:
  1. **Rule 1 (Standalone Lines Only)**: The action row tokenizer activates strictly on lines consisting solely of action items, spacer symbols (`...`), equal-grow operators (`=`), and optional whitespace. It never intercepts inline links or ellipses within standard prose paragraphs, blockquotes, lists, or tables.
  2. **Rule 2 (Tiny, Intuitive Symbol Set)**: Restrict layout operators to two intuitive symbols:
     - `...` (Three dots / ellipsis): Flexible spacer (`Spacer(minLength: 0)`). Used for split rows (`[Cancel]{ghost} ... [Confirm]{primary}`), centered buttons (`... [Yes] [No] ...`), and trailing alignment (`... [Submit]{primary}`).
     - `=` (Equal sign): Equal flex-grow (`::: auto` Option B flex-grow). Spans actions 50/50 across container width (`[Decline] = [Accept]`).
  3. **Rule 3 (Simplified Style Shorthands)**: Action styles can be authored directly within `{}` without the `style:` prefix (e.g. `{primary}`, `{secondary}`, `{ghost}`, `{destructive}`, `{plain}`).
* **Consequences**: Drastically reduces authoring boilerplate for button bars and modal footers. Keeps Markdown clean and legible while generating native SwiftUI `HStack` rows with `Spacer(minLength: 0)` and `AdaptiveFlexLayout` containers under the hood.

### ADR 016: Metric KPI Cards with Delta Indicators (`### $128k {+14.2%}`)
* **Status**: Accepted
* **Context**: Modern dashboards (e.g. Stripe, Datadog, Apple Health, Shopify) prominently feature Key Performance Indicator (KPI) cards that display a large metric numeral alongside a trend / delta pill (e.g. `↑ +14.2%` green, `↓ -1.4%` red, `→ 0.0%` neutral), a descriptive title, and a comparison period. Previously, constructing this in Markdown required heavy multi-column tables, raw HTML spans, or custom view injection. Authors needed a lightweight, intuitive shorthand to express metric KPI values and their deltas naturally.
* **Decision**: Extend ATX headings with inline attribute braces (`### <numeral> {<delta> [sentiment] [modifiers]}`) governed strictly by **The 3 Golden Rules**:
  1. **Rule 1 (Standalone Heading Lines Only)**: The metric delta parser activates strictly on standard Markdown heading lines (`#`, `##`, `###`). Body paragraphs containing expressions like `{+10%}` are completely untouched.
  2. **Rule 2 (Tiny, Intuitive Symbols)**: Recognizes standard math and direction symbols directly inside `{}`:
     - Positive growth: `{+14.2%}` or `{+85}` renders a green `↑ +14.2%` capsule.
     - Negative decline: `{-1.4%}` renders a red `↓ -1.4%` capsule.
     - Neutral / stable: `{neutral}` or `{0.0%}` renders a muted gray `→ 0.0%` capsule.
     - Custom units: Non-percentage values such as `{+85}`, `{-18ms}`, `{+1,240}` are parsed automatically.
  3. **Rule 3 (Clean Attribute Shorthand & Inverted Metrics)**:
     - Inverted metrics: For metrics where lower is better (e.g. churn or latency), appending `good` (e.g. `### 1.18% {-0.4% good}`) inverts sentiment to positive green (`↓ -0.4%`). For metrics where higher is worse (e.g. error rate), appending `bad` (e.g. `### 4.8% {+1.2% bad}`) inverts sentiment to destructive red (`↑ +1.2%`).
     - Period subtitles: `period="vs last month"` automatically renders a muted caption under the metric row.
     - Numeral sizing: `size=large|medium|small` overrides the heading font size while maintaining header hierarchy.
     - Explicit badges: `badge:success|destructive|warning|neutral|info` overrides semantic palette mapping.
     - Accessibility: Delta capsules automatically emit VoiceOver spoken labels ("Increased by 14.2%, vs last month", "Decreased by 0.4%, positive trend").
* **Consequences**: Authors can compose production-grade KPI metric cards in 3 lines inside `::: card` containers (or responsive `::: grid` groups). Maintains full backward compatibility with standard headers and the streaming parser pipeline.

### ADR 017: True Two-Way Bi-Directional Binding via `markdownValueById` and Unified Recursive Tree
* **Status**: Accepted
* **Context**: Previously, MarkdownUI used a one-way inward data injection mechanism (`.markdownExternalData`) that copied external dictionaries into internal `@State` on appear and on change, while output was read exclusively via `onMarkdownActionEvent`. This introduced state duplication, required manual `.onChange` copy loops, caused potential synchronization lag between host `@State` and internal state, and prevented clean controlled-component architecture in SwiftUI.
* **Decision**:
  1. **Unify around `markdownValueById`**: Expose `markdownValueById: Binding<[String: MarkdownVariable]>` as the canonical two-way binding mechanism, eliminating `markdownExternalData` and the separate `MarkdownInputData` entity.
  2. **Single Source of Truth (`effectiveValues`)**: `MarkdownView` dynamically routes mutations to `externalValues` (passed to `init`), `envValues` (passed via `.markdownValueById`), or `$internalValues` (uncontrolled fallback).
  3. **Direct Mutating Pipeline**: `values` computed property uses `nonmutating set` on `effectiveValues.wrappedValue` so triggers (`set:`, `toggle:`, `clear:`), user input bindings, and `setData` write directly into the host's binding without intermediary copies.
  4. **Document Default Merging**: Document `@key(...)` and input defaults merge into the active binding only for missing keys, guaranteeing host-supplied state takes precedence.
  5. **Recursive `MarkdownVariable` Tree**: Extended `MarkdownVariable` with `.object([String: MarkdownVariable])` and `.array([MarkdownVariable])`, enabling full JSON tree structures with subscripts, literal conformances, and ISO 8601 multi-format date parsing.
* **Consequences**: Provides idiomatic SwiftUI ergonomics (`MarkdownView(markdown: doc, values: $state)`). Eliminates state drift, simplifies public API, removes redundant environment keys, and ensures modal sheets and child views automatically share the parent's live state binding.

### ADR 018: Formal A-MDUI Specification & Downstream `md2ui` CLI Separation
* **Status**: Accepted
* **Context**: As the ecosystem expanded to include native Swift (`AMarkdownUI`), web runtimes (`@a-mdui/core`, `@a-mdui/web`, `@a-mdui/react`), and developer command-line tools, there was a risk of conflating the formal dialect specification with individual developer tools or converter utilities.
* **Decision**: 
  1. Standardize on **A-MDUI** ("Application Markdown UI") as the formal normative specification, RFC grammar, AST schema, and core runtime protocol.
  2. Acknowledge **SDMDUI** ("Server-Driven Markdown UI") as the architectural paradigm descriptor for backend-driven document distribution.
  3. Designate `.amdui` as the canonical document file extension, retaining `.mdui` as a fully supported backwards-compatible alias.
  4. Reserve **`md2ui`** strictly as a downstream developer CLI utility binary / package alias (e.g., `npx md2ui preview <file.amdui>`, `npx md2ui check <file.amdui>`, `npx md2ui export <file.amdui>`), keeping the core language standard and AST definitions clean under A-MDUI.
* **Consequences**: Establishes crystal-clear architectural boundaries: A-MDUI is the protocol standard; `md2ui` is the developer workflow tool.

---

## 8. Directory & Source Code Layout

```
Sources/AMarkdownUI/
├── MarkdownView.swift             # Primary SwiftUI entry point (`MarkdownView`)
├── MarkdownStyle.swift            # Default block style, root content container, min/max-width environment keys
├── MarkdownBlockStyle.swift       # Block style environment & configuration
├── MarkdownContainerPadding.swift # Container padding environment key
├── Adaptive/                      # Container layout & responsive engines
│   ├── AdaptiveContainerLayout.swift # AdaptiveVerticalLayout & AdaptiveVStack
│   ├── AdaptiveFlexLayout.swift      # 70% threshold + Option B flex-grow (`::: auto`)
│   └── MarkdownLayoutTraits.swift    # LayoutValueKeys (IgnoreInContainer, Bleed)
├── Entity/                        # Core domain entities, AST structures & validation
│   ├── InternalEntity/                # Internal-only accumulator payloads (footnotes, panels, registry)
│   ├── MarkdownAccordion.swift        # `^^^` accordion item model & style
│   ├── MarkdownAction.swift           # Action buttons, triggers & referencedPanelId
│   ├── MarkdownConditional.swift      # `|||` conditional block model
│   ├── MarkdownGroup.swift            # Groups, layouts & style archetypes
│   ├── MarkdownInput.swift            # Form input controls, types & notesPanelId
│   ├── MarkdownPanel.swift            # `>>>` sheet/page panel definitions
│   ├── MarkdownRule.swift             # Validation rule model
│   ├── MarkdownRuleExpr.swift         # Rule/conditional expression AST (see §5.3)
│   ├── MarkdownVariable.swift         # Variable storage, JSON flattening, conversions
│   ├── MarkdownVariable+Bindings.swift # SwiftUI Binding adapters over MarkdownVariable
│   ├── MarkdownImageAttributes.swift  # `{style:… size:… width:…}` image attribute parsing
│   ├── MarkdownMetricDelta.swift      # Metric KPI trend & delta indicator model
│   └── MarkdownBlockType.swift        # Block classifiers & style targets
├── Environment/                   # SwiftUI environment plumbing
│   ├── EnvironmentValues + extension.swift # Custom environment key declarations
│   └── MarkdownLayoutContext.swift   # Enclosing layout environment context (vertical/row/grid/…)
├── Event/                         # Public event types
│   ├── MarkdownActionEvent.swift     # Action/trigger event payload
│   └── MarkdownTelemetricEvent.swift # `.onMarkdownTelemetricEvent` payload
├── Palette/                       # Theming primitives
│   ├── MarkdownColorPalette.swift    # Named color resolution
│   ├── MarkdownFontPalette.swift     # Named font resolution
│   ├── MarkdownBackgroundPalette.swift
│   └── MarkdownSizePalette.swift
├── Parser/                        # SAX streaming parser & line/inline handlers
│   ├── SAXDelegate/                   # Per-block accumulator handlers + `MarkdownUIAccumulator`
│   ├── MarkdownSAXParser.swift        # Streaming parser core
│   ├── MarkdownHandlerRegistry.swift  # Priority-ordered handler registry
│   ├── MarkdownLineHandler.swift      # Line handler protocol and lifecycle
│   ├── MarkdownInlineHandler.swift    # Inline token parsing protocol
│   ├── MarkdownRuleExprParser.swift   # Compiles `fails-if:` / `|||` expressions into `MarkdownRuleExpr`
│   ├── ActionLinkHandler.swift        # Standalone action link handler ([Label](action:...){...})
│   └── *Handler.swift                 # Individual block & inline handlers (List, Table, Accordion, Panel, Interpolation, etc.)

├── Style/                         # SwiftUI view modifiers & per-block/per-widget styling
│   ├── MarkdownStyleIdentifier.swift  # Namespaced style identifier resolution (`[namespace:]name`, wildcards)
│   ├── MarkdownCustomBody.swift       # Unified custom body container
│   ├── MarkdownGroupConfiguration.swift  # Custom group configuration & registry
│   ├── MarkdownActionConfiguration.swift # Custom action configuration & registry
│   ├── MarkdownInputConfiguration.swift  # Custom input configuration & registry
│   ├── MarkdownGroupStyle.swift       # Semantic group container styles & themes (card, hero, grid, auto, flow, row…)
│   ├── MarkdownRootBorderStyle.swift  # Root document border/frame chrome
│   ├── MarkdownAccordionStyle.swift   # Collapsible disclosure styling
│   ├── MarkdownSheetStyle.swift / MarkdownPageStyle.swift # `>>>` panel presentation chrome (modal sheet / pushed page)
│   ├── MarkdownButtonStyle.swift      # `!!!` action button chrome (primary/secondary/ghost/destructive/plain)
│   ├── MarkdownCarouselStyle.swift    # `::: carousel` card chrome
│   ├── MarkdownTableStyle.swift       # Pipe table rendering
│   ├── MarkdownTextFieldStyle.swift / MarkdownTextAreaModifier.swift / MarkdownToggleModifier.swift /
│   │   MarkdownSliderModifier.swift / MarkdownDatePickerModifier.swift / MarkdownSelectionsStyle.swift /
│   │   MarkdownSingleSelectionStyle.swift # Per-widget `???` input chrome
│   └── MarkdownHeaderStyle.swift / MarkdownMetricStyle.swift / MarkdownParagraphStyle.swift /
│       MarkdownBlockquoteStyle.swift / MarkdownCodeBlockStyle.swift / MarkdownListBlockStyle.swift /
│       MarkdownListItemStyle.swift / MarkdownFootnoteStyle.swift / MarkdownImageStyle.swift # Per-block-type default styling
├── UI/                            # Public SwiftUI block/element renderers
│   ├── MarkdownBlockView.swift        # Block dispatcher and layout binder
│   ├── MarkdownMetricView.swift       # Metric KPI card header & delta capsule badge view
│   ├── MarkdownActionView.swift       # Action button renderer
│   ├── MarkdownInputView.swift        # Form input renderer
│   ├── MarkdownAccordionView.swift    # Accordion renderer
│   ├── MarkdownConditionalView.swift  # `|||` conditional block renderer
│   ├── MarkdownTableView.swift        # Pipe table renderer
│   ├── MarkdownTextView.swift         # Inline-rich text renderer (interpolation, custom styles, footnotes…)
│   ├── MarkdownImageView.swift        # Block image renderer
│   ├── MarkdownListBlockView.swift    # Ordered/unordered list renderer
│   ├── MarkdownGridLayout.swift       # `::: grid` responsive grid layout
│   ├── MarkdownFlowLayout.swift       # `::: flow` wrapping chip layout
│   └── MarkdownCarouselContainer.swift / MarkdownCarouselLayout.swift # `::: carousel` swipeable layout
└── Utility/
    └── ImageLuminanceAnalyzer.swift   # Background-image contrast scrim analysis
```

