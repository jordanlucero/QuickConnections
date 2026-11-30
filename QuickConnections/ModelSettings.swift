//
//  ModelSettings.swift
//  QuickConnections
//

import Foundation
import FoundationModels
import Observation

/// How the model picks each token from its probability distribution.
enum SamplingStrategy: String, Codable, CaseIterable, Identifiable {
    case systemDefault
    case greedy
    case topK
    case topP

    var id: Self { self }

    var title: String {
        switch self {
        case .systemDefault: "System Default"
        case .greedy: "Greedy"
        case .topK: "Top-K"
        case .topP: "Top-P (Nucleus)"
        }
    }

    var explanation: String {
        switch self {
        case .systemDefault: "The system picks a reasonable sampling strategy."
        case .greedy: "Always picks the most likely token, producing the same response for the same input."
        case .topK: "Samples from a fixed number of the most likely tokens. Larger values increase variety."
        case .topP: "Samples from the smallest set of tokens whose combined probability reaches the threshold. Higher values increase variety."
        }
    }
}

/// The guardrail level applied to model input and output.
enum GuardrailsSetting: String, Codable, CaseIterable, Identifiable {
    case standard
    case permissive

    var id: Self { self }

    var title: String {
        switch self {
        case .standard: "Default"
        case .permissive: "Permissive"
        }
    }

    var guardrails: SystemLanguageModel.Guardrails {
        switch self {
        case .standard: .default
        case .permissive: .permissiveContentTransformations
        }
    }
}

/// How much reasoning the model may perform before responding.
enum ReasoningSetting: String, Codable, CaseIterable, Identifiable {
    case systemDefault
    case light
    case moderate
    case deep

    var id: Self { self }

    var title: String {
        switch self {
        case .systemDefault: "System Default"
        case .light: "Light"
        case .moderate: "Moderate"
        case .deep: "Deep"
        }
    }

    var level: ContextOptions.ReasoningLevel? {
        switch self {
        case .systemDefault: nil
        case .light: .light
        case .moderate: .moderate
        case .deep: .deep
        }
    }
}

/// Every runtime parameter of the on-device model that a person can customize.
struct ModelSettings: Codable, Equatable {
    var instructions: String
    var usesCustomTemperature: Bool
    var temperature: Double
    var samplingStrategy: SamplingStrategy = .systemDefault
    var topK: Int = 40
    var topP: Double = 0.9
    var usesFixedSeed = false
    var seed: UInt64 = 42
    var limitsResponseTokens = false
    var maximumResponseTokens = 512
    var guardrails: GuardrailsSetting = .standard
    var reasoningLevel: ReasoningSetting = .systemDefault

    /// The model configured with the selected guardrails.
    var model: SystemLanguageModel {
        SystemLanguageModel(useCase: .general, guardrails: guardrails.guardrails)
    }

    var samplingMode: GenerationOptions.SamplingMode? {
        let seed = usesFixedSeed ? seed : nil
        switch samplingStrategy {
        case .systemDefault: return nil
        case .greedy: return .greedy
        case .topK: return .random(top: topK, seed: seed)
        case .topP: return .random(probabilityThreshold: topP, seed: seed)
        }
    }

    /// Options that control token sampling for each request. `nil` values defer to the system.
    var generationOptions: GenerationOptions {
        GenerationOptions(
            samplingMode: samplingMode,
            temperature: usesCustomTemperature ? temperature : nil,
            maximumResponseTokens: limitsResponseTokens ? maximumResponseTokens : nil
        )
    }

    /// Options that control how the model is prompted. Reasoning is only requested when the model reports that it supports it.
    func contextOptions(includeSchemaInPrompt: Bool? = nil) -> ContextOptions {
        let supportsReasoning = SystemLanguageModel.default.capabilities.contains(.reasoning)
        return ContextOptions(
            includeSchemaInPrompt: includeSchemaInPrompt,
            reasoningLevel: supportsReasoning ? reasoningLevel.level : nil
        )
    }

    /// The editable instructions plus the locale phrase Apple recommends for people outside U.S. English.
    var fullInstructions: String? {
        let parts = [instructions.trimmingCharacters(in: .whitespacesAndNewlines), Self.localeInstructions]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
    }

    /// The settings that require a new session when they change, as opposed to generation options, which apply per request.
    var sessionConfiguration: SessionConfiguration {
        SessionConfiguration(instructions: fullInstructions, guardrails: guardrails)
    }

    private static var localeInstructions: String? {
        let locale = Locale.current
        if Locale.Language(identifier: "en_US").isEquivalent(to: locale.language) {
            return nil
        }
        // This exact phrase comes from the model's training.
        return "The person's locale is \(locale.identifier)."
    }
}

struct SessionConfiguration: Equatable {
    var instructions: String?
    var guardrails: GuardrailsSetting
}

extension LanguageModelSession {
    /// Creates a session from the given settings.
    convenience init(settings: ModelSettings) {
        self.init(model: settings.model, instructions: settings.fullInstructions)
    }
}

/// Persists the settings for one app mode in user defaults.
@Observable
final class ModelSettingsStore {
    enum Mode: String {
        case quickConnections
        case chat
    }

    let mode: Mode
    let defaults: ModelSettings

    var settings: ModelSettings {
        didSet { persist() }
    }

    private var storageKey: String { "modelSettings.\(mode.rawValue)" }

    init(mode: Mode) {
        self.mode = mode
        let defaults = Self.defaultSettings(for: mode)
        self.defaults = defaults

        if let data = UserDefaults.standard.data(forKey: "modelSettings.\(mode.rawValue)"),
           let saved = try? JSONDecoder().decode(ModelSettings.self, from: data) {
            settings = saved
        } else {
            settings = defaults
        }
    }

    func resetInstructions() {
        settings.instructions = defaults.instructions
    }

    func resetToDefaults() {
        settings = defaults
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private static func defaultSettings(for mode: Mode) -> ModelSettings {
        switch mode {
        case .quickConnections:
            ModelSettings(
                instructions: """
                    You generate words related to the word or phrase the person provides. \
                    Include synonyms, associated concepts, and closely related terms.
                    Each item MUST be a single word. Hyphenated compound words are acceptable.
                    Never repeat a word you already generated in this conversation.
                    """,
                // A higher temperature produces more varied, creative connections.
                usesCustomTemperature: true,
                temperature: 1.0
            )
        case .chat:
            ModelSettings(
                instructions: "You are a helpful, friendly assistant. Answer clearly and concisely.",
                usesCustomTemperature: false,
                temperature: 0.7
            )
        }
    }
}
