//
//  ModelMessages.swift
//  QuickConnections
//

import Foundation
import FoundationModels

/// User-facing text for model availability states and generation errors.
enum ModelMessages {
    /// A description of why the model can't be used, or `nil` when it's available.
    static func unavailableReason(for availability: SystemLanguageModel.Availability) -> String? {
        switch availability {
        case .available:
            return nil
        case .unavailable(.deviceNotEligible):
            return "This device doesn't support Apple Intelligence."
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Turn on Apple Intelligence in Settings to use the on-device model."
        case .unavailable(.modelNotReady):
            return "The on-device model's assets aren't available yet. Try again in a little while."
        case .unavailable:
            return "The on-device model isn't available right now."
        }
    }

    static func description(for error: any Error) -> String {
        if let error = error as? LanguageModelError {
            switch error {
            case .guardrailViolation:
                return "The request or response triggered the model's safety guardrails. Try rephrasing."
            case .refusal:
                return "The model declined to respond to this request."
            case .unsupportedLanguageOrLocale:
                return "The language of your input isn't supported by the on-device model."
            case .contextSizeExceeded:
                return "The conversation is too long for the model's context window."
            case .rateLimited:
                return "The model is busy. Wait a moment and try again."
            default:
                break
            }
        }
        if error is SystemLanguageModel.Error {
            return "The on-device model's assets aren't available yet. Try again in a little while."
        }
        return error.localizedDescription
    }
}
