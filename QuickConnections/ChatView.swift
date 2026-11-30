//
//  ChatView.swift
//  QuickConnections
//

import SwiftUI

struct ChatView: View {
    let viewModel: ChatViewModel
    let settingsStore: ModelSettingsStore

    @State private var draft = ""
    @State private var showingSettingsSheet = false
    @State private var showingInfoSheet = false
    @FocusState private var isInputFocused: Bool

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New Chat", systemImage: "square.and.pencil") {
                        viewModel.newChat()
                    }
                    .disabled(viewModel.messages.isEmpty)
                }
                #if !os(visionOS)
                .visibilityPriority(.high)
                #endif

                #if !os(macOS)
                // On macOS, Settings (⌘,) and About live in the app menu instead.
                ToolbarOverflowMenu {
                    Button("Settings", systemImage: "gearshape") {
                        showingSettingsSheet = true
                    }

                    Button("About", systemImage: "info.circle") {
                        showingInfoSheet = true
                    }
                }
                #endif
            }
            .safeAreaBar(edge: .bottom) {
                inputBar
            }
            #if os(macOS)
            .defaultFocus($isInputFocused, true)
            #else
            .sheet(isPresented: $showingSettingsSheet) {
                SettingsView(store: settingsStore)
            }
            .sheet(isPresented: $showingInfoSheet) {
                InfoView()
            }
            #endif
    }

    @ViewBuilder
    private var content: some View {
        if let reason = ModelMessages.unavailableReason(for: viewModel.availability) {
            ContentUnavailableView(
                "Model Unavailable",
                systemImage: "apple.intelligence",
                description: Text(reason)
            )
        } else if viewModel.messages.isEmpty {
            ContentUnavailableView(
                "Chat with the On-Device Model",
                systemImage: "bubble.left.and.text.bubble.right",
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(viewModel.messages) { message in
                        MessageRow(message: message)
                    }
                }
                .padding()
            }
            // Keep the newest message in view as replies stream in.
            .defaultScrollAnchor(.bottom)
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            #if !os(visionOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
        }
    }

    private var inputBar: some View {
        InputBar(
            actionTitle: "Send",
            actionSystemImage: "arrow.up",
            canPerformAction: canSend,
            isBusy: viewModel.isResponding,
            action: send,
            stop: viewModel.stop
        ) {
            TextField("Message", text: $draft, axis: .vertical)
                .lineLimit(1...6)
                .focused($isInputFocused)
                .onChange(of: draft) { oldValue, newValue in
                    // Starting a message is a strong signal a request is coming soon.
                    if oldValue.isEmpty && !newValue.isEmpty {
                        viewModel.prewarm(settings: settingsStore.settings)
                    }
                }
                .disabled(!viewModel.isModelAvailable)
                #if os(macOS)
                // Return sends on the Mac; Option-Return inserts a new line.
                .onSubmit {
                    if canSend { send() }
                }
                #endif
        }
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && viewModel.isModelAvailable
            && !viewModel.isResponding
    }

    private func send() {
        viewModel.send(draft, settings: settingsStore.settings)
        draft = ""
    }
}

private struct MessageRow: View {
    let message: ChatMessage

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(.white)
                .background(Color.accentColor, in: .rect(cornerRadius: 20))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 48)
        case .assistant:
            Group {
                if message.text.isEmpty {
                    ProgressView()
                        .accessibilityLabel("Generating response")
                } else if message.isError {
                    Label(message.text, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                } else {
                    Text(Self.markdown(message.text))
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 24)
        case .notice:
            Text(message.text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    /// Renders the model's inline Markdown, falling back to plain text while a partial response contains unbalanced syntax.
    private static func markdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}

#if os(macOS)
/// File menu command for starting a new chat in the focused window.
struct NewChatCommand: View {
    // Published by ContentView while the Chat tab is showing. Observing the view model directly keeps the menu item's enabled state in sync with the conversation.
    @FocusedValue(ChatViewModel.self) private var chatViewModel

    var body: some View {
        Button("New Chat") {
            chatViewModel?.newChat()
        }
        .keyboardShortcut("n", modifiers: [.command, .shift])
        .disabled(chatViewModel?.messages.isEmpty ?? true)
    }
}
#endif

#Preview {
    NavigationStack {
        ChatView(viewModel: ChatViewModel(), settingsStore: ModelSettingsStore(mode: .chat))
    }
}
