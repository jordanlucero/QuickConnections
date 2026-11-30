//
//  ChatViewModel.swift
//  QuickConnections
//

import Foundation
import FoundationModels

struct ChatMessage: Identifiable, Equatable {
    enum Role {
        case user
        case assistant
        /// A status note from the app, such as when older messages are dropped.
        case notice
    }

    let id = UUID()
    let role: Role
    var text: String
    var isError = false
}

@Observable
final class ChatViewModel {
    private(set) var messages: [ChatMessage] = []
    private(set) var isResponding = false
    private(set) var availability = SystemLanguageModel.default.availability

    private var session: LanguageModelSession?
    private var sessionConfiguration: SessionConfiguration?
    private var responseTask: Task<Void, Never>?

    var isModelAvailable: Bool { availability == .available }

    func refreshAvailability() {
        availability = SystemLanguageModel.default.availability
    }

    /// Loads the model ahead of the first message. Call when the person starts typing.
    func prewarm(settings: ModelSettings) {
        guard isModelAvailable, !isResponding else { return }
        currentSession(for: settings).prewarm()
    }

    func send(_ rawText: String, settings: ModelSettings) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, isModelAvailable, !isResponding else { return }

        responseTask = Task {
            await respond(to: text, settings: settings)
        }
    }

    func stop() {
        responseTask?.cancel()
    }

    func newChat() {
        stop()
        messages = []
        session = nil
        sessionConfiguration = nil
    }

    private func respond(to text: String, settings: ModelSettings) async {
        messages.append(ChatMessage(role: .user, text: text))
        let session = currentSession(for: settings)

        isResponding = true
        defer { isResponding = false }

        var hasRecoveredFromFullContext = false
        while true {
            messages.append(ChatMessage(role: .assistant, text: ""))
            let replyIndex = messages.count - 1

            do {
                let stream = session.streamResponse(
                    to: text,
                    options: settings.generationOptions,
                    contextOptions: settings.contextOptions()
                )
                for try await snapshot in stream {
                    messages[replyIndex].text = snapshot.content
                }
                if Task.isCancelled {
                    markStopped(at: replyIndex)
                }
                return
            } catch LanguageModelError.contextSizeExceeded(_) where !hasRecoveredFromFullContext {
                // Keep the instructions and the latest exchange, tell the person, and retry.
                hasRecoveredFromFullContext = true
                messages.remove(at: replyIndex)
                trimTranscript(of: session)
                messages.append(ChatMessage(
                    role: .notice,
                    text: "Earlier messages were removed from the model's memory to make room."
                ))
            } catch is CancellationError {
                markStopped(at: replyIndex)
                return
            } catch {
                messages[replyIndex].text = ModelMessages.description(for: error)
                messages[replyIndex].isError = true
                return
            }
        }
    }

    private func markStopped(at index: Int) {
        if messages[index].text.isEmpty {
            messages.remove(at: index)
        }
        messages.append(ChatMessage(role: .notice, text: "Response stopped."))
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
}
