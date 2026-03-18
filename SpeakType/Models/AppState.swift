//
//  AppState.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import Foundation

// MARK: - Model State

enum ModelState: Equatable {
    case uninitialized
    case downloading
    case ready
    case error(String)
}

// MARK: - App State

@MainActor
final class AppState: ObservableObject {
    @Published var isRecording: Bool = false
    @Published var isTranscribing: Bool = false
    @Published var modelState: ModelState = .uninitialized
    @Published var downloadProgress: Double = 0.0
    
    /// Last transcribed text (shown in menu for debugging)
    @Published var lastTranscription: String = ""
    
    /// Permission states
    @Published var micPermissionGranted: Bool = false
    @Published var accessibilityPermissionGranted: Bool = false
}
