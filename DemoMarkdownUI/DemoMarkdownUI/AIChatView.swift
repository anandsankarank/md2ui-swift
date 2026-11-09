//
//  AIChatView.swift
//  DemoMarkdownUI
//
//  Live LLM-to-Native-UI Agent Chat powered by A-MarkdownUI (.mdui).
//

import SwiftUI
import AMarkdownUI

enum LLMProvider: String, CaseIterable, Identifiable {
    case simulated = "⚡ Simulated Agent (No Key)"
    case gemini = "✨ Google Gemini"
    case claude = "🎭 Anthropic Claude"
    case openai = "🧠 ChatGPT (OpenAI)"
    case ollama = "🦙 Local Ollama"

    var id: String { rawValue }

    var defaultModel: String {
        switch self {
        case .simulated: return "amdui-sim-v1"
        case .gemini: return "gemini-3.8-flash"
        case .claude: return "claude-sonnet-4-20250514"
        case .openai: return "gpt-4o-mini"
        case .ollama: return "llama3.2"
        }
    }

    var keyPlaceholder: String {
        switch self {
        case .gemini: return "Gemini API Key (AIzaSy...)"
        case .claude: return "Claude API Key (sk-ant-...)"
        case .openai: return "ChatGPT / OpenAI API Key (sk-...)"
        case .simulated, .ollama: return "No API Key Required"
        }
    }

    var requiresAPIKey: Bool {
        switch self {
        case .simulated, .ollama: return false
        case .gemini, .openai, .claude: return true
        }
    }
}

enum MessageDisplayMode: String, CaseIterable, Identifiable {
    case preview = "UI"
    case edit = "Edit"
    case split = "Split"
    var id: String { rawValue }
}

struct AIChatMessage: Identifiable {
    let id = UUID()
    let isUser: Bool
    var content: String
    var isActionTurn: Bool = false
    var displayMode: MessageDisplayMode = .preview
    var telemetry: String = ""
}

struct AIChatTab: View {
    let onAction: (String) -> Void

    @State private var messages: [AIChatMessage] = []
    @State private var messageStates: [UUID: [String: MarkdownVariable]] = [:]
    @State private var inputText: String = ""
    @State private var isStreaming: Bool = false

    @State private var provider: LLMProvider = .simulated
    @State private var modelName: String = LLMProvider.simulated.defaultModel
    @AppStorage("amdui_key_gemini") private var geminiKey: String = ""
    @AppStorage("amdui_key_claude") private var claudeKey: String = ""
    @AppStorage("amdui_key_openai") private var openaiKey: String = ""
    @State private var systemPrompt: String = Self.compactSystemPrompt
    @State private var showSettingsSheet: Bool = false
    @State private var copiedNotice: String? = nil

    private var activeApiKeyBinding: Binding<String> {
        switch provider {
        case .gemini: return $geminiKey
        case .claude: return $claudeKey
        case .openai: return $openaiKey
        case .simulated, .ollama: return .constant("")
        }
    }

    private var activeApiKey: String {
        switch provider {
        case .gemini: return geminiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        case .claude: return claudeKey.trimmingCharacters(in: .whitespacesAndNewlines)
        case .openai: return openaiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        case .simulated, .ollama: return ""
        }
    }

    static let compactSystemPrompt = """
    You are an AI UI agent that responds exclusively in raw A-MarkdownUI (.mdui) markup (never wrap your entire response in ```mdui code fences).
    In addition to standard Markdown (# headings, **bold**, lists, | tables |), use these 6 A-MarkdownUI directives to build interactive native UIs:

    1. STATE (@key): Declare reactive variables at the top of the document:
       @cabin("economy")  @passengers(2)  @items([{"id":"1","name":"Pro Plan","price":49}])
    2. INTERPOLATION ({{ }}): Inline variables, math, fallbacks, filters, and styles:
       {{ passengers * 199 | 0 | currency }{.bold, #38bdf8}} (Filters: currency, percent, date, relativeTime, countdown, uppercase)
    3. CONTAINERS (:::): Wrap sections in ::: card, ::: grid (auto-responsive for side-by-side cards), ::: row, ::: flow (for buttons & tags), ::: auto, ::: hero, or ::: barChart / ::: lineChart / ::: pieChart (with a pipe table inside). Close every container with :::. Stack mutually exclusive conditional views directly (never wrap conditional tabs inside ::: grid). Add conditionals via ::: card if: @cabin == "business".
    4. INPUTS (???): Interactive form controls bound to @id:
       ??? cabin
       typeOf: segmented
       options: ["economy", "business", "first"]
       label: Select Cabin Class
       ???
       (Supported typeOf: text, email, password, number, phone, picker, segmented, toggle, slider, date)
       Add validation: /// email: empty -> "Email is required" or /// confirm: != @password -> "Must match"
    5. CONDITIONALS (|||) & LOOPS (~~~):
       - Prefer conditional containers: ::: card if: @cabin == "business" ... :::
       - Or conditional blocks (always close EVERY ||| block with its own |||; use else: inside):
         ||| @cabin == "business"
         Lie-flat suite included
         else:
         Standard seat
         |||
       - Loops: ~~~ items as item ... {{ item.name }} ... ~~~
    6. ACTIONS:
       - Local state mutation: [+ Passenger](action:set:passengers={{passengers+1}}){secondary}
       - Submit / Agent turn trigger: ALWAYS use [Button Label](action:submit){primary} or [Button Label](action:submit:actionName){primary} for primary CTA buttons that submit forms, answer questions, or continue the workflow (e.g. [Continue](action:submit){primary}). NEVER use action:set: to submit user information to the agent.

    When the user clicks a submit/named action button, you will receive:
    [USER_UI_ACTION] {"action":"...","state":{...}}
    Respond with the next interactive .mdui screen reflecting their submitted state.
    For any general, news, election, finance, or informational query, immediately generate an interactive .mdui dashboard with ::: card, ::: barChart / ::: pieChart, pipe tables, and ??? filter controls.
    """

    private let starterPrompts: [(String, String)] = [
        ("✈️ Flight Booking", "Book a flight to Tokyo for 2 passengers with cabin upgrades"),
        ("🛍️ Tech Store", "Show a tech store with filterable products and express checkout"),
        ("🔐 Account Signup", "Create a multi-step account registration form with Personal and Business EIN validation"),
        ("📊 SaaS Telemetry", "Generate a SaaS executive revenue and P99 latency dashboard with charts")
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                providerAndKeyBar
                starterBar

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach($messages) { $msg in
                                messageRow(for: $msg)
                                    .id(msg.id)
                            }
                        }
                        .padding(16)
                    }
                    .onChange(of: messages.count) { _ in
                        if let lastId = messages.last?.id {
                            withAnimation {
                                proxy.scrollTo(lastId, anchor: .bottom)
                            }
                        }
                    }
                }

                Divider()
                composerBar
            }
            .navigationTitle("AI Agent Studio")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button {
                        showSettingsSheet = true
                    } label: {
                        Label("🔑 API Keys", systemImage: "key.fill")
                    }
                }
                ToolbarItem(placement: .automatic) {
                    Button {
                        messages.removeAll()
                        messageStates.removeAll()
                        Task {
                            await sendTurn(userText: starterPrompts[0].1, actionPayload: nil)
                        }
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                }
            }
            .overlay(alignment: .top) {
                if let notice = copiedNotice {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(notice)
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .padding(.top, 8)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: copiedNotice)
            .sheet(isPresented: $showSettingsSheet) {
                settingsSheet
            }
            .onAppear {
                if messages.isEmpty {
                    Task {
                        await sendTurn(userText: starterPrompts[0].1, actionPayload: nil)
                    }
                }
            }
        }
    }

    private var providerAndKeyBar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Picker("LLM", selection: $provider) {
                    ForEach(LLMProvider.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: provider) { newValue in
                    modelName = newValue.defaultModel
                }

                TextField("Model", text: $modelName)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption.monospaced())
                    .frame(maxWidth: 150)

                Spacer()

                Button {
                    showSettingsSheet = true
                } label: {
                    Text("🔑 API Keys")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if provider.requiresAPIKey {
                HStack(spacing: 8) {
                    Image(systemName: "key.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(provider.keyPlaceholder, text: activeApiKeyBinding)
                        .textFieldStyle(.roundedBorder)
                        .font(.caption.monospaced())
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                    Text(activeApiKey.isEmpty ? "Missing Key" : "✓ Saved")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(activeApiKey.isEmpty ? .orange : .green)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.secondary.opacity(0.08))
    }

    private var starterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(starterPrompts, id: \.0) { chip in
                    Button {
                        Task {
                            await sendTurn(userText: chip.1, actionPayload: nil)
                        }
                    } label: {
                        Text(chip.0)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.accentColor.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .disabled(isStreaming)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Color.secondary.opacity(0.06))
    }

    private func copyToClipboard(_ text: String, label: String = "Copied to Clipboard") {
        #if os(iOS)
        UIPasteboard.general.string = text
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
        withAnimation(.spring()) {
            copiedNotice = label
        }
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            withAnimation(.spring()) {
                if copiedNotice == label {
                    copiedNotice = nil
                }
            }
        }
    }

    @ViewBuilder
    private func messageRow(for msg: Binding<AIChatMessage>) -> some View {
        let item = msg.wrappedValue
        if item.isUser {
            HStack {
                Spacer(minLength: 40)
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 6) {
                        Button {
                            copyToClipboard(item.content, label: "✓ Copied User Prompt")
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Copy prompt text")

                        Text(item.isActionTurn ? "⚡ Bidirectional UI Action → LLM" : "You")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text(item.content)
                        .font(item.isActionTurn ? .system(.caption, design: .monospaced) : .subheadline)
                        .padding(12)
                        .background(item.isActionTurn ? Color.indigo.opacity(0.18) : Color.accentColor)
                        .foregroundStyle(item.isActionTurn ? Color.primary : Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .contextMenu {
                            Button {
                                copyToClipboard(item.content, label: "✓ Copied User Prompt")
                            } label: {
                                Label("Copy Prompt Text", systemImage: "doc.on.doc")
                            }
                        }
                }
            }
            .textSelection(.enabled)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("🤖 A-MDUI Agent (\(modelName))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    if !item.telemetry.isEmpty {
                        Text(item.telemetry)
                            .font(.system(.caption2, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.14))
                            .foregroundStyle(.green)
                            .clipShape(Capsule())
                    }
                    Spacer()

                    Button {
                        copyToClipboard(item.content, label: "✓ Copied .mdui Markup")
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "doc.on.doc")
                            Text("Copy")
                        }
                        .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)

                    Picker("Mode", selection: msg.displayMode) {
                        ForEach(MessageDisplayMode.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 160)
                }

                if item.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Generating interactive .mdui UI from \(provider.rawValue)...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.secondary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    switch item.displayMode {
                    case .preview:
                        MarkdownView(markdown: item.content, values: stateBinding(for: item.id))
                            .id("\(item.id.uuidString)-\(item.content.utf8.count)")
                            .onMarkdownActionEvent { event, _ in
                                await handleActionEvent(event, messageId: item.id)
                                return true
                            }
                            .contextMenu {
                                Button {
                                    copyToClipboard(item.content, label: "✓ Copied .mdui Markup")
                                } label: {
                                    Label("Copy .mdui Markup", systemImage: "doc.on.doc")
                                }
                            }

                    case .edit:
                        VStack(alignment: .trailing, spacing: 4) {
                            HStack {
                                Label("Live .mdui Editor", systemImage: "pencil.and.outline")
                                    .font(.caption2.monospaced().weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                                Spacer()
                                Text("\(item.content.components(separatedBy: "\n").count) lines · \(item.content.utf8.count) B")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.top, 8)

                            TextEditor(text: msg.content)
                                .font(.system(size: 12.5, design: .monospaced))
                                .frame(minHeight: 180, maxHeight: 360)
                                .padding(6)
                                .background(Color.primary.opacity(0.03))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                #if os(iOS)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                                #endif

                            HStack {
                                Text("💡 Edits re-render the UI dynamically in real time")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Preview UI →") {
                                    msg.wrappedValue.displayMode = .preview
                                }
                                .font(.caption2.weight(.semibold))
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                            .padding(.horizontal, 8)
                            .padding(.bottom, 6)
                        }
                        .padding(4)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    case .split:
                        VStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Label("Live .mdui Editor (Top)", systemImage: "pencil.and.outline")
                                        .font(.caption2.monospaced().weight(.semibold))
                                        .foregroundStyle(Color.accentColor)
                                    Spacer()
                                    Text("\(item.content.components(separatedBy: "\n").count) lines · \(item.content.utf8.count) B")
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.top, 6)

                                TextEditor(text: msg.content)
                                    .font(.system(size: 12, design: .monospaced))
                                    .frame(minHeight: 140, maxHeight: 220)
                                    .padding(4)
                                    .background(Color.primary.opacity(0.03))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    #if os(iOS)
                                    .autocapitalization(.none)
                                    .disableAutocorrection(true)
                                    #endif
                            }
                            .padding(4)
                            .background(Color.secondary.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                            Divider()

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Label("Live Dynamic UI (Bottom)", systemImage: "sparkles")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text("Auto-Updated")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.green)
                                }
                                .padding(.horizontal, 4)

                                MarkdownView(markdown: item.content, values: stateBinding(for: item.id))
                                    .id("\(item.id.uuidString)-\(item.content.utf8.count)")
                                    .onMarkdownActionEvent { event, _ in
                                        await handleActionEvent(event, messageId: item.id)
                                        return true
                                    }
                            }
                        }
                    }
                }
            }
        }
    }

    private var composerBar: some View {
        HStack(spacing: 10) {
            TextField("Ask the agent to generate an interactive .mdui screen...", text: $inputText)
                .textFieldStyle(.roundedBorder)
                .disabled(isStreaming)
                .onSubmit {
                    submitInput()
                }

            Button {
                submitInput()
            } label: {
                Text(isStreaming ? "..." : "Send")
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isStreaming || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(12)
    }

    private var settingsSheet: some View {
        NavigationStack {
            Form {
                Section("Active LLM Provider & Model") {
                    Picker("Provider", selection: $provider) {
                        ForEach(LLMProvider.allCases) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                    .onChange(of: provider) { newValue in
                        modelName = newValue.defaultModel
                    }

                    TextField("Model ID", text: $modelName)
                }

                Section("🔑 API Keys (Gemini, Claude & ChatGPT)") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("✨ Google Gemini API Key")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Button(provider == .gemini ? "✓ Active" : "Use Gemini") {
                                provider = .gemini
                                modelName = LLMProvider.gemini.defaultModel
                            }
                            .font(.caption2.weight(.bold))
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                        }
                        TextField("AIzaSy... (from aistudio.google.com)", text: $geminiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption.monospaced())
                            .onChange(of: geminiKey) { newVal in
                                if !newVal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && provider == .simulated {
                                    provider = .gemini
                                    modelName = LLMProvider.gemini.defaultModel
                                }
                            }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("🎭 Anthropic Claude API Key")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Button(provider == .claude ? "✓ Active" : "Use Claude") {
                                provider = .claude
                                modelName = LLMProvider.claude.defaultModel
                            }
                            .font(.caption2.weight(.bold))
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                        }
                        TextField("sk-ant-... (from console.anthropic.com)", text: $claudeKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption.monospaced())
                            .onChange(of: claudeKey) { newVal in
                                if !newVal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && provider == .simulated {
                                    provider = .claude
                                    modelName = LLMProvider.claude.defaultModel
                                }
                            }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("🧠 ChatGPT (OpenAI) API Key")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Button(provider == .openai ? "✓ Active" : "Use ChatGPT") {
                                provider = .openai
                                modelName = LLMProvider.openai.defaultModel
                            }
                            .font(.caption2.weight(.bold))
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                        }
                        TextField("sk-proj-... (from platform.openai.com)", text: $openaiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption.monospaced())
                            .onChange(of: openaiKey) { newVal in
                                if !newVal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && provider == .simulated {
                                    provider = .openai
                                    modelName = LLMProvider.openai.defaultModel
                                }
                            }
                    }
                }

                Section("Ultra-Compact ~220-Token System Prompt") {
                    TextEditor(text: $systemPrompt)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 220)
                }
            }
            .navigationTitle("🔑 API Keys & Agent Config")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        showSettingsSheet = false
                    }
                }
            }
        }
    }

    private func stateBinding(for messageId: UUID) -> Binding<[String: MarkdownVariable]> {
        Binding(
            get: { messageStates[messageId] ?? [:] },
            set: { messageStates[messageId] = $0 }
        )
    }

    private func submitInput() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isStreaming else { return }
        inputText = ""
        Task {
            await sendTurn(userText: trimmed, actionPayload: nil)
        }
    }

    private func handleActionEvent(_ event: MarkdownActionEvent, messageId: UUID) async {
        let currentState = messageStates[messageId] ?? [:]
        var stateDict: [String: String] = [:]
        for (k, v) in currentState {
            stateDict[k] = v.displayValue
        }
        for (k, v) in event.values {
            stateDict[k] = v.displayValue
        }

        let actionName: String
        switch event {
        case .submit(let id, _):
            actionName = id.isEmpty ? "submit" : id
        case .event(let name, _):
            actionName = name.isEmpty ? "continue" : name
        }

        onAction("Dispatched Action [\(actionName)] to LLM Agent")
        await sendTurn(userText: "", actionPayload: (action: actionName, state: stateDict))
    }

    @MainActor
    private func sendTurn(userText: String, actionPayload: (action: String, state: [String: String])?) async {
        isStreaming = true
        defer { isStreaming = false }

        let promptString: String
        if let actionPayload {
            let statePairs = actionPayload.state
                .sorted(by: { $0.key < $1.key })
                .map { "\"\($0.key)\":\"\($0.value)\"" }
                .joined(separator: ",")
            promptString = "[USER_UI_ACTION] {\"action\":\"\(actionPayload.action)\",\"state\":{\(statePairs)}}"
            messages.append(AIChatMessage(isUser: true, content: promptString, isActionTurn: true))
        } else {
            promptString = userText
            messages.append(AIChatMessage(isUser: true, content: userText, isActionTurn: false))
        }

        let assistantMsg = AIChatMessage(isUser: false, content: "", telemetry: "Streaming...")
        messages.append(assistantMsg)
        let idx = messages.count - 1

        if provider == .simulated {
            let fullMdui = Self.simulatedResponse(for: userText, actionPayload: actionPayload)
            let lines = fullMdui.components(separatedBy: "\n")
            var accumulated = ""
            for (i, line) in lines.enumerated() {
                accumulated += (i == 0 ? "" : "\n") + line
                messages[idx].content = accumulated
                let tok = max(1, accumulated.count / 4)
                messages[idx].telemetry = "\(tok) tok · \(accumulated.utf8.count) B"
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            let tok = max(1, accumulated.count / 4)
            messages[idx].telemetry = "✓ \(tok) tok · \(accumulated.utf8.count) B"
            return
        }

        do {
            let result = try await fetchCloudResponse(prompt: promptString) { partial in
                messages[idx].content = partial
                let tok = max(1, partial.count / 4)
                messages[idx].telemetry = "Streaming · \(tok) tok · \(partial.utf8.count) B"
            }
            messages[idx].content = result
            let tok = max(1, result.count / 4)
            messages[idx].telemetry = "✓ \(tok) tok · \(result.utf8.count) B"
        } catch {
            messages[idx].content = """
            ::: negativeCard
            ### ⚠️ LLM Request Failed
            \(error.localizedDescription)
            :::
            """
            messages[idx].telemetry = "Error"
        }
    }

    private static func stripOuterFence(_ text: String) -> String {
        var str = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let fenceStart = str.range(of: "```") {
            let afterFenceStart = str[fenceStart.upperBound...]
            if let firstNewline = afterFenceStart.firstIndex(of: "\n") {
                str = String(afterFenceStart[afterFenceStart.index(after: firstNewline)...])
            }
            if let fenceEnd = str.range(of: "```", options: .backwards) {
                str = String(str[..<fenceEnd.lowerBound])
            }
        }
        return str.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func fetchCloudResponse(
        prompt: String,
        onPartial: @MainActor (String) -> Void
    ) async throws -> String {
        let key = activeApiKey
        let cleanModel = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        if provider.requiresAPIKey && key.isEmpty {
            throw NSError(
                domain: "AMarkdownUI",
                code: 401,
                userInfo: [NSLocalizedDescriptionKey: "Missing API Key for \(provider.rawValue). Tap '🔑 API Keys' at the top to enter your Gemini, Claude, or ChatGPT API key."]
            )
        }
        switch provider {
        case .simulated:
            return Self.simulatedResponse(for: prompt, actionPayload: nil)
        case .gemini:
            return try await callGeminiAPI(
                model: cleanModel,
                key: key,
                prompt: prompt,
                onPartial: onPartial
            )
        case .openai, .ollama:
            let endpoint = provider == .ollama
                ? "http://localhost:11434/v1/chat/completions"
                : "https://api.openai.com/v1/chat/completions"
            guard let url = URL(string: endpoint) else { throw URLError(.badURL) }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 180
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if provider == .openai {
                req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            }
            let body: [String: Any] = [
                "model": cleanModel,
                "messages": [
                    ["role": "system", "content": systemPrompt],
                    ["role": "user", "content": prompt]
                ]
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, _) = try await URLSession.shared.data(for: req)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            if let errObj = json?["error"] as? [String: Any],
               let errMsg = errObj["message"] as? String {
                throw NSError(domain: "OpenAIAPI", code: 400, userInfo: [NSLocalizedDescriptionKey: errMsg])
            }
            let choices = json?["choices"] as? [[String: Any]]
            let message = choices?.first?["message"] as? [String: Any]
            let rawText = (message?["content"] as? String) ?? ""
            let cleaned = Self.stripOuterFence(rawText)
            return cleaned.isEmpty ? "::: card\nNo response\n:::" : cleaned
        case .claude:
            guard let url = URL(string: "https://api.anthropic.com/v1/messages") else { throw URLError(.badURL) }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 180
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(key, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            let body: [String: Any] = [
                "model": cleanModel,
                "max_tokens": 2048,
                "system": [["type": "text", "text": systemPrompt, "cache_control": ["type": "ephemeral"]]],
                "messages": [["role": "user", "content": prompt]]
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, _) = try await URLSession.shared.data(for: req)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            if let errObj = json?["error"] as? [String: Any],
               let errMsg = errObj["message"] as? String {
                throw NSError(domain: "ClaudeAPI", code: 400, userInfo: [NSLocalizedDescriptionKey: errMsg])
            }
            let content = json?["content"] as? [[String: Any]] ?? []
            let rawText = content.compactMap { $0["text"] as? String }.joined(separator: "\n")
            let cleaned = Self.stripOuterFence(rawText)
            return cleaned.isEmpty ? "::: card\nNo response\n:::" : cleaned
        }
    }

    private static let llmSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 180
        config.timeoutIntervalForResource = 300
        return URLSession(configuration: config)
    }()

    private func callGeminiAPI(
        model: String,
        key: String,
        prompt: String,
        onPartial: @MainActor (String) -> Void
    ) async throws -> String {
        let encodedKey = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? key
        let candidateModels = model == "gemini-3.8-flash" ? [model] : [model, "gemini-3.8-flash"]

        var lastError: Error?

        for candidateModel in candidateModels {
            let encodedModel = candidateModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? candidateModel
            let endpoints: [String] = [
                "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent?key=\(encodedKey)",
                "https://aiplatform.googleapis.com/v1/publishers/google/models/\(encodedModel):generateContent?key=\(encodedKey)"
            ]

            for urlStr in endpoints {
                guard let url = URL(string: urlStr) else { continue }
                var req = URLRequest(url: url)
                req.httpMethod = "POST"
                req.timeoutInterval = 180
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                let body: [String: Any] = [
                    "systemInstruction": ["parts": [["text": systemPrompt]]],
                    "contents": [["role": "user", "parts": [["text": prompt]]]]
                ]
                req.httpBody = try JSONSerialization.data(withJSONObject: body)

                do {
                    let (data, response) = try await Self.llmSession.data(for: req)
                    let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]

                    if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                        let errMsg = ((json?["error"] as? [String: Any])?["message"] as? String)
                            ?? String(data: data, encoding: .utf8)
                            ?? "HTTP \(http.statusCode)"
                        lastError = NSError(
                            domain: "GeminiAPI",
                            code: http.statusCode,
                            userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode) (\(candidateModel)): \(errMsg)"]
                        )
                        continue
                    }

                    if let errObj = json?["error"] as? [String: Any],
                       let errMsg = errObj["message"] as? String {
                        lastError = NSError(
                            domain: "GeminiAPI",
                            code: (errObj["code"] as? Int) ?? 400,
                            userInfo: [NSLocalizedDescriptionKey: errMsg]
                        )
                        continue
                    }

                    let candidates = json?["candidates"] as? [[String: Any]]
                    let content = candidates?.first?["content"] as? [String: Any]
                    let parts = content?["parts"] as? [[String: Any]] ?? []
                    let nonThoughtTexts = parts
                        .filter { ($0["thought"] as? Bool) != true }
                        .compactMap { $0["text"] as? String }
                    let combined = nonThoughtTexts.isEmpty
                        ? parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
                        : nonThoughtTexts.joined(separator: "\n")
                    let cleaned = Self.stripOuterFence(combined)
                    if !cleaned.isEmpty {
                        await onPartial(cleaned)
                        return cleaned
                    }
                } catch {
                    lastError = error
                    continue
                }
            }
        }

        throw lastError ?? NSError(
            domain: "GeminiAPI",
            code: 500,
            userInfo: [NSLocalizedDescriptionKey: "Could not reach Gemini API with model '\(model)'."]
        )
    }

    static func simulatedResponse(for userText: String, actionPayload: (action: String, state: [String: String])?) -> String {
        if let actionPayload {
            let act = actionPayload.action
            let st = actionPayload.state
            if act == "searchFlights" {
                let dest = st["destination"] ?? "Tokyo (HND)"
                let cabin = st["cabin"] ?? "business"
                let pax = Int(st["passengers"] ?? "2") ?? 2
                return """
                @selectedFlight("NH-107")
                @seatPref("Window")
                @passengers(\(pax))

                ::: card
                ### ✈️ Select Outbound Flight to \(dest)
                Showing availability for **\(pax) traveler(s)** in **\(cabin.uppercased())** class.

                ??? selectedFlight
                typeOf: segmented
                options: ["NH-107", "JL-005", "UA-837"]
                label: Select Flight
                ???

                ??? seatPref
                typeOf: segmented
                options: ["Window", "Aisle", "Suite Pair"]
                label: Seat Preference
                ???

                [Issue Instant Boarding Pass](action:issueBoardingPass){primary}
                :::
                """
            }
            if act == "issueBoardingPass" {
                let flight = st["selectedFlight"] ?? "NH-107"
                let seat = st["seatPref"] ?? "Window"
                return """
                @gateCountdown(1800)
                ::: positiveCard
                ### ✅ Boarding Pass Issued · \(flight)
                Seat: **\(seat)** · Priority Group 1 · Gate Closes In: **{{ gateCountdown || countdown }}**
                :::
                """
            }
            if st["dob"] != nil || st["place_of_birth"] != nil || act == "continue" || act == "submit" {
                let dob = st["dob"] ?? "1995-08-15"
                let place = st["place_of_birth"] ?? (st["place"] ?? "Chennai, India")
                return """
                # 🔮 Astrological Reading

                ::: positiveCard
                ### 🌟 Natal Chart Calculated
                - **Date of Birth**: \(dob)
                - **Place of Birth**: \(place)
                - **Sun Sign**: **Leo ♌** (The Sovereign · Fire Element)
                - **Rising / Ascendant**: **Scorpio ♏**
                - **Moon Sign**: **Aries ♈**
                :::

                ::: card
                ### 🪐 Cosmic Insights & Houses
                | Planetary Body | House Position | Influence |
                |---|---|---|
                | Sun | 10th House (Career) | Natural authority, visionary leadership |
                | Jupiter | 9th House (Wisdom) | Exceptional fortune in cross-border learning |
                | Saturn | 6th House (Daily Work) | Relentless dedication to mastery and discipline |
                :::

                ::: auto
                [✨ Generate Daily Horoscope](action:horoscope){secondary} [🪐 View Planetary Transits](action:transits){primary}
                :::
                """
            }
            let summary = st.sorted(by: { $0.key < $1.key }).map { "- **\($0.key)**: `\($0.value)`" }.joined(separator: "\n")
            return """
            ::: positiveCard
            ### ✅ Action Received by Agent: `\(act)`
            \(summary.isEmpty ? "- Confirmed" : summary)
            :::
            """
        }

        let lower = userText.lowercased()
        if lower.contains("dob") || lower.contains("birth") || lower.contains("astrolog") {
            return """
            @dob("1995-08-15")
            @place_of_birth("Chennai, India")

            # Personal Details
            Please enter your birth information below to generate your astrological natal chart.

            ::: card
            ### Birth Information

            Place of Birth
            ??? place_of_birth
            typeOf: text
            label: Place of Birth
            placeholder: e.g. Chennai, India
            ???

            Date of Birth
            ??? dob
            typeOf: date
            label: Date of Birth
            ???

            [Continue](action:submit){primary}
            :::
            """
        }
        if lower.contains("store") || lower.contains("product") {
            return """
            @selectedProduct("Pro Wireless Headphones")
            @qty(1)
            @price(299)

            ::: card
            # 🛍️ Tech Store & Express Checkout
            ??? selectedProduct
            typeOf: segmented
            options: ["Pro Wireless Headphones", "Mechanical Keyboard 75%", "4K OLED Monitor"]
            label: Select Hardware
            ???

            ??? qty
            typeOf: slider
            min: 1
            max: 5
            label: Quantity (@qty)
            ???

            Total: **{{ qty * price || currency }}**

            [Complete Express Order](action:submit){primary}
            :::
            """
        }

        if lower.contains("account") || lower.contains("signup") || lower.contains("validation") {
            return """
            @accountType("business")
            @workEmail("alex@acme.io")
            @taxId("12-3456789")

            ::: card
            # 🔐 Enterprise Workspace Signup
            ??? accountType
            typeOf: segmented
            options: ["personal", "business"]
            label: Account Type
            ???

            ??? workEmail
            typeOf: email
            label: Work Email
            required: true
            /// workEmail: empty -> "Work email is required"
            ???

            ::: card if: @accountType == "business"
            ??? taxId
            typeOf: text
            label: US EIN (XX-XXXXXXX)
            required: true
            /// taxId: !matches("^[0-9]{2}-[0-9]{7}$") -> "Invalid EIN format"
            ???
            :::

            [Create Verified Account](action:submit){primary}
            :::
            """
        }

        if lower.contains("dashboard") || lower.contains("saas") || lower.contains("chart") {
            return """
            @region("Global")
            @nodes(6)

            ::: card
            # 📊 CloudPulse Executive Telemetry
            ??? region
            typeOf: segmented
            options: ["Global", "US-East", "EU-Central", "AP-Tokyo"]
            label: Region
            ???

            Active Region: **{{ region }}** · Cluster Cost: **{{ nodes * 140 || currency }}/mo**

            ::: barChart
            | Region | Requests (M) |
            |---|---|
            | US-East | 48.2 |
            | EU-Central | 34.6 |
            | AP-Tokyo | 29.1 |
            :::

            [+1 Node](action:set:nodes={{nodes+1}}){secondary}
            [Dispatch SLA Report](action:submit){primary}
            :::
            """
        }

        return """
        @destination("Tokyo (HND)")
        @cabin("business")
        @passengers(2)

        ::: card
        # ✈️ AI Flight Concierge
        ??? destination
        typeOf: picker
        options: ["Tokyo (HND)", "London (LHR)", "Singapore (SIN)"]
        label: Destination
        ???

        ??? cabin
        typeOf: segmented
        options: ["economy", "business", "first"]
        label: Cabin Class
        ???

        ??? passengers
        typeOf: slider
        min: 1
        max: 6
        label: Passengers (@passengers)
        ???

        ::: positiveCard if: @cabin == "business"
        👑 **Business Class**: Lie-flat pod + Lounge access included.
        :::

        Estimated Total: **{{ passengers * 890 || currency }}**

        [Search Available Flights](action:searchFlights){primary}
        :::
        """
    }
}

