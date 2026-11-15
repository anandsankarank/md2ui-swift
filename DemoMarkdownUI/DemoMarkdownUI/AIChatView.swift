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

    var shortTitle: String {
        switch self {
        case .simulated: return "Simulated Agent"
        case .gemini: return "Google Gemini"
        case .claude: return "Anthropic Claude"
        case .openai: return "ChatGPT"
        case .ollama: return "Local Ollama"
        }
    }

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
    case raw = "Raw"
    var id: String { rawValue }
}

struct AIChatMessage: Identifiable {
    let id = UUID()
    let isUser: Bool
    var content: String
    var isActionTurn: Bool = false
    var displayMode: MessageDisplayMode = .preview
    var telemetry: String = ""
    var isRead: Bool = false
}

struct AIChatTab: View {
    let onAction: (String) -> Void

    @State private var messages: [AIChatMessage] = []
    @State private var messageStates: [UUID: [String: MarkdownVariable]] = [:]
    @State private var inputText: String = ""
    @State private var isStreaming: Bool = false
    @State private var scrollTrigger: Int = 0
    @State private var hasUnreadMessage: Bool = false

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
                                    .onAppear {
                                        if !msg.isUser && !msg.isRead {
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                                                if let i = messages.firstIndex(where: { $0.id == msg.id }) {
                                                    messages[i].isRead = true
                                                    updateUnreadStatus()
                                                }
                                            }
                                        }
                                    }
                            }
                            Color.clear
                                .frame(height: 1)
                                .id("bottom_anchor")
                        }
                        .padding(16)
                    }
                    .onChange(of: scrollTrigger) { _ in
                        scrollToLatestUnread(proxy: proxy)
                    }
                    .onChange(of: messages.count) { _ in
                        scrollToLatestUnread(proxy: proxy)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if hasUnreadMessage {
                            Button {
                                scrollToLatestUnread(proxy: proxy, forceBottom: false)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "arrow.up.circle.fill")
                                    Text("First Unread")
                                }
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.accentColor)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                            }
                            .padding(.trailing, 16)
                            .padding(.bottom, 12)
                            .transition(.scale.combined(with: .opacity))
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
                        Image(systemName: "key.fill")
                            .foregroundStyle(provider.requiresAPIKey && activeApiKey.isEmpty ? .orange : .accentColor)
                    }
                    .accessibilityLabel("API Keys and Agent Configuration")
                    .accessibilityHint("Configure API keys, model selection, and system prompt")
                }
                ToolbarItem(placement: .automatic) {
                    Button {
                        messages.removeAll()
                        messageStates.removeAll()
                        MarkdownAccessibilityAnnouncer.announce("Conversation reset")
                        Task {
                            await sendTurn(userText: starterPrompts[0].1, actionPayload: nil)
                        }
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .accessibilityLabel("Reset Conversation")
                    .accessibilityHint("Clears current chat history and reloads starter prompt")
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
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(notice)
                    .accessibilityAddTraits(.isStaticText)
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
                Menu {
                    Picker("LLM Provider", selection: $provider) {
                        ForEach(LLMProvider.allCases) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "cpu")
                            .font(.caption2)
                        Text(provider.shortTitle)
                            .font(.caption.weight(.semibold))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(Capsule())
                }
                .accessibilityLabel("LLM Provider: \(provider.shortTitle)")
                .accessibilityHint("Double tap to select a different AI model provider")
                .onChange(of: provider) { newValue in
                    modelName = newValue.defaultModel
                }

                TextField("Model", text: $modelName)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption.monospaced())
                    .frame(maxWidth: 130)
                    .accessibilityLabel("Model Identifier")
                    .accessibilityHint("Active model: \(modelName)")

                Spacer()

                if provider.requiresAPIKey {
                    Button {
                        showSettingsSheet = true
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "key.fill")
                                .foregroundStyle(activeApiKey.isEmpty ? .orange : .green)
                            Text(activeApiKey.isEmpty ? "API Key" : "Configured")
                                .font(.caption2.weight(.semibold))
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .accessibilityLabel(activeApiKey.isEmpty ? "\(provider.shortTitle) API Key Required" : "\(provider.shortTitle) API Key Configured")
                    .accessibilityHint("Tap to configure or update your API key in settings")
                }
            }

            if provider.requiresAPIKey && activeApiKey.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "key.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                    SecureField(provider.keyPlaceholder, text: activeApiKeyBinding)
                        .textFieldStyle(.roundedBorder)
                        .font(.caption.monospaced())
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                        .accessibilityLabel("\(provider.shortTitle) API Key input")
                        .accessibilityHint("Enter your API key securely to enable this provider")
                    Text("Key Needed")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                }
                .padding(6)
                .background(Color.orange.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Color.secondary.opacity(0.06))
    }

    private var starterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(starterPrompts, id: \.0) { chip in
                    Button {
                        scrollTrigger += 1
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
                    .accessibilityLabel("Starter prompt: \(chip.0)")
                    .accessibilityHint("Sends: \(chip.1)")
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
        MarkdownAccessibilityAnnouncer.announce(label)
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
                        .accessibilityLabel("Copy prompt text")
                        .accessibilityHint("Copies your prompt to clipboard")

                        Text("You")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }

                    Text(item.content)
                        .font(item.isActionTurn ? .subheadline.weight(.medium) : .subheadline)
                        .padding(12)
                        .background(item.isActionTurn ? Color.accentColor.opacity(0.88) : Color.accentColor)
                        .foregroundStyle(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .accessibilityLabel("You said: \(item.content)")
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
            .accessibilityElement(children: .contain)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("MD2UI")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.primary)
                        .accessibilityLabel("MD2UI agent response")

                    if !item.telemetry.isEmpty {
                        Text(item.telemetry)
                            .font(.system(.caption2, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.14))
                            .foregroundStyle(.green)
                            .clipShape(Capsule())
                            .accessibilityLabel("Telemetry: \(item.telemetry.replacingOccurrences(of: "tok", with: "tokens").replacingOccurrences(of: "B", with: "bytes"))")
                    }
                    Spacer()

                    Button {
                        if item.displayMode == .raw {
                            copyToClipboard(item.content, label: "✓ Copied .mdui Markup")
                        } else {
                            let text = Self.extractCleanText(from: item.content)
                            copyToClipboard(text, label: "✓ Copied Content Text")
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "doc.on.doc")
                            Text("Copy")
                        }
                        .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .accessibilityLabel(item.displayMode == .raw ? "Copy raw .mdui markup" : "Copy response text")
                    .accessibilityHint("Copies message to clipboard")

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            msg.wrappedValue.displayMode = (item.displayMode == .preview ? .raw : .preview)
                            scrollTrigger += 1
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: item.displayMode == .preview ? "curlybraces" : "eye")
                            Text(item.displayMode == .preview ? "Raw" : "UI")
                        }
                        .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .accessibilityLabel(item.displayMode == .preview ? "Switch to raw markup view" : "Switch to rendered UI preview")
                    .accessibilityHint("Toggles display mode between visual UI and markup code")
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
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Generating interactive UI from \(provider.shortTitle)")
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
                                    let text = Self.extractCleanText(from: item.content)
                                    copyToClipboard(text, label: "✓ Copied Content Text")
                                } label: {
                                    Label("Copy Content Text", systemImage: "doc.on.doc")
                                }
                                Button {
                                    copyToClipboard(item.content, label: "✓ Copied .mdui Markup")
                                } label: {
                                    Label("Copy Raw Markup", systemImage: "curlybraces")
                                }
                            }

                    case .raw:
                        VStack(alignment: .trailing, spacing: 4) {
                            HStack {
                                Label("Live .mdui Markup", systemImage: "curlybraces")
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
                                Text("💡 Edits update the UI in real time")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Show UI →") {
                                    withAnimation {
                                        msg.wrappedValue.displayMode = .preview
                                    }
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
                    }
                }
            }
            .textSelection(.enabled)
            .accessibilityElement(children: .contain)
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
                .accessibilityLabel("Chat prompt input")
                .accessibilityHint("Type a message or request for the MD2UI agent")

            Button {
                submitInput()
            } label: {
                Text(isStreaming ? "..." : "Send")
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isStreaming || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel(isStreaming ? "Generating response in progress" : "Send message")
            .accessibilityHint("Submits your message to the agent")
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
                        .accessibilityLabel("Model Identifier")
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
                            .accessibilityLabel("Set Google Gemini as active provider")
                        }
                        TextField("AIzaSy... (from aistudio.google.com)", text: $geminiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption.monospaced())
                            .accessibilityLabel("Google Gemini API Key")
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
                            .accessibilityLabel("Set Anthropic Claude as active provider")
                        }
                        TextField("sk-ant-... (from console.anthropic.com)", text: $claudeKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption.monospaced())
                            .accessibilityLabel("Anthropic Claude API Key")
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
                            .accessibilityLabel("Set ChatGPT as active provider")
                        }
                        TextField("sk-proj-... (from platform.openai.com)", text: $openaiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption.monospaced())
                            .accessibilityLabel("ChatGPT OpenAI API Key")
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
                        .accessibilityLabel("System Prompt Configuration")
                }
            }
            .navigationTitle("🔑 API Keys & Agent Config")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        showSettingsSheet = false
                    }
                    .accessibilityLabel("Done")
                    .accessibilityHint("Closes configuration settings and returns to chat")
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

    private func updateUnreadStatus() {
        hasUnreadMessage = messages.contains(where: { !$0.isUser && !$0.isRead })
    }

    private func scrollToLatestUnread(proxy: ScrollViewProxy, forceBottom: Bool = false) {
        // Automatically scroll to the latest unread first message at .top so the user reads from the beginning
        if !forceBottom, let firstUnread = messages.first(where: { !$0.isUser && !$0.isRead }) {
            let scrollAction = {
                withAnimation(.easeInOut(duration: 0.28)) {
                    proxy.scrollTo(firstUnread.id, anchor: .top)
                }
            }

            scrollAction()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                scrollAction()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                scrollAction()
            }
            return
        }

        // Fallback: scroll to bottom / latest message
        let targetId: AnyHashable = if let last = messages.last {
            last.id
        } else {
            "bottom_anchor"
        }
        let scrollAction = {
            withAnimation(.easeInOut(duration: 0.28)) {
                proxy.scrollTo(targetId, anchor: .bottom)
            }
        }

        scrollAction()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            scrollAction()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            scrollAction()
        }
    }

    private func submitInput() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isStreaming else { return }
        inputText = ""
        scrollTrigger += 1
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

        let intentText = Self.generateMeaningfulIntent(action: actionName, state: stateDict)
        onAction("Intent: \(intentText)")
        scrollTrigger += 1
        await sendTurn(userText: intentText, actionPayload: (action: actionName, state: stateDict))
    }

    static func generateMeaningfulIntent(action: String, state: [String: String]) -> String {
        switch action {
        case "searchFlights":
            let dest = state["destination"] ?? "Tokyo (HND)"
            let pax = state["passengers"] ?? "2"
            let cabin = (state["cabin"] ?? "business").capitalized
            return "Search available flights to \(dest) for \(pax) passenger(s) in \(cabin) class."

        case "issueBoardingPass":
            let flight = state["selectedFlight"] ?? "NH-107"
            let seat = state["seatPref"] ?? "Window"
            return "Issue instant boarding pass for flight \(flight) with \(seat) seat preference."

        case "checkout", "placeOrder", "confirmOrder":
            let total = state["total"] ?? state["grandTotal"] ?? ""
            if !total.isEmpty {
                return "Proceed to checkout and place order (Total: \(total))."
            }
            return "Proceed to checkout with selected order items."

        case "signup", "register", "createAccount":
            let role = state["role"] ?? state["accountType"] ?? ""
            return role.isEmpty ? "Submit account registration." : "Submit \(role) account registration."

        case "submit", "continue":
            let pairs = state.filter { !$0.key.hasPrefix("_") && !$0.value.isEmpty }
                .sorted(by: { $0.key < $1.key })
                .map { "\($0.key.capitalized): \($0.value)" }
                .joined(separator: ", ")
            return pairs.isEmpty ? "Continue with submitted options." : "Submit details (\(pairs))."

        default:
            let title = action
                .replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
                .capitalized

            let relevantPairs = state.filter { !$0.key.hasPrefix("_") && !$0.value.isEmpty }
            if relevantPairs.isEmpty {
                return title
            }
            let details = relevantPairs.sorted(by: { $0.key < $1.key })
                .map { "\($0.key.replacingOccurrences(of: "_", with: " ").capitalized): \($0.value)" }
                .joined(separator: ", ")
            return "\(title) (\(details))"
        }
    }

    static func extractCleanText(from mdui: String) -> String {
        let lines = mdui.components(separatedBy: .newlines)
        var result: [String] = []
        var inInputBlock = false
        var inFencedCode = false

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                inFencedCode.toggle()
                continue
            }
            if inFencedCode {
                result.append(line)
                continue
            }

            if trimmed.hasPrefix("???") {
                inInputBlock.toggle()
                continue
            }
            if inInputBlock {
                if trimmed.hasPrefix("label:") {
                    let label = trimmed.replacingOccurrences(of: "label:", with: "").trimmingCharacters(in: .whitespaces)
                    if !label.isEmpty {
                        result.append("• \(label)")
                    }
                }
                continue
            }

            // Skip reactive state directives (@var("..."))
            if trimmed.hasPrefix("@") && trimmed.contains("(") {
                continue
            }

            // Skip container markers (::: card, ::: hero, ::: row, ::: grid, :::)
            if trimmed.hasPrefix(":::") {
                continue
            }

            // Clean action triggers [Label](action:name) -> [Label]
            if trimmed.hasPrefix("[") && trimmed.contains("](action:") {
                let cleaned = trimmed.replacingOccurrences(of: #"\s*=\s*"#, with: "  ")
                    .replacingOccurrences(of: #"\]\(action:[^\)]+\)(\{[^\}]*\})?"#, with: "]", options: .regularExpression)
                result.append(cleaned)
                continue
            }

            // Strip header hashes (# Header -> Header)
            var cleanLine = line
            if let regex = try? NSRegularExpression(pattern: #"^#{1,6}\s+"#),
               let match = regex.firstMatch(in: cleanLine, range: NSRange(cleanLine.startIndex..., in: cleanLine)) {
                cleanLine = (cleanLine as NSString).replacingCharacters(in: match.range, with: "")
            }

            // Strip bold and italics formatting (**bold** -> bold, *italic* -> italic)
            cleanLine = cleanLine
                .replacingOccurrences(of: "**", with: "")
                .replacingOccurrences(of: "__", with: "")
                .replacingOccurrences(of: "*", with: "")

            result.append(cleanLine)
        }

        return result
            .joined(separator: "\n")
            .replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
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
            promptString = """
            User Intent: \(userText)
            [USER_UI_ACTION] {"action":"\(actionPayload.action)","state":{\(statePairs)}}
            """
            messages.append(AIChatMessage(isUser: true, content: userText, isActionTurn: true))
        } else {
            promptString = userText
            messages.append(AIChatMessage(isUser: true, content: userText, isActionTurn: false))
        }

        let assistantMsg = AIChatMessage(isUser: false, content: "", telemetry: "Streaming...", isRead: false)
        messages.append(assistantMsg)
        updateUnreadStatus()
        scrollTrigger += 1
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
                if i % 6 == 0 || i == lines.count - 1 {
                    scrollTrigger += 1
                }
            }
            let tok = max(1, accumulated.count / 4)
            messages[idx].telemetry = "✓ \(tok) tok · \(accumulated.utf8.count) B"
            messages[idx].isRead = false
            updateUnreadStatus()
            scrollTrigger += 1
            MarkdownAccessibilityAnnouncer.announce("New MD2UI response ready")
            return
        }

        do {
            let result = try await fetchCloudResponse(prompt: promptString) { partial in
                messages[idx].content = partial
                let tok = max(1, partial.count / 4)
                messages[idx].telemetry = "Streaming · \(tok) tok · \(partial.utf8.count) B"
                scrollTrigger += 1
            }
            messages[idx].content = result
            let tok = max(1, result.count / 4)
            messages[idx].telemetry = "✓ \(tok) tok · \(result.utf8.count) B"
            messages[idx].isRead = false
            updateUnreadStatus()
            scrollTrigger += 1
            MarkdownAccessibilityAnnouncer.announce("New MD2UI response ready")
        } catch {
            messages[idx].content = """
            ::: negativeCard
            ### ⚠️ LLM Request Failed
            \(error.localizedDescription)
            :::
            """
            messages[idx].telemetry = "Error"
            messages[idx].isRead = false
            updateUnreadStatus()
            scrollTrigger += 1
            MarkdownAccessibilityAnnouncer.announce("Request failed: \(error.localizedDescription)")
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

