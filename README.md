# AMarkdownUI (A-MDUI)

A high-performance SwiftUI package and native runtime for **A-MDUI** ("Application Markdown UI", powering Server-Driven UI / SDMDUI architectures). Features a SAX-style streaming parser, reactive two-way state bindings, autonomous responsive layouts (`.amdui` / `.mdui`), and a fully composable, environment-based styling system.

- **Formal Specification**: [RFC.md](https://github.com/anandsankarank/MD2UI/blob/main/spec/RFC.md)
- **Syntax & Authoring Reference**: [Syntax.md](https://github.com/anandsankarank/MD2UI/blob/main/spec/Syntax.md)
- **Internal Architecture & ADRs**: [ARCHITECTURE.md](ARCHITECTURE.md)

---

## Installation (Public Beta `0.1.0-beta.1`)

Add the package via **File → Add Package Dependencies** in Xcode and enter the repository URL, or add it to your `Package.swift`:

```swift
.package(url: "https://github.com/anandsankarank/md2ui-swift.git", exact: "0.1.0-beta.1"),
```

Requires **Swift 6.3** (iOS 16+ / macOS 13+).

---

## Basic Usage

```swift
import AMarkdownUI
import SwiftUI

struct ContentView: View {
    var body: some View {
        ScrollView {
            MarkdownView(markdown: """
            # Hello, MarkdownUI
            This is a **bold** and *italic* paragraph.
            """)
            .markdownPadding()
        }
    }
}
```

For the full syntax reference see [SYNTAX.md](SYNTAX.md).

---

## Two-Way Data Binding & Host State Management

`MarkdownView` supports first-class **two-way bi-directional data binding** through `markdownValueById: Binding<[String: MarkdownVariable]>`, supporting both **Controlled** and **Uncontrolled** component paradigms:

### 1. Controlled Component (Host Manages State)
Pass a two-way binding to `MarkdownView` or use the `.markdownValueById` view modifier. Host state is the single source of truth:
- User typing in form inputs immediately updates the host's `@State` variable.
- Document action triggers (`set:`, `toggle:`, `clear:`) and async `setData` callbacks directly mutate the host state in real time.
- Changes made by the host application outside `MarkdownView` immediately update rendered text interpolations (`{{key}}`), conditional views (`|||`), form fields, and action buttons.

```swift
struct OrderView: View {
    @State private var orderData: [String: MarkdownVariable] = [
        "orderState": "ready",
        "receipt": [
            "id": "REC-9421",
            "total": "$49.00"
        ]
    ]

    var body: some View {
        ScrollView {
            // Option A: Initializer parameter
            MarkdownView(markdown: orderDoc, values: $orderData)
                .markdownPadding()

            // Option B: View modifier (equivalent)
            // MarkdownView(markdown: orderDoc)
            //     .markdownValueById($orderData)
        }
    }
}
```

> **Safe Default Merging**: When a document contains `@key(val)` defaults or form input defaults, host-supplied values always take precedence. If a key is not present in the host's dictionary, the document default is merged into the host binding, making it inspectable by the host.

### 2. Uncontrolled Component (Self-Contained)
If no external binding is provided, `MarkdownView` manages state internally using private `@State`:

```swift
MarkdownView(markdown: document)
```

### 3. Static Data Injection
For read-only or static data, pass a dictionary directly to `.markdownValueById(...)`:

```swift
MarkdownView(markdown: document)
    .markdownValueById([
        "userName": "Alice",
        "userRole": "Admin"
    ])
```

---

## Key Capabilities

- **Streaming SAX-Style Parser**: High-performance streaming parser emitting start/end events with stateless block accumulators.
- **Author-Centric Ergonomics & Shorthands**: Direct container archetypes (`::: card`, `::: row`, `:::`) without dummy IDs, standalone action buttons (`[Buy](action:order){primary}`), single-line form inputs (`??? email "Email"`), and reusable panel ID view delegation (`[>>>proCard](action:upgrade)`).
- **Pure Semantic Layout Groups (`:::`)**: Cross-platform canonical naming (`row`, `column`, `flow`, `grid`, `carousel`, `auto`, `card`, `hero`, `plain`, `spacer`) with zero shorthand aliases (`col`, `horizontal`, `vertical`, etc. removed for 1:1 cross-platform parity).
- **Adaptive Auto-Flex Layout**: Dynamic container-aware flex layout (`style: auto`) that partitions content with a 70% width threshold rule and Option B (Flex-Grow) space distribution. Items exceeding 70% of available width claim full rows, while smaller items share rows side-by-side and flex-grow evenly, gracefully adapting between iPhone and iPad without raw layout parameters in Markdown.
- **Autonomous Grid Layout**: Multi-column grid (`style: grid`) that automatically calculates responsive column counts based on container width (min cell width 160pt) and applies dynamic per-row equal heights without manual layout configuration.
- **Smart Adaptive Carousel**: Swipeable peeking cards (`style: carousel`) with interactive page indicator dots, navigation chevrons, auto-scroll, and content-aware landscape sizing (seamless 50/50 two-card split with zero dead space, multi-card peek for 3+ items).
- **Interactive Forms & Controls**: Buttons (`!!!`), single/multi-line text inputs, switches, sliders, date pickers, checkboxes, and radio selections (`???`).
- **Validation Rules & Actions**: Declarative validation rules (`///`) with unified rule expression AST, multiple action triggers (`trigger: submit:...`, `open-url:...`, `open-panel:...`), and async submission callbacks.
- **Reactive State & Interpolation**: Inline variable substitution (`{{key|fallback|format}}`), conditional view zones (`||| condition ... |||`), structured JSON datasets (`@name([ ... ])`), and templated loops (`~~~ dataset as alias`).
- **Rich Presentation Elements**: GitHub-style pipe tables with text alignment, blockquotes (`>`), numbered footnotes / citations (`[^1]`), full-bleed dividers (`===`), accordions (`^^^`), and standalone images with custom dimensions and container bleed.
- **Paragraph Optimal Reading Measure**: Automatically clamps paragraph line length to 65–75 characters per line (default max 720pt) on wide iPad and Mac screens to prevent eye-tracking fatigue, configurable via `.markdownMaxParagraphWidth` or custom `.markdownBlockStyle(.paragraph)`.
- **Adaptive Form Input Sizing**: Form inputs automatically adapt to Apple Human Interface Guidelines for forms on wide screens, clamping to an optimal measure of 540pt (Apple iPad modal form sheet standard) in vertical and auto layouts to prevent stretched controls, with global tuning via `.markdownMaxInputWidth` and container layout control.
- **Composable Styling System**: Environment-driven styling with `.markdownGroupTheme`, `.markdownBlockStyle`, and centralized palettes for colors, gradients, typography, and geometry scale tokens.

---

## Author-Centric Syntax & Ergonomics

MarkdownUI provides concise shorthand syntax designed for human authors, content systems, and LLM generation:

### 1. Direct Container Archetypes (`:::`)
Open containers directly using canonical style names—no dummy IDs or `style: ...` / `---` header boilerplate required:

```markdown
<!-- Direct Card Container -->
::: card
### Starter Plan
Everything you need to launch your product.
:::

<!-- Horizontal Button Row -->
::: row
[Cancel](action:cancel){ghost}
[Confirm](action:confirm){primary}
:::

<!-- Anonymous Plain Container (Defaults to transparent .plain stack) -->
:::
Item A
Item B
:::
```

> **No Manual Layout Knobs**: MarkdownUI group syntax intentionally does not support `spacing` or `columns` attributes. Layouts automatically allocate optimal spacing and column counts based on container width and child content measures.

### 2. Standalone Action Buttons & Inline Action Links
Write standalone action buttons with native SwiftUI capsule styling or inline triggers inside paragraphs and tables:

```markdown
<!-- Standalone Action Button with Attributes -->
[Complete Purchase →](action:submitOrder){primary confirm:"Confirm order?"}

<!-- Action with Named Panel View Reference -->
[>>>proTierCard](action:selectPlan)

<!-- Inline Action Links within Sentences -->
Click [Save Draft](action:saveDraft){ghost} or [Submit](action:submitOrder){primary} to proceed.
```

> **Autonomous Action Sizing**: MarkdownUI action syntax intentionally does not require manual width flags (`full`). Actions automatically allocate optimal widths based on context: hugging content in rows and flows, filling columns in grids, expanding to full container width in cards and mobile views, and hugging content for ghost/plain links.

**Supported Action URL Schemes:**
- `action:<name>` / `event:<name>` — Fires telemetric event
- `open-panel:<id>` / `panel:<id>` — Presents named sheet/modal panel
- `set:<key>=<val>` — Sets reactive state key-value
- `toggle:<key>` — Toggles state boolean (`"true"` / `"false"`)
- `clear:<key>` — Clears reactive state key
- `submit:<formId>` / `submit` — Runs form validation and submits

### 3. Single-Line Form Controls (`???`)
Declare clean form controls in a single line:

```markdown
??? email "Work Email" placeholder:"you@company.com"
??? userEmail: email "Work Email"
??? password "Create Password" secure notes:>>>passwordRules
??? toggle "Enable Notifications" default:true
??? slider "Volume" min:0 max:100 step:5 default:50
??? textarea "Comments" lines:4 placeholder:"Your feedback"
??? datepicker "Event Date" style:graphical
```

### 4. Rich View Delegation via Panel IDs (`>>>panelId`)
Define rich SwiftUI layouts once as a panel and reference them inside actions or input helper notes:

```markdown
>>> passwordRules
Your password must contain at least 8 characters and one symbol.
>>>

??? password "New Password" secure notes:>>>passwordRules
```

---

## Customisation

All modifiers propagate through the SwiftUI environment and can be applied at any level of the view hierarchy.

---

### Block Style

Use `.markdownBlockStyle` to override the rendering of any block. Return `nil` to fall through to the default.

```swift
MarkdownView(markdown: text)
    .markdownBlockStyle { config in
        switch config.type {
        case .header(let level):
            return AnyView(config.content.font(level == 1 ? .largeTitle : .title))
        case .codeBlock(let language):
            return AnyView(
                config.content
                    .font(.system(.caption, design: .monospaced))
                    .markdownPadding(8)
                    .background(Color.black.opacity(0.85))
                    .foregroundStyle(.green)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            )
        default:
            return nil
        }
    }
```

Overrides compose — a child override is tried first, then the parent's, then the library default.

You can also target a specific block kind and style directly without handling a `switch` statement:

```swift
MarkdownView(markdown: text)
    // Target all blockquotes:
    .markdownBlockStyle(.blockquote) { config in
        HStack(spacing: 12) {
            Rectangle().fill(Color.accentColor).frame(width: 4)
            config.content.italic()
        }
    }
    // Target a specific style archetype or custom style:
    .markdownBlockStyle(.group, style: .custom("promoCard")) { config in
        VStack(spacing: 16) { config.content }
            .padding(16)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    // Target a specific action style:
    .markdownBlockStyle(.action, style: .primary) { config in
        config.content
            .buttonStyle(.borderedProminent)
    }
```

The `style` parameter is typed as `MarkdownBlockStyleTarget` (or `MarkdownBlockStyle.Target`), which supports:
- `.custom(String)` (e.g. `.custom("promoCard")`)
- Semantic style archetypes (`.card`, `.hero`, `.carousel`, `.grid`, `.row`, `.column`, `.flow`, `.primary`, `.secondary`, `.ghost`, `.destructive`, etc.)
- Direct conversion from component style enums (`MarkdownGroup.Style`, `MarkdownAction.ActionStyle`, `MarkdownInput.InputStyle`, etc.)
- String literals via `ExpressibleByStringLiteral` (e.g. `style: "promoCard"`)

---

#### `MarkdownBlockConfiguration`

| Property | Type | Description |
| -------- | ---- | ----------- |
| `content` | `AnyView` | The raw content view for this block (text, cells, nested blocks) |
| `type` | `MarkdownBlockType` | The block kind and all associated metadata |
| `children` | `AnyView?` | Nested sub-list view — non-nil only for `.listItem` blocks that have children |

---

#### `MarkdownBlockType` & `MarkdownBlockKind`

`MarkdownBlockType` represents the active block with full associated metadata. `config.type.kind` exposes its `MarkdownBlockKind` (enum of all 27 block categories without payload), `config.type.styleName` extracts the raw style identifier when applicable, and `config.type.styleTarget` returns the strongly-typed `MarkdownBlockStyleTarget?`.

| Case | Associated values | Description |
| ---- | ----------------- | ----------- |
| `.content` | — | Root document container |
| `.header(level:)` | `level: Int` (1–6) | Heading |
| `.paragraph` | — | Paragraph |
| `.unorderedList` | — | Unordered list outer container |
| `.orderedList` | — | Ordered list outer container |
| `.listBlock(_:)` | `MarkdownListBlockType` (`.unordered` / `.ordered`) | Inner list layout block wrapping list items |
| `.listItem(depth:index:)` | `depth: Int`, `index: Int?` (`nil` = unordered) | Single list item; `config.children` carries any nested sub-list |
| `.table` | — | Table outer container |
| `.tableRow(isHeader:row:)` | `isHeader: Bool`, `row: Int` (0 = header row) | A full table row; `config.content` is the laid-out `HStack` of cells |
| `.tableCell(isHeader:row:column:totalRows:totalColumns:alignment:)` | `isHeader: Bool`, `row: Int`, `column: Int`, `totalRows: Int`, `totalColumns: Int`, `alignment: TextAlignment` | A single table cell; `alignment` reflects the column's `:---` / `---:` / `:---:` separator marker |
| `.codeBlock(language:)` | `language: String?` | Fenced code block |
| `.divider` | — | Standard horizontal rule (`---` on its own line, respects container padding) |
| `.dividerFull` | — | Full-bleed horizontal rule (`===` on its own line, extends edge-to-edge past container padding) |
| `.blockquote` | — | Blockquote container (`>` lines) |
| `.group(_:)` | `MarkdownGroup` | Fenced layout group (`:::`) — see `MarkdownGroup` below |
| `.button(style:full:)` | `style: MarkdownAction.ActionStyle`, `full: Bool` | Button element (`!!!`) — see `MarkdownAction` below |
| `.inputField(style:full:)` | `style: MarkdownInput.InputStyle`, `full: Bool` | Single-line text field (`???` with `typeOf: text`) |
| `.inputArea(placeHolder:rows:full:style:)` | `placeHolder: String?`, `rows: Int`, `full: Bool`, `style: MarkdownInput.InputStyle` | Multi-line textarea (`???` with `typeOf: textarea`) |
| `.toggle(style:full:)` | `style: MarkdownInput.InputStyle`, `full: Bool` | Boolean toggle switch (`???` with `typeOf: toggle`) |
| `.slider(style:full:config:)` | `style: MarkdownInput.InputStyle`, `full: Bool`, `config: SliderConfig` | Range slider (`???` with `typeOf: slider`) — see `SliderConfig` below |
| `.datePicker(style:config:full:)` | `style: MarkdownInput.InputStyle`, `config: DatePickerConfig`, `full: Bool` | Date/time picker (`???` with `typeOf: datepicker`) — see `DatePickerConfig` below |
| `.selections(style:full:)` | `style: MarkdownInput.SelectionsStyle`, `full: Bool` | Checkbox input element (`???` with `typeOf: selections`) — see `MarkdownInput` below |
| `.singleSelection(style:full:)` | `style: MarkdownInput.SingleSelectionStyle`, `full: Bool` | Radio input element (`???` with `typeOf: singleSelection`) — see `MarkdownInput` below |
| `.panel(_:)` | `MarkdownPanel` | Panel definition (`>>>`) — see `MarkdownPanel` below |
| `.footnote(title:)` | `title: String` | Footnote definition rendered at the bottom of the document |
| `.image(alt:url:attributes:)` | `alt: String`, `url: String`, `attributes: MarkdownImageAttributes` | Standalone block image (`![alt](url)` or `![alt](url){…}` on its own line) |
| `.accordion(style:)` | `style: MarkdownAccordion.Style` | Expandable accordion item (`^^^` fence) — see `MarkdownAccordion` below |

**`MarkdownListBlockType`**

| Case | Description |
| ---- | ----------- |
| `.unordered` | Bulleted list block |
| `.ordered` | Numbered list block |

**`MarkdownGroup` properties**

| Property | Type | Values | Description |
| -------- | ---- | ------ | ----------- |
| `style` | `MarkdownGroup.Style` | `.card`, `.positiveCard`, `.negativeCard`, `.neutralCard`, `.hero`, `.carousel`, `.grid`, `.auto`, `.row`, `.column`, `.flow`, `.plain`, `.spacer`, `.custom(name: String, attributes: [String: String])` | Semantic style archetype declaring presentation and layout engine |
| `bgImage` | `String?` | URL string | Optional background image URL rendered behind the group |
| `attributes` | `[String: String]` | Key-value pairs | All dynamic properties declared in the group header before `---` |
| `body` | `MarkdownCustomBody` | Unified body container | Structured inner body providing accessors for raw text, lines, key-values, CSV rows, and JSON |

**`MarkdownGroup.Layout` cases:**
- `.column`: Vertical stack layout (`VStack`) — **default**
- `.row`: Horizontal row layout (`HStack`) with configurable `verticalAlignment`
- `.flow`: Flexible wrapping chip flow (`MarkdownFlowLayout`)
- `.grid`: Responsive auto-fitting multi-column grid with dynamic equal-height rows (`MarkdownGridLayout`)
- `.carousel`: Content-aware swipeable carousel with page indicators and native peeking (`MarkdownCarouselContainer`)
- `.auto`: Adaptive container-aware flex layout with 70% width threshold and Option B flex-grow (`AdaptiveFlexLayout`)
- `.custom(String)`: Bespoke layout engine identifier

**Semantic Style Archetypes:**
- **Layout Containers**: `.row` (horizontal `HStack`), `.column` (vertical `VStack`), `.flow` (wrapping chip flow), `.grid` (responsive auto-fit grid), `.carousel` (swipeable peeking cards), `.auto` (adaptive flex layout with 70% threshold + Option B flex-grow).
- **Styled Cards**: `.card` (standard card container), `.positiveCard` (success tint card), `.negativeCard` (danger tint card), `.neutralCard` (muted tint card), `.hero` (full-bleed hero banner).
- **Transparent Wrappers**: `.plain` (unadorned default fallback), `.spacer` (expandable space filler).
- **Custom**: `.custom(name:attributes:)` (namespaced custom style archetype configured via `.registerMarkdownGroupStyle` or `.markdownGroupTheme`).

> **Zero Aliases**: In order to ensure strict cross-platform consistency and predictable behavior, MarkdownUI enforces a strict 1:1 mapping for all canonical layout and style names (`row`, `column`, `flow`, `grid`, `carousel`, `auto`, etc.). Legacy shorthand aliases like `col`, `horizontal`, `vertical`, and `tags` are not recognized.

**`MarkdownAction` properties** *(buttons only)*

| Property | Type | Description |
| -------- | ---- | ----------- |
| `id` | `String` | Unique element identifier (from the `!!!` opening line) |
| `triggers` | `[MarkdownAction.ActionTrigger]` | All triggers fired in order when the button is tapped. Populated by repeating the `trigger:` attribute line. Defaults to `[.event(name: "\(id)Tapped")]` when no `trigger:` line is specified — see `MarkdownActionTrigger` table below |
| `style` | `MarkdownAction.ActionStyle` | `.primary`, `.secondary` (default), `.ghost`, `.destructive`, `.plain`, `.custom(name: String, attributes: [String: String])` |
| `full` | `Bool` | Legacy property; action button width is determined autonomously by the layout engine based on container context |
| `attributes` | `[String: String]` | Dynamic key-value properties declared in the action header before `---` |
| `body` | `MarkdownCustomBody` | Structured inner content declared between `---` and `!!!` |

**`MarkdownInput` properties** *(all input elements)*

`MarkdownInput` is the **definition** of the element — parse-time, immutable. Validation rules are not stored on the input; they are declared separately with `///` and mapped via the `fields:` attribute.

| Property | Type | Description |
| -------- | ---- | ----------- |
| `id` | `String` | Unique element identifier (from the `??? id` opening line) — used as the key in the form submission values dictionary |
| `typeOf` | `MarkdownInput.InputType` | The widget type and its configuration — see below |
| `label` | `String?` | The `label:` attribute value, injected into the input's chrome modifier via environment |
| `style` | `MarkdownInput.InputStyle` | `.default`, `.custom(name: String, attributes: [String: String])` |
| `isDisabled` | `Bool` | `true` when `disabled: true` is set — prevents interaction |
| `attributes` | `[String: String]` | Dynamic key-value properties declared in the input header before `---` |
| `body` | `MarkdownCustomBody` | Structured inner notes / payload declared between `---` and `???` |

**`MarkdownInput.InputType` cases**

| Case | Config type | Widget |
| ---- | ----------- | ------ |
| `.text(TextConfig)` | `TextConfig` | Single-line text field or multi-line textarea, depending on `TextConfig.widget` |
| `.slider(SliderConfig)` | `SliderConfig` | Range slider |
| `.toggle(ToggleConfig)` | `ToggleConfig` | Boolean on/off switch |
| `.datePicker(DatePickerConfig)` | `DatePickerConfig` | System date and/or time picker |
| `.selections(group: String, style: SelectionsStyle)` | — | Checkbox — toggled on and off |
| `.singleSelection(group: String, style: SingleSelectionStyle)` | — | Radio — mutually exclusive within the group |

**`TextConfig` properties**

| Property | Type | Description |
| -------- | ---- | ----------- |
| `valueType` | `TextConfig.ValueType` | `.string` · `.email` · `.phone` · `.number` · `.decimal` — controls the iOS keyboard type |
| `widget` | `TextConfig.Widget` | `.text` (single-line) or `.textarea(lines: Int)` (multi-line) |
| `placeholder` | `String?` | Placeholder text shown when the field is empty |
| `isSecure` | `Bool` | `true` = rendered as a `SecureField` (password masking) — set via `type: password` in markdown |

**`SliderConfig` properties**

| Property | Type | Description |
| -------- | ---- | ----------- |
| `min` | `Double` | Minimum slider value |
| `max` | `Double` | Maximum slider value |
| `step` | `Double` | Step increment (`1.0` default; `0.1` when `type: decimal`) |
| `labels` | `[SliderLabel]?` | Optional tick-mark labels — each has `position: Double?` and `text: String` |

**`DatePickerConfig` properties**

| Property | Type | Description |
| -------- | ---- | ----------- |
| `minDate` | `Date?` | Earliest selectable date — from `min:` attribute (`today` or ISO 8601) |
| `maxDate` | `Date?` | Latest selectable date — from `max:` attribute |
| `style` | `DatePickerConfig.Style` | `.date` · `.time` · `.datetime` |
| `outputFormat` | `String?` | `DateFormatter` format string (e.g. `yyyy-MM-dd`). When set, the selected date is stored in `conditionState` as a formatted string instead of a `Date`. |

**`MarkdownInputChange`** *(carried by `.inputChanged` telemetric event)*

| Case | Fired by |
| ---- | -------- |
| `.selected` | `selections` (checked) and `singleSelection` (chosen) |
| `.deselected` | `selections` only (unchecked) — `singleSelection` never fires this |

> Text fields, textareas, sliders, toggles, and date pickers update their values directly in internal state. Their values are available in the form submission payload via `.onMarkdownActionEvent` and in `conditionState` for conditional view expressions.

**`MarkdownPanel` properties**

| Property | Type | Description |
| -------- | ---- | ----------- |
| `id` | `String` | Identifier used in `trigger: open-panel:id` |
| `title` | `String?` | Navigation bar title when the panel is presented as a sheet |
| `displayMode` | `MarkdownPanel.DisplayMode` | `.sheet` (default) or `.page` |

**`MarkdownAccordion` properties** *(accordion items)*

| Property | Type | Description |
| -------- | ---- | ----------- |
| `id` | `String` | Unique element identifier (from the `^^^ id` opening line) |
| `initiallyOpen` | `Bool` | `true` when ` open` was appended to the opening line |
| `style` | `MarkdownAccordion.Style` | The toggle chrome — `.chevron`, `.showMore`, or `.custom(String)` |
| `defaultView` | `[ParsedBlockType]` | Content always visible; the tap target in chevron style |
| `expandedView` | `[ParsedBlockType]` | Content revealed when expanded |

**`MarkdownAccordion.Style` cases:**

| Case | Description |
| ---- | ----------- |
| `.chevron` | Rotating chevron header — **default** |
| `.showMore` | "Show more / Show less" text button below the default view content |
| `.custom(String)` | No built-in chrome; the associated string carries the raw `style:` value for custom rendering |

---

### Conditional Views

Conditional views (`|||` fences) are **transparent containers** — they are not exposed as a `MarkdownBlockType` and have no style point. The library evaluates the condition expression at render time and shows the appropriate zone without any intervening wrapper view.

**State dictionary (`values`)**

`MarkdownView` maintains a live `[String: MarkdownVariable]` state tree. In Controlled mode, it binds directly to the host application's `@State` via `markdownValueById`. In Uncontrolled mode, it operates on internal state. It is updated in real time from:

| Source | Entry added / updated |
| ------ | --------------------- |
| Host `@State` Binding | Initial values passed via `init(markdown:values:)` or `.markdownValueById(...)` (takes precedence) |
| `@key(value)` data variables | Document defaults parsed as `.string`, `.number`, `.bool`, `.date`, `.array`, or `.object` |
| `???` form inputs | Text fields, toggles, sliders, date pickers, single and multi-selection groups |
| `set:` / `toggle:` / `clear:` action triggers | Direct mutation of state keys via buttons and action links |
| `setData` callback | Programmatic writeback from `onMarkdownActionEvent` async submission handlers |

**`MarkdownConditional` properties** *(the parsed entity)*

| Property | Type | Description |
| -------- | ---- | ----------- |
| `id` | `String` | Auto-generated UUID assigned at parse time |
| `expr` | `MarkdownRuleExpr` | Parsed condition AST — the same expression type used by `///` rule `fails-if:` expressions |
| `trueView` | `[ParsedBlockType]` | Blocks rendered when the expression is `true` |
| `falseView` | `[ParsedBlockType]` | Blocks rendered when the expression is `false`; empty when no `else:` zone is present |

Conditional view expressions use `MarkdownRuleExpr` — the unified AST shared with form validation rules. The full operator set (`field=value`, `field=[a,b]`, `&&`, `||`, `!`, numeric comparisons, count operators, regex, cross-field equality) is available. See the **Condition expression syntax** table in SYNTAX.md.

**Cross-field operators** compare two fields in the state dictionary against each other rather than against a literal value:

| Syntax | `fails-if:` / condition fires when |
| ------ | ---------------------------------- |
| `field=@other` | `field` and `other` have the same string value |
| `field!=@other` | `field` and `other` have different string values |

```
/// passwordMismatch
message: Passwords do not match.
fails-if: confirm!=@password
```

Missing fields coerce to the empty string `""` for the comparison, so `fails-if: confirm!=@password` fires when the confirm field is empty but password is not.

---

### Variable Interpolation

Inline `{{key}}` tokens in paragraph and header text are resolved against `conditionState` at render time. They live in the same `[String: MarkdownVariable]` dictionary as conditional view expressions.

**Token syntax:**

| Syntax | Resolves to |
| ------ | ----------- |
| `{{key}}` | Value of `key`; falls back to the literal key name when absent |
| `{{key\|fallback}}` | Fallback string when `key` is absent or empty |
| `{{key\|\|format}}` | Value of `key` with a format modifier applied |
| `{{key\|fallback\|format}}` | Fallback (unformatted) when absent; formatted value when present |
| `\{{key}}` | Escaped — emits literal `{` and renders the rest as plain text |

Format modifiers are only applied when the key resolves to a value in state. Fallback strings and the key name (used when both key and fallback are absent) are returned as-is.

**Inline style suffix** (appended to the last segment after a `:`):

| Syntax | Effect |
| ------ | ------ |
| `{{key:.bold}}` | Resolved text rendered with the `.bold` font style |
| `{{key:.bold,red}}` | Resolved text rendered bold and in red |
| `{{key\|fallback:.bold}}` | Style applied whether key or fallback is used |

The style suffix requires the content after `:` to start with `.` (font modifier prefix) followed by optional `,colorName` parts.

**Format modifiers:**

| Modifier | Input | Output example |
| -------- | ----- | -------------- |
| `phone` | `"5551234567"` | `"(555) 123-4567"` |
| `uppercase` | `"hello"` | `"HELLO"` |
| `lowercase` | `"SWIFT"` | `"swift"` |
| `capitalize` | `"hello world"` | `"Hello World"` |
| `list` | `.array(["a", "b"])` | `"a, b"` — comma-separated list |
| `number` | `.number(1234567)` | `"1,234,567"` (locale-formatted) |
| `currency` | `.number(9.99)` | `"$9.99"` (locale-formatted) |
| `percent` | `.number(0.85)` | `"85%"` (locale-formatted) |
| `date` | `.date(…)` | Medium date style, no time |
| `date-short` | `.date(…)` | Short date style |
| `date-long` | `.date(…)` | Long date style |
| `date-time` | `.date(…)` | Medium date + short time |
| `(###) ###-####` | `"8005551234"` | `"(800) 555-1234"` — custom digit mask: `#` = one digit, all other characters are literals |

**`markdownVariableState` environment key**

`EnvironmentValues.markdownVariableState: [String: MarkdownVariable]` — the live state dictionary injected into the view tree by `MarkdownView`. Read it from a custom `markdownBlockStyle` override or child view to access the same variables that drive interpolation and conditionals:

```swift
struct CustomBadge: View {
    @Environment(\.markdownVariableState) private var state

    var body: some View {
        if case .string(let name) = state["userName"] {
            Text("Hello, \(name)")
        }
    }
}
```

**`resolvingInterpolations(state:)` API**

Both `AttributedString` and `String` expose this method for resolving `{{key}}` tokens outside the library's rendering pipeline. `AttributedString.resolvingInterpolations` only processes runs tagged with an interpolation attribute (i.e. tokens emitted by the parser); `String.resolvingInterpolations` scans plain text — use the latter for URL templates.

```swift
// Resolve an AttributedString produced by the parser (e.g. a table cell)
let resolved = cellAttributedString.resolvingInterpolations(state: variableState)

// Resolve a URL template string
let url = "https://api.example.com/users/{{userId}}/posts"
    .resolvingInterpolations(state: ["userId": .string("42")])
// → "https://api.example.com/users/42/posts"
```

**`MarkdownVariable` cases**

`MarkdownVariable` is a recursive tree enum with Swift literal conformances (`ExpressibleByDictionaryLiteral`, `ExpressibleByArrayLiteral`, `ExpressibleByStringLiteral`, `ExpressibleByIntegerLiteral`, `ExpressibleByFloatLiteral`, `ExpressibleByBooleanLiteral`):

| Case | Swift type | Description |
| ---- | ---------- | ----------- |
| `.string(String)` | `String` | Text fields, `@key("value")` plain string, `setState:` triggers |
| `.number(Double)` | `Double` | Sliders, `@key(42)` numeric literals |
| `.bool(Bool)` | `Bool` | Toggle inputs, `@key(true)` booleans, `toggleState:` triggers |
| `.date(Date)` | `Date` | Date pickers and `@key(2026-09-18T09:30:00-05:00)` ISO 8601 timestamps (supports timezone offsets, UTC `Z`, milliseconds, and `YYYY-MM-DD`) |
| `.array([MarkdownVariable])` | `[MarkdownVariable]` | Checkbox groups, homogeneous or heterogeneous arrays (`@key([1, "two", true])`), dataset loops |
| `.object([String: MarkdownVariable])` | `[String: MarkdownVariable]` | Nested JSON records; flattened automatically to dot-notation (e.g. `receipt.id`, `receipt.total`) for interpolations and rules |

**Direct Access & Subscripts:**
```swift
// Subscripts
let city = variable["address"]?["city"]?.stringValue
let firstTag = variable["tags"]?[0]?.stringValue

// Deserialization / Initialization
let varFromDict = MarkdownVariable(any: jsonDict)
```

---

### Data Datasets & Loops

Named datasets and loop fences let you bind structured data to repeating markdown templates without writing any Swift.

**JSON Datasets (`@name([ ... ])`)**

Define a named array of structured records using standard multi-line JSON. This is the modern, preferred way to provide datasets for loop expansion:

```markdown
@albums([
  {
    "title": "Abbey Road",
    "desc": "Classic 1969 rock album.",
    "lovedBy": ["filterJohn", "filterJane"],
    "lock": 1
  },
  {
    "title": "Thriller",
    "desc": "The best-selling album ever.",
    "lovedBy": ["filterJane", "filterAlex"],
    "lock": 2
  }
])
```

- Native array fields (`lovedBy: [...]`) interpolate into bracketed sets `[filterJohn,filterJane]` inside conditionals (`||| albumFilter={{album.lovedBy}}`) for reactive `.inSet` / `.notInSet` filtering against selection states.
- Numeric and boolean fields retain their native types.
- *(Note: Legacy ````json:data```` fences have been removed from the parser; `@name([ ... ])` is the unified standard syntax).*

**JSON Objects (`@name({ ... })`)**

Single-line or multi-line JSON objects are flattened with dot notation into reactive variables:

```markdown
@user({
  "name": "Alice",
  "role": "Admin"
})
```

Accessed anywhere as `{{user.name}}` and `{{user.role}}`, or iterated as a single-item scoped loop with `~~~ user as u`.

**Loop fences (`~~~ dataKey as alias`)**

Expand a markdown template once per record in the named dataset. Fields can be accessed using alias dot notation (`{{album.title}}`) or at root scope (`{{title}}` without alias):

```markdown

~~~ albums as album
::: album-{{$loop.index}}
style: card
---
### {{album.title}}
{{album.desc}}
:::
~~~

```

**Built-in `$loop` metadata tokens:**

| Token | Value |
| ----- | ----- |
| `{{$loop.index}}` | 0-based position of the current record (`0`, `1`, `2`, ...) |
| `{{$loop.index1}}` | 1-based position of the current record (`1`, `2`, `3`, ...) |
| `{{$loop.count}}` | Total number of records in the dataset |
| `{{$loop.isFirst}}` | `true` for the first record |
| `{{$loop.isLast}}` | `true` for the last record |
| `{{$loop.isEven}}` / `{{$loop.isOdd}}` | `true` for even / odd 0-based indices |
| `{{_index}}` / `{{_count}}` | *(Deprecated backward-compatible aliases)* |

**Scope & conditional rules:**

- In aliased loops (`~~~ albums as album`), fields are accessed as `{{album.field}}`. In unaliased loops (`~~~ albums`), record fields shadow outer variables.
- Primitive arrays (e.g. `["Swift", "SwiftUI"]`) can also be iterated: `~~~ tags as tag` exposes `{{tag}}` and `{{tag.value}}`.
- `{{@key}}` bypasses record fields and reads the outer variable directly.
- `{{album.arrayField||list}}` formats array values as a human-readable comma-separated list (`"val1, val2"`).
- `||| albumFilter={{album.lovedBy}}` expands array fields with bracketed notation `[filterJohn,filterJane]`, matching `.inSet` expressions against SwiftUI selection state at render time.
- `||| $loop.isEven … |||` or `||| _index%2=0 … |||` conditionals are evaluated at expansion time (not render time), enabling alternating styles with zero runtime overhead.
- All other `||| … |||` conditionals are passed through and evaluated reactively at render time.
- **Live Reactive Updates**: Whenever an underlying array in host `@State` / `values` is updated at runtime (items added, removed, reordered, or modified), `MarkdownView` automatically detects the array mutation and updates the loop on screen in real time without losing active text field focus. Host state always takes precedence over in-document default declarations.

---

### Default Style Modifiers

Every default style is extracted into its own `ViewModifier` with a `View` extension. Call these inside a custom `.markdownBlockStyle` closure to build on top of the defaults rather than replacing them entirely.

#### `markdownHeader(_ level: Int)`
Applies the default heading font for the given level (`.largeTitle` → `.subheadline`).

```swift
config.content.markdownHeader(level)
```

#### `markdownListItem(depth:index:children:)`
Renders the bullet/number marker and indents any nested children.

```swift
config.content.markdownListItem(depth: depth, index: index, children: config.children)
```

#### `markdownCodeBlock(language:)`
Wraps code text in a scrollable container with monospaced font, rounded background, border, and an optional language badge.

```swift
config.content.markdownCodeBlock(language: language)
```

#### `markdownTable()`
Applies the outer table border and corner radius.

```swift
config.content.markdownTable()
```

#### `markdownTableRow(isHeader:row:)`
Applies the row background (default: `secondary.opacity(0.15)` for the header row, `.clear` for body rows).

```swift
config.content.markdownTableRow(isHeader: isHeader, row: row)
```

#### `markdownTableCell(isHeader:row:column:totalRows:totalColumns:alignment:)`
Applies font, padding, text alignment, and cell-edge dividers. Background is intentionally absent — set it at the row level via `markdownTableRow`. `alignment` defaults to `.leading` and mirrors the column's separator-row marker.

```swift
config.content.markdownTableCell(
    isHeader: isHeader, row: row, column: column,
    totalRows: totalRows, totalColumns: totalColumns,
    alignment: alignment
)
```

#### `markdownBlockquote()`
Wraps quoted text in a container with a vertical accent rule on the leading edge and secondary foreground styling.

```swift
config.content.markdownBlockquote()
```

#### `markdownImage(alt:attributes:)`
Applies shape clipping, size constraints, and an accessibility label. Falls back to a `photo` icon placeholder while loading or when the URL is invalid. `attributes` defaults to `.default` (full-width, rounded clip).

```swift
config.content.markdownImage(alt: alt, attributes: attributes)
```

**`MarkdownImageAttributes` properties:**

| Property | Type | Description |
| -------- | ---- | ----------- |
| `shape` | `MarkdownImageAttributes.Shape` | `.rounded` (default) · `.circle` · `.square` · `.original` |
| `width` | `MarkdownImageDimension?` | `.absolute(CGFloat)` in points · `.percentage(CGFloat)` of container · `nil` = full width |
| `height` | `MarkdownImageDimension?` | `.absolute(CGFloat)` in points · `nil` = auto from aspect ratio |
| `bleed` | `Bool` | `true` = image escapes its container's padding to fill edge-to-edge |

---

#### `markdownGroupStyle(_ group:)`
Applies design system theme styling and card visual treatment (background, border, shadow, layout engine, padding, spacing, and contrast scrim) for a group.

```swift
config.content.markdownGroupStyle(type)
```

Background resolution: Background tokens configured on the theme (`theme.backgroundToken`) resolve from `MarkdownBackgroundPalette` first (enabling gradient fills), then `MarkdownColorPalette` for solid colors. If an explicit `theme.backgroundColor` is set, it overrides palette tokens.

#### `markdownCarouselStyle(itemWidthRatio:regularWidth:showsIndicators:showsControls:autoScrollInterval:loop:)`
Configures carousel behavior, responsive sizing, and interactive navigation controls for `.carousel` groups.

| Parameter | Type | Default | Description |
| --------- | ---- | ------- | ----------- |
| `itemWidthRatio` | `CGFloat` | `0.84` | Width ratio of container for peeking adjacent cards on compact widths (≤ 500pt) |
| `regularWidth` | `CGFloat?` | `320` | Fixed card width in points on regular size class screens (iPad/Mac) |
| `showsIndicators` | `Bool` | `true` | Interactive page indicator dots below the carousel |
| `showsControls` | `Bool` | `false` | Floating navigation chevrons (`<` and `>`) |
| `autoScrollInterval` | `Double?` | `nil` | Auto-advance interval in seconds (`nil` disables auto-scroll) |
| `loop` | `Bool` | `false` | Whether navigation loops back to the start |

**Adaptive Content-Aware Sizing:**
- **Portrait Phone (≤ 500pt)**: Uses `itemWidthRatio` (default `0.84`) for a single focused card with the next card peeking.
- **Landscape Phone (> 500pt) with 2 Cards**: Automatically splits available width `50/50` (`(availableWidth - spacing) / 2`) filling 100% of the screen with **zero dead space**.
- **Landscape Phone (> 500pt) with ≥ 3 Cards**: Uses `0.44` width ratio, displaying **2 full cards** side-by-side with the 3rd card peeking to signal scrollability.
- **Single Card**: Always takes `100%` available container width across all screen sizes.

```swift
MarkdownView(markdown: content)
    .markdownBlockStyle { config in
        // Match carousel groups and customize behavior
        guard case .group(let group) = config.type, group.style == .carousel || group.style == .custom("hero") else {
            return nil
        }

        let isHero = group.style == .custom("hero")

        return AnyView(
            config.content
                .markdownCarouselStyle(
                    itemWidthRatio: isHero ? 0.92 : 0.84,
                    regularWidth: isHero ? 420 : 320,
                    showsIndicators: true,
                    showsControls: isHero,
                    autoScrollInterval: isHero ? 5.0 : nil,
                    loop: isHero
                )
                .markdownGroupStyle(group)
        )
    }
```

#### `markdownParentBlockType` (environment value)

`EnvironmentValues.markdownParentBlockType: MarkdownBlockType?` — the `MarkdownBlockType` of the nearest enclosing rendered block, or `nil` at the document root. The library sets this automatically for **every** block it renders, so you can always inspect what wraps the current view.

Read it in a custom `markdownBlockStyle` closure or in a child view to adapt rendering based on the parent:

```swift
// Center paragraph text when inside a hero banner group
MarkdownView(markdown: content)
    .markdownBlockStyle { config in
        guard case .paragraph = config.type else { return nil }
        return AnyView(AdaptiveParagraph(content: config.content))
    }

struct AdaptiveParagraph: View {
    @Environment(\.markdownParentBlockType) var parentBlockType
    let content: AnyView

    var body: some View {
        let centered: Bool = {
            if case .group(let g) = parentBlockType { return g.style == .hero }
            return false
        }()
        content
            .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
            .multilineTextAlignment(centered ? .center : .leading)
            .font(.body)
    }
}
```

Because it exposes the full block type, you can branch on any case:

```swift
// Compact padding when the parent is a table cell
if case .tableCell = parentBlockType { … }

// Adjust style when inside a negativeCard group
if case .group(let g) = parentBlockType, g.style == .negativeCard {
    content.foregroundStyle(.white)
}
```

---

#### `markdownAccordion(style:content:)` / `markdownAccordionState(_:)`

`markdownAccordion(style:content:)` applies the built-in accordion chrome for the given style. Pass the style from `config.type` to honour the markdown-level `style:` property in custom overrides:

```swift
config.content.markdownAccordion(style: style) { config.children }
```

`markdownAccordionState(_:)` injects a `Binding<Bool>` into the environment under `\.isMarkdownAccordionExpanded`. The accordion modifier reads this binding to synchronise open/close state. Call it from a custom block style override when you want the binding injected before your own chrome renders:

```swift
.markdownBlockStyle { config in
    guard case .accordion(let style) = config.type else { return nil }
    return AnyView(
        MyCustomAccordion(isOpen: /* your @State */) {
            config.content  // default view (trigger row)
        } expanded: {
            config.children // expanded view
        }
        .markdownAccordionState($isOpen)
    )
}
```

`\.isMarkdownAccordionExpanded` is a `Binding<Bool>` environment value — read it from any child view to observe or drive the open/close state:

```swift
@Environment(\.isMarkdownAccordionExpanded) private var isExpanded
```

---

#### `markdownPage(_ title:)` / `markdownSheet(_ title:)`
Wraps panel content in a navigation page or sheet presentation.

```swift
config.content.markdownPage(type.title)
config.content.markdownSheet(type.title)
```

---

#### `markdownButton(style:)`
Applies the built-in capsule button treatment for a given `ActionStyle`. Pass the style from `config.type` to honour the markdown-level `style:` attribute in custom overrides.

```swift
config.content.markdownButton(style: style)
```

**Appearance per style:**

| Style | Appearance |
| ----- | ---------- |
| `.primary` | Solid black capsule, white text, press scale + opacity animation |
| `.secondary` (default) | Bordered capsule, no background fill |
| `.ghost` | No background or border — text with horizontal padding only |
| `.destructive` | Solid red capsule, white semibold text |
| `.plain` / `.custom` | Minimal padding, press scale + opacity animation |

> **Accessibility — VoiceOver behaviour:**
>
> - **Focus restoration** — when a panel opened by a button is dismissed, `MarkdownView` automatically returns VoiceOver focus to the triggering button.
> - **Multi-link paragraphs** — a SwiftUI `Text` view is a single accessibility element regardless of how many inline links it contains. When a paragraph has two or more links, the library registers each link as a named VoiceOver custom action (the Actions rotor). A paragraph with a single link uses native link tapping and is unaffected.
> - **Tappable cards (`!!!`) with embedded links** — action cards use `.accessibilityElement(children: .combine)` to present the card as one focusable button. This suppresses all child link spans. The library automatically registers every embedded link — across all paragraphs, headers, and nested groups inside the card — as a VoiceOver custom action so users can still reach each link through the Actions rotor. All URL schemes are included: `https://`, `mailto:`, and `markdown://` (which opens sheets or pages).
>
> No changes to your markdown or host-app code are required for any of the above.

---

### Container Padding & Bleed

MarkdownUI tracks a container's internal padding through the SwiftUI environment so that child elements can escape it to fill edge-to-edge. All three modifiers below are `public` and available to consuming apps.

#### `markdownPadding(_:)` / `markdownPadding(_:_:)` / `markdownPadding(_:)`

Drop-in replacements for SwiftUI's `padding` that additionally register the amount as the active `markdownContainerInset`. Use this **instead of** plain `.padding()` wherever you want `bleed:true` images or groups to work.

```swift
// Uniform padding — matches .padding(16)
MarkdownView(markdown: content)
    .markdownPadding(16)

// Edge-specific — matches .padding(.horizontal, 20)
MarkdownView(markdown: content)
    .markdownPadding(.horizontal, 20)

// EdgeInsets — matches .padding(insets)
MarkdownView(markdown: content)
    .markdownPadding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
```

The default panel (`markdownSheet`, `markdownPage`) and group card styles already call `markdownPadding` internally, so images and groups with `bleed:true` work automatically. You only need to call it yourself when:

- Wrapping `MarkdownView` at the call site and want root-level groups with `bleed: true` to fill the screen.
- Writing a custom `markdownBlockStyle` override for a group or panel that uses custom padding.

#### `markdownBleed(_:edges:)`

Applies negative padding equal to the nearest container's registered inset, making the view escape to the container edge. Both `MarkdownGroupContentView` and `MarkdownImageStyle` call this internally. Expose it to consuming apps that write custom block style overrides:

```swift
// Custom group style — bleeds edge-to-edge for hero style
.markdownBlockStyle { config in
    guard case .group(let group) = config.type else { return nil }
    let shouldBleed = group.style == .hero
    return AnyView(
        VStack { config.content }
            .markdownPadding(20)                          // custom internal padding
            .background(Color.blue.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .markdownBleed(shouldBleed)                   // horizontal bleed (default)
    )
}

// Custom image style — include .top so the image touches the card's top edge
.markdownBlockStyle { config in
    guard case .image(let alt, _, let attributes) = config.type else { return nil }
    return AnyView(
        config.content
            .aspectRatio(contentMode: .fill)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .markdownBleed(attributes.bleed, edges: [.horizontal, .top])
    )
}
```

The `edges` parameter mirrors `Edge.Set`:

| Value | Effect |
| ----- | ------ |
| `.horizontal` (default) | Escapes leading and trailing padding — use for group cards |
| `[.horizontal, .top]` | Also escapes top padding — use for header images inside cards |
| Any `Edge.Set` combination | Only the specified edges are negated |

When `bleed` is `false` the modifier is a complete no-op, so you can pass the flag directly without an `if`.

#### `markdownContainerInset` (environment value)

`EnvironmentValues.markdownContainerInset: EdgeInsets` — the insets registered by the nearest `markdownPadding` call. Read this directly only when you need fine-grained control beyond what `markdownBleed` provides.

---

### Style Examples

#### Alternating table row colors

When overriding `.tableRow`, the `HStack` layout must be provided explicitly because the default `MarkdownTableRowStyle` supplies it — overriding the style takes ownership of the layout.

```swift
MarkdownView(markdown: tableMarkdown)
    .markdownBlockStyle { config in
        guard case .tableRow(let isHeader, let row) = config.type else { return nil }
        if isHeader {
            return AnyView(
                HStack(alignment: .top, spacing: 0) {
                    config.content
                }
                .background(Color.blue.opacity(0.5))
            )
        }
        // row 1, 3, 5… = light blue; row 2, 4, 6… = light pink
        return AnyView(
            HStack(alignment: .top, spacing: 0) {
                config.content
            }
            .background(row % 2 == 1 ? Color.blue.opacity(0.1) : Color.pink.opacity(0.15))
        )
    }
```

#### Custom list markers

```swift
MarkdownView(markdown: listMarkdown)
    .markdownBlockStyle { config in
        guard case .listItem(let depth, let index) = config.type else { return nil }
        return AnyView(
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let index {
                    Text("\(index).").bold().frame(minWidth: 20, alignment: .trailing)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.accent)
                }
                config.content
                config.children
            }
        )
    }
```

#### Custom code block

```swift
MarkdownView(markdown: codeMarkdown)
    .markdownBlockStyle { config in
        guard case .codeBlock(let language) = config.type else { return nil }
        return AnyView(
            config.content
                .markdownCodeBlock(language: language)   // keep default decoration
                .tint(.green)                            // tint the language badge
        )
    }
```

#### Custom group styling & design system themes

Configure group layouts and appearance via `.markdownGroupTheme` or provide a bespoke view decorator via `.markdownBlockStyle(.group, style:)`:

##### Option 1: Configure theme parameters (`.markdownGroupTheme`)
Tune universal design system tokens (spacing, corner radius, padding, colors, contrast scrims) for built-in or custom styles:

```swift
MarkdownView(markdown: doc)
    .markdownGroupTheme(.card) { theme in
        theme.spacing = 20
        theme.cornerRadius = 16
        theme.padding = EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20)
    }
    .markdownGroupTheme(.row) { theme in
        theme.spacing = 16
    }
    .markdownGroupTheme(.grid) { theme in
        theme.spacing = 16 // Grid automatically computes columns and equal-height rows
    }
    .markdownGroupTheme(.auto) { theme in
        theme.spacing = 16 // Adaptive auto-flex with 70% threshold + Option B flex-grow
    }
    .markdownGroupTheme(.hero) { theme in
        theme.bgOverlay = .light // 55% light scrim with primary foreground text
    }
    .markdownGroupTheme(.custom("promoCard")) { theme in
        theme.spacing = 18
        theme.backgroundColor = Color.purple.opacity(0.12)
        theme.cornerRadius = 20
        theme.borderColor = Color.purple.opacity(0.3)
        theme.borderWidth = 1.5
    }
```

##### Option 2: Full SwiftUI custom view decorator (`.markdownBlockStyle` / `.registerMarkdownGroupStyle`)

For bespoke presentation (glassmorphism, custom backgrounds, gradient borders, animated containers), register a targeted custom view decorator using `.markdownBlockStyle(.group, style:)`, or use `.registerMarkdownGroupStyle("app:styleName")` for namespaced custom groups with dynamic header attributes and body data:

> **Layout Contract**: When a group is decorated by the consuming application via `.markdownBlockStyle(.group, style:)` or `.registerMarkdownGroupStyle`, **MarkdownUI will not do any layout** (it will not assume or pre-arrange with a `VStack`, `HStack`, `Grid`, or any layout engine) and will not apply any card decoration (no default background, border, or shadow). MarkdownUI provides the child content directly (`configuration.content`), giving the consuming application 100% control over the arrangement (e.g., `VStack`, `HStack`, `LazyVGrid`, custom flow), spacing, padding, and visual decoration.

```swift
MarkdownView(markdown: doc)
    .markdownBlockStyle(.group, style: .custom("promoCard")) { config in
        // MarkdownUI does not impose any layout; the host app arranges the content as desired:
        VStack(alignment: .leading, spacing: 16) {
            config.content
        }
        .padding(24)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(
                    LinearGradient(
                        colors: [.cyan, .purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2
                )
        )
        .shadow(color: .purple.opacity(0.25), radius: 12, x: 0, y: 6)
    }
```

**`MarkdownGroupThemeConfiguration` Tokens:**

| Property | Type | Default | Description |
| -------- | ---- | ------- | ----------- |
| `layout` | `MarkdownGroup.Layout` | `.column` | Layout engine (`.column`, `.row`, `.flow`, `.grid`, `.carousel`, `.auto`, `.custom`) |
| `spacing` | `CGFloat` | `16` | Inter-element spacing between child blocks (pt) |
| `alignment` | `TextAlignment` | `.leading` | Horizontal content and text alignment (`.leading`, `.center`, `.trailing`) |
| `verticalAlignment` | `VerticalAlignment` | `.center` | Vertical alignment for `.row` layouts (`.top`, `.center`, `.bottom`) |
| `padding` | `EdgeInsets` | `16pt` (cards) / `0pt` | Internal container insets |
| `cornerRadius` | `CGFloat` | `12` (cards) / `0` | Corner radius of the card border and clip shape |
| `borderWidth` | `CGFloat` | `1` (cards) / `0` | Border stroke width (pt) |
| `shadowRadius` | `CGFloat` | `4` (cards) / `0` | Drop shadow blur radius (pt) |
| `bleed` | `Bool` | `false` | When `true`, container escapes enclosing container padding |
| `full` | `Bool` | `false` / `true` (cards) | When `true`, container expands to fill full available width |
| `backgroundColor` | `Color?` | `nil` | Explicit solid fill color (overrides palette tokens) |
| `backgroundToken` | `MarkdownColor?` | varies | Semantic palette token (supports gradient fills via `MarkdownBackgroundPalette`) |
| `borderColor` | `Color?` | `nil` | Explicit border stroke color |
| `borderToken` | `MarkdownColor?` | varies | Semantic palette token for border stroke |
| `shadowColor` | `Color?` | `nil` | Explicit drop shadow color |
| `shadowToken` | `MarkdownColor?` | varies | Semantic palette token for drop shadow |
| `bgOverlay` | `MarkdownGroup.BgOverlay` | `.dark` | Contrast scrim over `bg-image:` backgrounds (`.dark`, `.light`, `.none`) |

> **Autonomous Grid, Carousel & Auto-Flex Layouts**:
> - **Auto-Flex (`.auto`)**: Dynamically partitions subviews into rows using a 70% container width threshold. Blocks requiring >70% span full rows, while items ≤70% fit side-by-side and flex-grow (Option B) to fill the row evenly.
> - **Grid (`.grid`)**: Automatically calculates optimal column counts based on available width (min cell width 160pt) and measures children to apply dynamic equal heights per row without manual layout configuration.
> - **Carousel (`.carousel`)**: Content-aware responsive width adapts intelligently between portrait (single card + peek) and landscape (50/50 split for 2 cards, 2 cards + 3rd peek for 3+ cards, and 100% full width for single cards).

> **Dynamic Background Luminance, Dark Mode & Adaptive Contrast**:
> - **Device Dark & Light Mode**: `MarkdownView` natively observes the system `@Environment(\.colorScheme)` and sets `markdownIsDarkBackground = (colorScheme == .dark)`. Semantic tokens in `MarkdownColorPalette` (`cardBackground`, `defaultBackground`, `selectedTextColor`) resolve dynamically via system appearance (`UIColor.secondarySystemGroupedBackground` / `UIColor.systemBackground`).
> - **Image Luminance Detection**: When a group specifies `bg-image:`, `ImageLuminanceAnalyzer` automatically samples the background image asynchronously using Core Image (`CIAreaAverage`) to compute its average color and relative luminance ($0.2126R + 0.7152G + 0.0722B$).
> - **Scrim & Color Factoring**: Effective luminance is combined with `bgOverlay` (`.dark` reduces luminance by 45%, `.light` increases it by 55%) or solid background fills to classify the surface as dark ($< 0.5$) or light ($\ge 0.5$).
> - **Environment Propagation**: Injects `\.markdownIsDarkBackground: Bool`, `\.markdownBackgroundLuminance: Double?`, and localized `\.colorScheme` down the SwiftUI hierarchy. Nested groups with plain/transparent backgrounds seamlessly inherit contrast context, while nested cards (e.g., `::: card`) over dark images automatically resolve their own light/dark contrast and override context appropriately.
> - **Consuming Application Access**: Consuming views and custom block style overrides have direct read access to `@Environment(\.markdownIsDarkBackground)` and `@Environment(\.markdownBackgroundLuminance)` to adjust custom UI elements, shadows, or text colors.

#### Custom panel presentation

```swift
MarkdownView(markdown: panelMarkdown)
    .markdownBlockStyle { config in
        guard case .panel(let type) = config.type else { return nil }
        return AnyView(
            NavigationStack {
                ScrollView { config.content.markdownPadding() }
                    .navigationTitle(type.title ?? "")
            }
        )
    }
```

#### Custom button style (`.markdownBlockStyle` / `.registerMarkdownActionStyle`)

Apply the default capsule decoration from a custom `markdownBlockStyle` override, replace it entirely, or register a bespoke namespaced action style via `.registerMarkdownActionStyle("app:styleName")`:

- **Adaptive Contrast**: When placed over dark backgrounds, `.primary` buttons automatically render as a high-contrast white capsule with black text (`Capsule().fill(.white)`), preventing black buttons from disappearing on dark photos/space backgrounds. `.secondary` buttons adopt a frosted `.ultraThinMaterial` background with white border and text.

```swift
// Keep default decoration — add full-width layout for primary/destructive
MarkdownView(markdown: buttonMarkdown)
    .markdownBlockStyle { config in
        guard case .button(let style) = config.type else { return nil }
        let fullWidth = style == .primary || style == .destructive
        return AnyView(
            config.content
                .markdownButton(style: style)
                .frame(maxWidth: fullWidth ? .infinity : nil)
        )
    }
```

```swift
// Replace with a custom SwiftUI button style
MarkdownView(markdown: buttonMarkdown)
    .markdownBlockStyle { config in
        guard case .button(let style) = config.type else { return nil }
        return AnyView(
            config.content
                .buttonStyle(.borderedProminent)
                .tint(style == .destructive ? .red : .accentColor)
        )
    }
```

---

#### `markdownTextFieldStyle(full:notes:)` / `markdownTextAreaStyle(full:notes:)`

Apply the built-in chrome (label, rounded border, error message, notes) to a text field or textarea element. The input control itself is `content`. Notes are rendered below the error in a secondary caption style. `full` defaults to `false` (clamped to `markdownMaxInputWidth` in vertical/auto layouts).

- **Frosted Glassmorphism (`.ultraThinMaterial`)**: All form inputs utilize an Apple `.ultraThinMaterial` background, providing frosted blur over underlying background images and photo textures.
- **Adaptive Text & Placeholder Contrast**:
  - **Labels**: Render in `.white` on dark backgrounds; `.primary` on light.
  - **Placeholders**: Render via explicit high-contrast prompts (`Color.white.opacity(0.65)`) on dark backgrounds, with native `.colorScheme(isDarkBackground ? .dark : .light)` integration so text selection and carets adapt seamlessly.
  - **Notes / Help Text**: Render in `Color.white.opacity(0.75)` on dark backgrounds; `.secondary` on light.
  - **Borders**: Render with a subtle semi-transparent white stroke (`Color.white.opacity(0.3)`) when not focused/error on dark backgrounds.

```swift
// Used inside markdownBlockStyle for .inputField or .inputArea (full defaults to false)
config.content.markdownTextFieldStyle(full: full) { config.children }
config.content.markdownTextAreaStyle(full: full) { config.children }
```

Both modifiers read `markdownInputLabel`, `markdownInputError`, and `markdownValue` from the SwiftUI environment — these are injected automatically by the library's `MarkdownInputStyleBridge`.

#### Custom Input Styles (`.markdownBlockStyle` / `.registerMarkdownInputStyle`)

When markdown defines a custom style (e.g. `style: outlined`, `style: floating`, or namespaced `style: app:splitOtp`), you can use the targeted `.markdownBlockStyle(.inputField, style:)` modifier, or register dedicated namespaced input styles via `.registerMarkdownInputStyle("app:styleName")`:

```swift
MarkdownView(markdown)
    .markdownBlockStyle(.inputField, style: .custom("outlined")) { config in
        VStack(alignment: .leading, spacing: 4) {
            config.content
                .padding(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.accentColor))
            config.children
        }
    }
```

---

#### `markdownToggleStyle(full:notes:)`

Wraps a toggle switch in the standard label + toggle row layout, with an optional error indicator and notes block below. `full` defaults to `false` (clamped to `markdownMaxInputWidth` in vertical/auto flows so the switch sits comfortably next to its label).

```swift
config.content.markdownToggleStyle(full: full) { config.children }
```

---

#### `markdownSliderStyle(config:full:notes:)`

Applies the built-in slider chrome: label, the slider track with a dynamic tint (blue → teal → orange → red as the value increases), optional tick-mark labels below the track, error message, and notes. `full` defaults to `false`.

```swift
config.content.markdownSliderStyle(config: config, full: full) { config.children }
```

Pass the `config` from `MarkdownBlockType.slider(full:config:)` to honour the `min:`, `max:`, `step:`, and `labels:` attributes defined in markdown.

**Tint behavior:**

| Fraction of range | Tint color |
| ----------------- | ---------- |
| < 25 % | `.blue` |
| 25 – 60 % | `.teal` |
| 60 – 80 % | `.orange` |
| ≥ 80 % | `.red` |

---

#### `markdownDatePickerStyle(config:full:notes:)`

Applies the built-in date picker chrome: label, the system `DatePicker` wrapped in a rounded border that turns red on error, error message, and notes. `full` defaults to `false`.

```swift
config.content.markdownDatePickerStyle(config: config, full: full) { config.children }
```

Pass the `config` from `MarkdownBlockType.datePicker(config:full:)` to honour the `style:`, `min:`, and `max:` attributes. The picker mode (date / time / datetime) and the selectable range are applied inside `MarkdownInputView` — the modifier only supplies the chrome wrapper.

---

### Namespaced Custom Styles & Dynamic Properties

MarkdownUI provides a high-level, type-safe API for consuming applications to build domain-specific custom components for **Groups** (`:::`), **Actions** (`!!!`), and **Form Inputs** (`???`) without risk of collisions with future built-in styles.

#### 1. The `[namespace:]name` Syntax
- **Built-in Core Archetypes**: Unprefixed keywords (`card`, `hero`, `row`, `primary`, `default`, etc.) are resolved natively with zero dictionary lookup overhead.
- **Namespaced Custom Styles**: Prefixed identifiers following the `[namespace:]name` convention (e.g. `style: app:statCard`, `style: app:pillWithIcon`, `style: app:splitOtp`). Unprefixed custom identifiers (e.g. `style: promoCard`) are also supported for backwards compatibility.

#### 2. Pattern A: Clean Separation of Metadata and Data
MarkdownUI strongly embraces **Pattern A** for custom elements:
- **Header Attributes (before `---`)**: All dynamic key-value properties (e.g. `title:`, `currency:`, `variant:`, `threshold:`, `icon:`) represent component metadata and are parsed into `attributes: [String: String]`.
- **Body Content (after `---`)**: Domain data points, CSV rows, JSON payloads, or child markdown blocks represent data content and are encapsulated in `body: MarkdownCustomBody`.

```markdown
::: monthlyRevenue
style: app:statCard
title: Recurring Revenue
currency: USD
trend: positive
---
Jan: 12500
Feb: 14800
Mar: 18200
:::
```

#### 3. Unified `MarkdownCustomBody` Container
All custom element configurations (`MarkdownGroupConfiguration`, `MarkdownActionConfiguration`, `MarkdownInputConfiguration`) provide the unified `MarkdownCustomBody` container with convenient, zero-boilerplate accessors:

| Accessor | Type | Description |
| -------- | ---- | ----------- |
| `.raw` | `String` | Raw, untouched body string preserving exact line breaks and indentation |
| `.lines` | `[String]` | Pre-split array of lines |
| `.trimmedLines` | `[String]` | Non-empty trimmed lines, automatically skipping empty lines and comments (`#`, `//`) |
| `.keyValues` | `[String: String]` | Pre-parsed dictionary from lines matching `key: value` |
| `.table(delimiter:)` | `[[String]]` | 2D matrix of delimited rows (default `,` for CSV; supports `\t` for TSV or `\|` for pipe-delimited) |
| `.decodeJSON<T: Decodable>(Type.self)` | `T` | Direct Decodable JSON deserialization from the body text with full error reporting |

#### 4. Registering Custom Element Styles

##### Group Styles (`:::`) — `.registerMarkdownGroupStyle`

Register custom container renderers using `.registerMarkdownGroupStyle(_:transform:)`. The closure receives a `MarkdownGroupConfiguration`:

- `config.id`: Unique group identifier label (e.g. `"monthlyRevenue"`).
- `config.style`: Parsed `MarkdownStyleIdentifier` (e.g. `"app:statCard"`).
- `config.attributes`: `[String: String]` containing all dynamic header properties declared before `---`.
- `config.body`: `MarkdownCustomBody` containing the inner body content declared after `---`.
- `config.content`: `AnyView` containing any pre-rendered child markdown blocks.

```swift
MarkdownView(markdown: doc)
    .registerMarkdownGroupStyle("app:statCard") { config in
        VStack(alignment: .leading, spacing: 12) {
            if let title = config.attributes["title"] {
                Text(title)
                    .font(.headline)
            }
            
            // Render key-values as a quick metric list
            ForEach(config.body.keyValues.sorted(by: { $0.key < $1.key }), id: \.key) { month, val in
                HStack {
                    Text(month).foregroundStyle(.secondary)
                    Spacer()
                    Text(val).bold()
                }
            }
            
            if let footer = config.attributes["footer"] {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            // Child markdown blocks if any:
            config.content
        }
        .padding(16)
        .background(Color.secondary.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
```

##### Action Styles (`!!!`) — `.registerMarkdownActionStyle`

Register custom button/action renderers using `.registerMarkdownActionStyle(_:transform:)`. The closure receives a `MarkdownActionConfiguration`:

- `config.id`: Unique action identifier (e.g. `"checkoutBtn"`).
- `config.style`: Parsed `MarkdownStyleIdentifier` (e.g. `"app:pillWithIcon"`).
- `config.attributes`: `[String: String]` dynamic header properties (e.g. `["icon": "cart.fill", "badge": "NEW"]`).
- `config.triggers`: Raw trigger definition strings attached to this action.
- `config.isFullWidth`: `true` when `full: true` was requested on the action.
- `config.label`: `AnyView` containing the rendered button label declared between `---` and `!!!`.
- `config.body`: `MarkdownCustomBody` containing the inner body content.
- `config.perform`: `() -> Void` closure executing all bound triggers in document order.

```swift
MarkdownView(markdown: doc)
    .registerMarkdownActionStyle("app:pillWithIcon") { config in
        Button(action: config.perform) {
            HStack(spacing: 8) {
                if let icon = config.attributes["icon"] {
                    Image(systemName: icon)
                }
                config.label
                    .font(.subheadline.weight(.semibold))
                if let badge = config.attributes["badge"] {
                    Text(badge)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.white.opacity(0.3)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: config.isFullWidth ? .infinity : nil)
            .background(Capsule().fill(Color.accentColor))
            .foregroundStyle(.white)
        }
    }
```

##### Form Input Styles (`???`) — `.registerMarkdownInputStyle`

Register custom form input renderers using `.registerMarkdownInputStyle(_:transform:)`. The closure receives a `MarkdownInputConfiguration`:

- `config.id`: Unique field identifier (e.g. `"securityPin"`).
- `config.typeOf`: Widget type string (e.g. `"text"`, `"slider"`, `"toggle"`).
- `config.style`: Parsed `MarkdownStyleIdentifier` (e.g. `"app:splitOtp"`).
- `config.label`: Optional field label text.
- `config.attributes`: `[String: String]` dynamic header properties (e.g. `["digits": "6", "mask": "•"]`).
- `config.notes`: `AnyView?` containing pre-rendered helper notes.
- `config.body`: `MarkdownCustomBody` containing inner body notes or instructions.
- `config.isDisabled`: `true` when `disabled: true`.
- `config.errorMessage`: Reactive validation error message populated from `///` rules upon form validation failure.
- `config.value`: `Binding<String>` two-way reactive binding to the document's variable state.

```swift
MarkdownView(markdown: doc)
    .registerMarkdownInputStyle("app:splitOtp") { config in
        VStack(alignment: .leading, spacing: 6) {
            if let label = config.label {
                Text(label)
                    .font(.caption.weight(.medium))
            }
            
            // Custom split OTP digit fields bound to config.value:
            TextField("000000", text: config.value)
                .font(.system(.title3, design: .monospaced))
                .multilineTextAlignment(.center)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).stroke(
                    config.errorMessage != nil ? Color.red : Color.secondary.opacity(0.4)
                ))
                .disabled(config.isDisabled)
            
            if let error = config.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            } else if let notes = config.notes {
                notes
            }
        }
    }
```

---

### Adaptive Reading, Form & Container Measure

MarkdownUI incorporates responsive ergonomics that automatically prevent uncomfortable layouts on wide displays (such as iPad in landscape or Mac):

1. **Paragraph Optimal Reading Measure (65–75 CPL)**: Long lines of prose can cause eye-tracking fatigue. Unconstrained paragraphs are clamped to a max reading width (default `720pt`).
2. **Adaptive Form Input Measure**: On wide displays, unconstrained form controls (text fields, toggles, sliders, date pickers) can stretch across the entire screen, separating labels from switches or creating excessively wide input boxes. In `.vertical` and `.auto` layouts, form inputs automatically clamp to an optimal form measure (default `540pt`, matching Apple's standard iPad modal form sheet width).
3. **Adaptive Vertical Stack & Container Layout**: Vertical containers (both the document root and card groups like `style: card`, `positiveCard`, `negativeCard`, `neutralCard`) autonomously inspect their children's content measure. On wide displays, the container wraps tightly around content (e.g. 540pt for form cards, 720pt for reading measure), eliminating dead whitespace on the right while remaining 100% fluid on compact displays (iPhone). Container-following children stretch to the resolved inner width, not the whole display. Full-bleed elements (`hero` containers, `===` dividers) remain edge-to-edge.
4. **Container-Following Dividers & Tables**: Standard dividers (`---`) and data tables (`| ... |`) naturally adapt to the container's resolved content width without artificially blowing out containers to the screen edge. Full-bleed dividers (`===`) remain available for explicit edge-to-edge section dividers. For internal layout mechanics and traits, see [ARCHITECTURE.md](ARCHITECTURE.md).

```swift
// Customize or unconstrain optimal measures via view modifiers:
MarkdownView(markdown: text)
    // Custom paragraph measure or pass .infinity / nil to disable clamping
    .markdownMaxParagraphWidth(680)
    // Custom form input measure or pass .infinity / nil to allow edge-to-edge inputs
    .markdownMaxInputWidth(540)
    // Optional custom card container width override (defaults to child-driven measure)
    .markdownMaxCardWidth(600)
```

#### Layout Context Awareness

Form controls automatically adapt their sizing based on their enclosing layout context:

| Layout Context | Sizing Behavior |
| -------------- | --------------- |
| **Vertical / Column** (`::: column` or root) | Clamped to `markdownMaxInputWidth` (540pt) matching Apple modal form standards |
| **Adaptive Auto** (`::: auto`) | Clamped to `markdownMaxInputWidth` (540pt) or shares rows via flex-grow |
| **Horizontal / Row** (`::: row`) | Sizes naturally within the horizontal layout alongside adjacent controls |
| **Grid / Multi-column** (`::: grid`) | Sized to the grid column cell |
| **Flow / Flex** (`::: flow`) | Wraps naturally with content width |
| **Carousel** (`::: carousel`) | Sized to the carousel card frame |

> **Decoupled Architecture**: Input elements (`???`) represent visual controls and state bindings; they carry no `full` property. Container width and space allocation are governed by parent layout containers or SwiftUI view modifiers (`.markdownMaxInputWidth`).

---

### Color Palette

Color spans `{name}text{}` in Markdown are resolved against the active palette. Override built-in colors or add new ones:

```swift
MarkdownView(markdown: "Status: {ok}all good{} or {warn}check this{}")
    .markdownColorPalette(MarkdownColorPalette([
        "ok":   .green,
        "warn": .orange,
        "red":  .pink   // override the built-in "red"
    ]))
```

**Built-in color names:**

| Name | Color |
| ---- | ----- |
| `red` | `.red` |
| `blue` | `.blue` |
| `green` | `.green` |
| `purple` | `.purple` |
| `orange` | `.orange` |
| `yellow` | `.yellow` |
| `pink` | `.pink` |
| `teal` | `.teal` |
| `indigo` | `.indigo` |
| `black` | `.black` |
| `white` | `.white` |
| `gray` / `grey` | `.gray` |
| `primary` | `.primary` |
| `secondary` | `.secondary` |
| `accent` | `.accentColor` |
| `tertiary` | System tertiary label color |

---

### Background Palette

Register named backgrounds — solid colors or gradients — that group `bg:` attributes can reference. Names in this palette take precedence over `MarkdownColorPalette`.

```swift
MarkdownView(markdown: content)
    .markdownBackgroundPalette(MarkdownBackgroundPalette([
        "brand":  .linear(colors: [.blue, .purple],
                          startPoint: .topLeading, endPoint: .bottomTrailing),
        "sunset": .vertical(.orange, .pink, .purple),
        "ocean":  .horizontal(.teal, .blue),
        "frost":  .radial(colors: [.white, .cyan.opacity(0.4)],
                          center: .center, startRadius: 0, endRadius: 100),
    ]))
```

**`MarkdownBackground` cases:**

| Case | Factory | Description |
| ---- | ------- | ----------- |
| `.solid(Color)` | — | Solid fill color |
| `.linear(colors:startPoint:endPoint:)` | `.vertical(_:)` · `.horizontal(_:)` · `.diagonal(_:)` | Linear gradient |
| `.radial(colors:center:startRadius:endRadius:)` | — | Radial gradient |
| `.angular(colors:center:)` | — | Angular (conic) gradient |

**Convenience factories** — pass colors as variadic arguments:

```swift
// Top → bottom
.markdownBackgroundPalette(MarkdownBackgroundPalette(["sky": .vertical(.cyan, .blue)]))

// Leading → trailing
.markdownBackgroundPalette(MarkdownBackgroundPalette(["warm": .horizontal(.yellow, .orange)]))

// Top-leading → bottom-trailing
.markdownBackgroundPalette(MarkdownBackgroundPalette(["pop": .diagonal(.pink, .purple)]))
```

**Resolution order for a `bg:` token name:**

1. `MarkdownBackgroundPalette` — gradient or solid override
2. `MarkdownColorPalette` — built-in and custom solid colors
3. Style default — each `style:` variant's built-in background

---

### Font Palette

Font-style spans `{.name}text{}` are resolved against the active font palette:

```swift
MarkdownView(markdown: "{.display}Big text{} and {.caption}small text{}")
    .markdownFontPalette(MarkdownFontPalette([
        "display": .system(size: 48, weight: .bold)
    ]))
```

**Built-in font style names:**

| Name | Font |
| ---- | ---- |
| `largeTitle` | `.largeTitle` |
| `title` | `.title` |
| `title2` | `.title2` |
| `title3` | `.title3` |
| `headline` | `.headline` |
| `subheadline` | `.subheadline` |
| `body` | `.body` |
| `callout` | `.callout` |
| `caption` | `.caption` |
| `caption2` | `.caption2` |
| `footnote` | `.footnote` |

Font style and color can be combined: `{.headline,red}Red headline{}`.

---

### Size Palette

Named size tokens are used internally for spacing and corner radii:

```swift
MarkdownView(markdown: text)
    .markdownSizePalette(MarkdownSizePalette([
        "sm": 10,
        "groupCornerRadius": 20
    ]))
```

**Generic scale tokens:**

| Token | Value (pt) |
| ----- | ---------- |
| `xxsMinus` | 1 |
| `xxs` | 2 |
| `xs` | 4 |
| `sm` | 8 |
| `smPlus` | 12 |
| `md` | 16 |
| `lg` | 32 |
| `xl` | 48 |
| `xxl` | 64 |

**Group card semantic tokens:**

| Token | Default (pt) | Controls |
| ----- | ------------ | -------- |
| `groupCornerRadius` | 12 | Corner radius of the card's clip shape and border overlay |
| `groupBorderWidth` | 1 | Stroke width of the card border |
| `groupShadowRadius` | 4 | Blur radius of the card drop shadow |

These tokens are scoped exclusively to group cards. Overriding them does not affect any other element that shares the same generic scale value, and overriding a generic token (e.g. `smPlus`) does not bleed into group card geometry.

```swift
// Tune group card appearance without touching any other element
MarkdownView(markdown: content)
    .markdownSizePalette(MarkdownSizePalette([
        "groupCornerRadius": 20,
        "groupBorderWidth": 2,
        "groupShadowRadius": 8,
    ]))
```

---

### Telemetric Events

Receive callbacks for user interactions — action element triggers, panel opens, and footnote taps:

```swift
MarkdownView(markdown: text)
    .onMarkdownTelemetricEvent { event in
        switch event {
        case .actionTriggered(let action):
            // action — .submit(formId), .openURL(url), .openPanel(panelId), or .event(name)
            analytics.track("button_tapped", action: action)

        case .inputChanged(let id, let type, let change):
            // id     — the ??? element id
            // type   — .selections(group:, style:) or .singleSelection(group:, style:)
            //           only these two types fire inputChanged; text/slider/toggle/datepicker
            //           values update internal state silently and appear in the submit payload
            // change — .selected or .deselected
            let group: String
            switch type {
            case .selections(let g, _): group = g
            case .singleSelection(let g, _): group = g
            default: return
            }
            analytics.track("input_changed", id: id, group: group, selected: change == .selected)

        case .footnoteClicked(let id):
            analytics.track("footnote_tapped", id: id)

        case .accordionToggled(let id, let itemId, let isExpanded):
            analytics.track("accordion_toggled", id: id, itemId: itemId, expanded: isExpanded)

        @unknown default:
            break
        }
    }
```

**`MarkdownTelemetricEvent` cases:**

| Case | Payload | Fired when |
| ---- | ------- | ---------- |
| `.actionTriggered(action:)` | `action: MarkdownActionTrigger` | A `typeOf: button` element is tapped |
| `.inputChanged(id:type:change:)` | `id: String`, `type: MarkdownInput.InputType`, `change: MarkdownInputChange` | A `selections` checkbox or `singleSelection` radio button changes state. Text, slider, toggle, and datepicker values update internal state silently and are available in the form submission payload. |
| `.footnoteClicked(id:)` | `id: String` | An inline footnote reference `[^id]` is tapped |
| `.accordionToggled(id:itemId:isExpanded:)` | `id: String` (accordion container id), `itemId: String` (item id), `isExpanded: Bool` | An accordion item is opened or closed |

**`MarkdownInputChange`:**

| Case | Fired by |
| ---- | -------- |
| `.selected` | `selections` (checked) and `singleSelection` (chosen) |
| `.deselected` | `selections` only (unchecked) — `singleSelection` never fires this |

**`MarkdownActionTrigger`:**

| Case | Description |
| ---- | ----------- |
| `.submit(formId: String)` | Form submission |
| `.openURL(url: URL)` | External URL |
| `.openPanel(panelId: String)` | Panel sheet / page |
| `.event(name: String)` | Named custom event |
| `.setState(key: String, value: String)` | Sets `conditionState[key] = value` — **silent, no telemetric event** |
| `.toggleState(key: String)` | Flips `conditionState[key]` between `"true"` and `"false"` — **silent, no telemetric event** |
| `.clearState(key: String)` | Removes `key` from `conditionState` — **silent, no telemetric event** |

---

### Action Events

Receive callbacks specifically for validated form submissions. Unlike `onMarkdownTelemetricEvent` (which fires for every interaction), `onMarkdownActionEvent` is called only after all validation passes. The handler is `async` and returns a `Bool` indicating success or failure.

```swift
MarkdownView(markdown: text)
    .onMarkdownActionEvent { event in
        switch event {
        case .submit(let id, let values):
            // id     — the formId from `trigger: submit: formId`
            // values — [String: MarkdownVariable] of all current group selections
            let ok = await myAPI.submit(form: id, payload: values)
            return ok  // true = success, false = failure (stops remaining triggers)
        }
    }
```

**`MarkdownActionEvent` cases:**

| Case | Payload | Fired when |
| ---- | ------- | ---------- |
| `.submit(id:_:)` | `id: String`, `[String: MarkdownVariable]` | All groups listed in `variables:` on the submit button pass validation |

**Return value semantics:**

| Return | Effect |
| ------ | ------ |
| `true` | Action handled — any remaining triggers on the same button continue |
| `false` | Action failed — remaining triggers on the same button are skipped |

**Difference from `onMarkdownTelemetricEvent`:**

| Modifier | Called when | Async | Returns |
| -------- | ----------- | ----- | ------- |
| `.onMarkdownTelemetricEvent` | Every interaction, including failed validation | No | `Void` |
| `.onMarkdownActionEvent` | Only after validation passes | Yes | `Bool` |

Both modifiers can be applied to the same `MarkdownView`. Apply both for analytics + business logic:

```swift
MarkdownView(markdown: text)
    .onMarkdownTelemetricEvent { event in
        analytics.track(event)          // fires on every interaction
    }
    .onMarkdownActionEvent { event in
        if case .submit(let id, let values) = event {
            return await api.submit(id: id, values: values)
        }
        return true
    }
```

---

## Architecture & Internal Design

For internal engine developers, contributors, and maintainers, a comprehensive architectural guide—covering the streaming SAX parser pipeline, priority-ordered handler registry, adaptive container layout engine (`AdaptiveVStack`), container-following traits, reactive evaluation AST, and Architecture Decision Records (ADRs)—is maintained in **[ARCHITECTURE.md](ARCHITECTURE.md)**.
