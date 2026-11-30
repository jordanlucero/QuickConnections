//
//  GenerationViewModel.swift
//  QuickConnections
//
//  Created by Jordan Lucero on 6/10/25.
//

import SwiftUI
import FoundationModels

/// The structured output for one round of QuickConnections generation.
@Generable
struct RelatedWords {
    @Guide(description: "Single words related to the input. Hyphenated compound words are allowed.", .maximumCount(25))
    var words: [String]
}

@Observable
final class GenerationViewModel {
    private(set) var generatedWords: [String] = []
    private(set) var isGenerating = false
    private(set) var availability = SystemLanguageModel.default.availability
    var errorMessage: String?

    private var session: LanguageModelSession?
    private var sessionConfiguration: SessionConfiguration?
    private var prewarmedSession: LanguageModelSession?
    private var prewarmedConfiguration: SessionConfiguration?
    private var currentInput = ""
    private var generationTask: Task<Void, Never>?

    private static let promptPrefix = "Generate related words for:"

    var isModelAvailable: Bool { availability == .available }

    func refreshAvailability() {
        availability = SystemLanguageModel.default.availability
    }

    /// Prepares a session for the next input. Call when the person starts typing,
    /// which usually leaves more than a second before they submit.
    func prewarm(settings: ModelSettings) {
        guard isModelAvailable, !isGenerating else { return }
        let session = LanguageModelSession(settings: settings)
        session.prewarm(promptPrefix: Prompt(Self.promptPrefix))
        prewarmedSession = session
        prewarmedConfiguration = settings.sessionConfiguration
    }

    func generate(for input: String, settings: ModelSettings, rounds: Int) {
        generationTask?.cancel()
        generationTask = Task {
            await runGeneration(for: input, settings: settings, rounds: rounds)
        }
    }

    func stop() {
        generationTask?.cancel()
    }

    func clearWords() {
        stop()
        withAnimation {
            generatedWords = []
        }
        currentInput = ""
        session = nil
    }

    private func runGeneration(for rawInput: String, settings: ModelSettings, rounds: Int) async {
        let input = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty, isModelAvailable else { return }

        errorMessage = nil

        // A new input starts over with a fresh session and an empty grid.
        if input.caseInsensitiveCompare(currentInput) != .orderedSame {
            currentInput = input
            withAnimation { generatedWords = [] }
            // currentSession(for:) rebuilds the prewarmed session if settings changed since.
            session = prewarmedSession
            sessionConfiguration = prewarmedConfiguration
            prewarmedSession = nil
            prewarmedConfiguration = nil
        }
        let session = currentSession(for: settings)

        isGenerating = true
        defer { isGenerating = false }

        var hasRecoveredFromFullContext = false
        var round = 0
        while round < rounds, !Task.isCancelled {
            let prompt = generatedWords.isEmpty
                ? "\(Self.promptPrefix) \(input)"
                : "Generate more words related to \(input) that you haven't listed yet."

            do {
                let response = try await session.respond(
                    to: prompt,
                    generating: RelatedWords.self,
                    options: settings.generationOptions,
                    contextOptions: settings.contextOptions(includeSchemaInPrompt: true)
                )
                await appendAnimated(response.content.words)
                round += 1
            } catch LanguageModelError.contextSizeExceeded(_) where !hasRecoveredFromFullContext {
                // Keep the instructions and the latest exchange, then retry this round.
                hasRecoveredFromFullContext = true
                trimTranscript(of: session)
            } catch is CancellationError {
                break
            } catch {
                // Words from earlier rounds are still useful, so only report the error when nothing was generated.
                if generatedWords.isEmpty {
                    errorMessage = ModelMessages.description(for: error)
                }
                break
            }
        }
    }

    /// Returns the current session, recreating it when the instructions or guardrails changed while keeping the conversation so far.
    private func currentSession(for settings: ModelSettings) -> LanguageModelSession {
        let configuration = settings.sessionConfiguration
        if let session, configuration == sessionConfiguration {
            return session
        }
        let newSession = LanguageModelSession(settings: settings)
        if let session, !session.transcript.history.isEmpty {
            newSession.transcript.history = session.transcript.history
        }
        session = newSession
        sessionConfiguration = configuration
        return newSession
    }

    private func trimTranscript(of session: LanguageModelSession) {
        let entries = Array(session.transcript)
        var kept: [Transcript.Entry] = []
        if let first = entries.first, case .instructions = first {
            kept.append(first)
        }
        kept.append(contentsOf: entries.dropFirst(kept.count).suffix(2))
        session.transcript = Transcript(entries: kept)
    }

    /// Adds new, non-duplicate words to the grid one at a time.
    private func appendAnimated(_ words: [String]) async {
        for word in words {
            let word = word.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            guard !word.isEmpty,
                  word.count <= 100,
                  !generatedWords.contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame })
            else { continue }

            try? await Task.sleep(for: .milliseconds(50))
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                generatedWords.append(word)
            }
        }
    }
}
