//
//  WhisperManager.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import Foundation
import WhisperKit

@MainActor
final class WhisperManager {
    
    // MARK: - Properties
    
    private var whisperKit: WhisperKit?
    private let modelName = "openai_whisper-base.en"
    
    /// Known Whisper hallucination phrases on silence/static
    private let hallucinationPhrases: Set<String> = [
        "Thank you for watching.",
        "Thank you for watching!",
        "Thanks for watching.",
        "Thanks for watching!",
        "Subtitles by Amara.org",
        "Subtitles by the Amara.org community",
        "Thank you.",
        "Thank you!",
        "Thanks.",
        "[BLANK_AUDIO]",
        "(blank audio)",
        "you",
        "You",
        "...",
        "The End.",
        "Bye.",
        "Bye!",
        "",
    ]
    
    /// Spoken punctuation replacement map
    private let punctuationCommands: [(spoken: String, replacement: String)] = [
        ("new line", "\n"),
        ("newline", "\n"),
        ("new paragraph", "\n\n"),
        ("period", "."),
        ("full stop", "."),
        ("comma", ","),
        ("question mark", "?"),
        ("exclamation mark", "!"),
        ("exclamation point", "!"),
        ("colon", ":"),
        ("semicolon", ";"),
        ("open quote", "\""),
        ("close quote", "\""),
        ("open parenthesis", "("),
        ("close parenthesis", ")"),
        ("dash", "—"),
        ("hyphen", "-"),
        ("ellipsis", "…"),
    ]
    
    // MARK: - Initialization
    
    /// Initialize WhisperKit and download/load the model
    func initializeModel(appState: AppState) async {
        do {
            appState.modelState = .downloading
            appState.downloadProgress = 0.0
            
            print("[WhisperManager] Initializing WhisperKit with model: \(modelName)")
            
            let config = WhisperKitConfig(
                model: modelName,
                verbose: true,
                logLevel: .debug,
                prewarm: true,
                load: true
            )
            
            let kit = try await WhisperKit(config)
            self.whisperKit = kit
            
            appState.modelState = .ready
            appState.downloadProgress = 1.0
            print("[WhisperManager] Model ready: \(modelName)")
            
        } catch {
            print("[WhisperManager] Failed to initialize: \(error.localizedDescription)")
            appState.modelState = .error(error.localizedDescription)
        }
    }
    
    // MARK: - Transcription
    
    /// Transcribe audio frames (16kHz Float array) to text
    func transcribe(audioFrames: [Float]) async throws -> String {
        guard let whisperKit = whisperKit else {
            throw WhisperManagerError.modelNotReady
        }
        
        print("[WhisperManager] Transcribing \(audioFrames.count) frames...")
        
        let results = try await whisperKit.transcribe(
            audioArray: audioFrames
        )
        
        // Combine all segments into one string
        let rawText = results.map { $0.text }.joined(separator: " ")
        
        print("[WhisperManager] Raw transcription: \"\(rawText)\"")
        
        // Apply hallucination filter
        let filtered = filterHallucinations(rawText)
        guard !filtered.isEmpty else {
            print("[WhisperManager] Transcription was a hallucination, discarding")
            return ""
        }
        
        // Apply text formatting
        let formatted = formatText(filtered)
        print("[WhisperManager] Final text: \"\(formatted)\"")
        
        return formatted
    }
    
    // MARK: - Filtering & Formatting
    
    /// Strip known Whisper hallucination phrases
    private func filterHallucinations(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if hallucinationPhrases.contains(trimmed) {
            return ""
        }
        
        return trimmed
    }
    
    /// Replace spoken punctuation commands with actual punctuation
    private func formatText(_ text: String) -> String {
        var result = text
        
        // Case-insensitive replacement of spoken punctuation
        for command in punctuationCommands {
            // Use word boundary matching to avoid replacing substrings
            result = result.replacingOccurrences(
                of: "\\b\(NSRegularExpression.escapedPattern(for: command.spoken))\\b",
                with: command.replacement,
                options: [.regularExpression, .caseInsensitive]
            )
        }
        
        // Clean up extra whitespace around punctuation
        result = result.replacingOccurrences(of: " \\.", with: ".", options: .regularExpression)
        result = result.replacingOccurrences(of: " ,", with: ",")
        result = result.replacingOccurrences(of: " !", with: "!")
        result = result.replacingOccurrences(of: " \\?", with: "?", options: .regularExpression)
        result = result.replacingOccurrences(of: " :", with: ":")
        result = result.replacingOccurrences(of: " ;", with: ";")
        
        // Final trim
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        
        return result
    }
}

// MARK: - Errors

enum WhisperManagerError: LocalizedError {
    case modelNotReady
    
    var errorDescription: String? {
        switch self {
        case .modelNotReady:
            return "WhisperKit model is not loaded yet. Please wait for initialization."
        }
    }
}
