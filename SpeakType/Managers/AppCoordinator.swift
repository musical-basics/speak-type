//
//  AppCoordinator.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import AppKit
import Foundation

@MainActor
final class AppCoordinator: ObservableObject {
    
    // MARK: - Managers
    
    let appState: AppState
    let permissionsManager: PermissionsManager
    let hotkeyManager: HotkeyManager
    let audioManager: AudioManager
    let whisperManager: WhisperManager
    let textInjector: TextInjector
    
    // MARK: - Sounds
    
    private let startSound = NSSound(named: "Tink")
    private let stopSound = NSSound(named: "Pop")
    
    // MARK: - Init
    
    init() {
        self.appState = AppState()
        self.permissionsManager = PermissionsManager()
        self.hotkeyManager = HotkeyManager()
        self.audioManager = AudioManager()
        self.whisperManager = WhisperManager()
        self.textInjector = TextInjector()
        
        setupHotkeyBindings()
    }
    
    // MARK: - Setup
    
    /// Wire Fn key press/release to recording start/stop
    private func setupHotkeyBindings() {
        hotkeyManager.onKeyDown = { [weak self] in
            Task { @MainActor in
                self?.handleFnDown()
            }
        }
        
        hotkeyManager.onKeyUp = { [weak self] in
            Task { @MainActor in
                self?.handleFnUp()
            }
        }
    }
    
    /// Called on app launch — check permissions and initialize model
    func bootstrap() async {
        // Check permissions
        appState.micPermissionGranted = permissionsManager.checkMicrophonePermission()
        appState.accessibilityPermissionGranted = permissionsManager.checkAccessibilityPermission()
        
        // Request mic if not yet determined
        if !appState.micPermissionGranted {
            appState.micPermissionGranted = await permissionsManager.requestMicrophonePermission()
        }
        
        // Prompt accessibility if not granted
        if !appState.accessibilityPermissionGranted {
            permissionsManager.promptAccessibilityPermission()
        }
        
        // Start hotkey monitoring
        hotkeyManager.startMonitoring()
        
        // Initialize WhisperKit model
        await whisperManager.initializeModel(appState: appState)
    }
    
    /// Refresh permission states (called periodically from UI)
    func refreshPermissions() {
        appState.micPermissionGranted = permissionsManager.checkMicrophonePermission()
        appState.accessibilityPermissionGranted = permissionsManager.checkAccessibilityPermission()
    }
    
    // MARK: - Fn Key Handlers
    
    private func handleFnDown() {
        // Guard: only if model ready and not already recording/transcribing
        guard appState.modelState == .ready,
              !appState.isRecording,
              !appState.isTranscribing else {
            print("[AppCoordinator] Ignoring Fn down — model not ready or already busy")
            return
        }
        
        // Verify permissions
        guard permissionsManager.checkMicrophonePermission() else {
            print("[AppCoordinator] Mic permission denied, ignoring Fn press")
            return
        }
        
        // Start recording
        do {
            try audioManager.startRecording()
            appState.isRecording = true
            startSound?.play()
            print("[AppCoordinator] 🎙️ Recording started")
        } catch {
            print("[AppCoordinator] Failed to start recording: \(error.localizedDescription)")
        }
    }
    
    private func handleFnUp() {
        guard appState.isRecording else { return }
        
        // Stop recording
        appState.isRecording = false
        stopSound?.play()
        print("[AppCoordinator] ⏹️ Recording stopped")
        
        // Get audio frames
        guard let audioFrames = audioManager.stopRecording() else {
            print("[AppCoordinator] No audio captured (silence or empty)")
            return
        }
        
        // Begin transcription pipeline
        appState.isTranscribing = true
        
        Task {
            defer {
                Task { @MainActor in
                    self.appState.isTranscribing = false
                }
            }
            
            do {
                let text = try await whisperManager.transcribe(audioFrames: audioFrames)
                
                guard !text.isEmpty else {
                    print("[AppCoordinator] Transcription was empty (hallucination filtered)")
                    return
                }
                
                // Update last transcription for display
                await MainActor.run {
                    self.appState.lastTranscription = text
                }
                
                // Inject text into foreground app
                await textInjector.inject(text: text)
                
                print("[AppCoordinator] ✅ Pipeline complete: \"\(text.prefix(80))\"")
                
            } catch {
                print("[AppCoordinator] Transcription failed: \(error.localizedDescription)")
            }
        }
    }
}
