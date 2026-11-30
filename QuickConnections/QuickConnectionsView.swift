//
//  QuickConnectionsView.swift
//  QuickConnections
//

import SwiftUI

struct QuickConnectionsView: View {
    @Bindable var viewModel: GenerationViewModel
    let settingsStore: ModelSettingsStore

    @AppStorage("generationCount") private var generationCount = 5
    @State private var textInput = ""
    @State private var showingWordLimitAlert = false
    @State private var showingSettingsSheet = false
    @State private var showingInfoSheet = false
    @FocusState private var isInputFocused: Bool

    private let columns = [
        GridItem(.adaptive(minimum: 100, maximum: 200), spacing: 12)
    ]

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            #if !os(macOS)
            // On macOS, Settings (⌘,) and About live in the app menu instead.
            .toolbar {
                ToolbarOverflowMenu {
                    Button("Settings", systemImage: "gearshape") {
                        showingSettingsSheet = true
                    }

                    Button("About", systemImage: "info.circle") {
                        showingInfoSheet = true
                    }
                }
            }
            #endif
            .safeAreaBar(edge: .bottom) {
                inputBar
            }
            #if os(macOS)
            // Mac users expect to start typing as soon as the window opens.
            .defaultFocus($isInputFocused, true)
            #endif
            .alert("Word Limit Exceeded", isPresented: $showingWordLimitAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("You can only enter up to two words.")
            }
            .alert("Generation Error", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            #if !os(macOS)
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
        } else if !viewModel.generatedWords.isEmpty {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    // Words are de-duplicated before they're added, so each is a stable identity.
                    ForEach(viewModel.generatedWords, id: \.self) { word in
                        WordBubble(word: word)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            #if !os(visionOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
        } else if viewModel.isGenerating {
            ProgressView("Generating related words…")
        } else {
            ContentUnavailableView(
                "Enter a word to generate connections!",
                systemImage: "sparkles.rectangle.stack"
            )
        }
    }

    private var inputBar: some View {
        InputBar(
            actionTitle: "Generate",
            actionSystemImage: "sparkles",
            canPerformAction: !textInput.trimmingCharacters(in: .whitespaces).isEmpty && viewModel.isModelAvailable,
            isBusy: viewModel.isGenerating,
            action: generateWords,
            stop: viewModel.stop
        ) {
            TextField("Enter a word", text: $textInput)
                .focused($isInputFocused)
                .submitLabel(.go)
                .onChange(of: textInput) { oldValue, newValue in
                    // Typing a new word is a strong signal a request is coming soon.
                    if oldValue.isEmpty && !newValue.isEmpty {
                        viewModel.prewarm(settings: settingsStore.settings)
                    }

                    // Check if more than two words
                    let words = newValue.split(separator: " ").filter { !$0.isEmpty }
                    if words.count > 2 {
                        // Revert to the old value
                        textInput = oldValue
                        showingWordLimitAlert = true
                    }
                }
                .onSubmit(generateWords)
                .disabled(viewModel.isGenerating || !viewModel.isModelAvailable)
        }
    }

    private func generateWords() {
        isInputFocused = false
        viewModel.generate(for: textInput, settings: settingsStore.settings, rounds: generationCount)
    }
}

struct WordBubble: View {
    let word: String
    @State private var isPressed = false

    var body: some View {
        Text(word)
            .font(.callout)
            .fontWeight(.medium)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.accentColor.opacity(0.15))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(Color.accentColor.opacity(0.3), lineWidth: 1)
                    )
            )
            #if os(visionOS)
            // Give the bubble gaze feedback since it responds to taps.
            .contentShape(.hoverEffect, .rect(cornerRadius: 20))
            .hoverEffect()
            #endif
            .scaleEffect(isPressed ? 0.95 : 1.0)
            .onTapGesture {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    isPressed = true
                } completion: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        isPressed = false
                    }
                }
            }
    }
}

#Preview {
    NavigationStack {
        QuickConnectionsView(
            viewModel: GenerationViewModel(),
            settingsStore: ModelSettingsStore(mode: .quickConnections)
        )
    }
}
