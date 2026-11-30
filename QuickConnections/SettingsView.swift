//
//  SettingsView.swift
//  QuickConnections
//
//  Created by Jordan Lucero on 6/11/25.
//

import SwiftUI
import FoundationModels

struct SettingsView: View {
    @Bindable var store: ModelSettingsStore
    @AppStorage("generationCount") private var generationCount = 5
    @Environment(\.dismiss) private var dismiss

    private let model = SystemLanguageModel.default

    private var isQuickConnections: Bool { store.mode == .quickConnections }

    var body: some View {
        #if os(macOS)
        // Shown as a pane of the Settings window, which provides its own title and close button.
        form
            .formStyle(.grouped)
        #else
        NavigationStack {
            form
                .navigationTitle(isQuickConnections ? "QuickConnections Settings" : "Chat Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "checkmark")
                        }
                        #if os(visionOS)
                        .buttonStyle(.borderedProminent)
                        #else
                        .buttonStyle(.glassProminent)
                        #endif
                    }
                }
        }
        #endif
    }

    private var form: some View {
        Form {
            if isQuickConnections {
                generationCountSection
            }
            instructionsSection
            temperatureSection
            samplingSection
            responseLengthSection
            if model.capabilities.contains(.reasoning) {
                reasoningSection
            }
            safetySection
            modelInfoSection

            Section {
                Button("Reset All Settings", role: .destructive) {
                    store.resetToDefaults()
                    if isQuickConnections {
                        generationCount = 5
                    }
                }
            }
        }
    }

    private var generationCountSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 16) {
                Text("Number of Generations")
                    .font(.headline)

                Text("\(generationCount) generations")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                // Slider with tick marks
                Slider(value: Binding(
                    get: { Double(generationCount) },
                    set: { generationCount = Int($0) }
                ), in: 3...10, step: 1) {
                    EmptyView()
                } minimumValueLabel: {
                    Text("3").font(.caption)
                } maximumValueLabel: {
                    Text("10").font(.caption)
                }
                // Additional generations may cause some versions of the Foundation Model to behave erratically.
            }
            .padding(.vertical, 8)
        } footer: {
            Text("Controls how many rounds of word generation occur for each input.")
        }
    }

    private var instructionsSection: some View {
        Section {
            TextEditor(text: $store.settings.instructions)
                .frame(minHeight: 140)
            Button("Reset to Default") {
                store.resetInstructions()
            }
            .disabled(store.settings.instructions == store.defaults.instructions)
        } header: {
            Text("Instructions")
        } footer: {
            if isQuickConnections {
                Text("Instructions act as the system prompt and guide the model for the whole session. Changes apply to your next generation.")
            } else {
                Text("Instructions act as the system prompt and guide the model for the whole session. Changes apply to your next message.")
            }
        }
    }

    private var temperatureSection: some View {
        Section {
            Toggle("Custom Temperature", isOn: $store.settings.usesCustomTemperature)
            if store.settings.usesCustomTemperature {
                LabeledContent("Temperature", value: store.settings.temperature, format: .number.precision(.fractionLength(2)))
                Slider(value: $store.settings.temperature, in: 0...1, step: 0.05) {
                    Text("Temperature")
                } minimumValueLabel: {
                    Text("0").font(.caption)
                } maximumValueLabel: {
                    Text("1").font(.caption)
                }
            }
        } header: {
            Text("Temperature")
        } footer: {
            Text("Lower values make responses more predictable. Higher values give the model more creative license. When off, the system chooses a value.")
        }
    }

    private var samplingSection: some View {
        Section {
            Picker("Sampling", selection: $store.settings.samplingStrategy) {
                ForEach(SamplingStrategy.allCases) { strategy in
                    Text(strategy.title).tag(strategy)
                }
            }

            switch store.settings.samplingStrategy {
            case .topK:
                Stepper("Top-K: \(store.settings.topK)", value: $store.settings.topK, in: 1...100)
            case .topP:
                LabeledContent("Threshold", value: store.settings.topP, format: .number.precision(.fractionLength(2)))
                Slider(value: $store.settings.topP, in: 0.05...1, step: 0.05) {
                    Text("Threshold")
                }
            case .systemDefault, .greedy:
                EmptyView()
            }

            if store.settings.samplingStrategy == .topK || store.settings.samplingStrategy == .topP {
                Toggle("Fixed Seed", isOn: $store.settings.usesFixedSeed)
                if store.settings.usesFixedSeed {
                    TextField("Seed", value: $store.settings.seed, format: .number)
                        #if !os(macOS)
                        .keyboardType(.numberPad)
                        #endif
                }
            }
        } header: {
            Text("Sampling")
        } footer: {
            Text(store.settings.samplingStrategy.explanation
                 + (store.settings.usesFixedSeed && store.settings.samplingStrategy != .greedy && store.settings.samplingStrategy != .systemDefault
                    ? " A fixed seed makes output more repeatable, though not guaranteed to be identical."
                    : ""))
        }
    }

    private var responseLengthSection: some View {
        Section {
            Toggle("Limit Response Length", isOn: $store.settings.limitsResponseTokens)
            if store.settings.limitsResponseTokens {
                Stepper("\(store.settings.maximumResponseTokens) tokens",
                        value: $store.settings.maximumResponseTokens,
                        in: 32...4096,
                        step: 32)
            }
        } header: {
            Text("Response Length")
        } footer: {
            Text("Stops the model after this many tokens. A strict limit can cut off responses or produce malformed results.")
        }
    }

    private var reasoningSection: some View {
        Section {
            Picker("Reasoning Level", selection: $store.settings.reasoningLevel) {
                ForEach(ReasoningSetting.allCases) { level in
                    Text(level.title).tag(level)
                }
            }
        } header: {
            Text("Reasoning")
        } footer: {
            Text("Deeper reasoning takes longer and uses more of the context window, but can improve answers to complex requests.")
        }
    }

    @ViewBuilder
    private var safetySection: some View {
        if isQuickConnections {
            Section("Guardrails") {
                Text("QuickConnections uses guided generation to produce its word list, so the default safety guardrails always apply.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } else {
            Section {
                Picker("Guardrails", selection: $store.settings.guardrails) {
                    ForEach(GuardrailsSetting.allCases) { setting in
                        Text(setting.title).tag(setting)
                    }
                }
            } header: {
                Text("Guardrails")
            } footer: {
                Text("Permissive guardrails let the model work with sensitive source material, like text containing profanity. The model may still decline some requests.")
            }
        }
    }

    private var modelInfoSection: some View {
        Section("Model") {
            // The variant name can be empty until the model has loaded once.
            if !model.variant.displayName.isEmpty {
                LabeledContent("Variant", value: model.variant.displayName)
            }
            LabeledContent("Context Size", value: "\(model.contextSize.formatted()) tokens")
        }
    }
}

#if os(macOS)
/// The app's Settings window (⌘,), with one pane per mode.
struct MacSettingsView: View {
    let quickConnectionsSettings: ModelSettingsStore
    let chatSettings: ModelSettingsStore

    var body: some View {
        TabView {
            Tab("QuickConnections", systemImage: "sparkles.rectangle.stack") {
                SettingsView(store: quickConnectionsSettings)
            }

            Tab("Chat", systemImage: "bubble.left.and.text.bubble.right") {
                SettingsView(store: chatSettings)
            }
        }
        .frame(width: 520, height: 640)
    }
}
#endif

#Preview {
    SettingsView(store: ModelSettingsStore(mode: .chat))
}
