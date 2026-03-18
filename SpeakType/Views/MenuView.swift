//
//  MenuView.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import SwiftUI

struct MenuView: View {
    @ObservedObject var appState: AppState
    let coordinator: AppCoordinator
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // MARK: - Status Header
            statusHeader
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 8)
            
            Divider()
            
            // MARK: - Model State
            modelSection
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            
            Divider()
            
            // MARK: - Permissions
            permissionsSection
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            
            // MARK: - Last Transcription
            if !appState.lastTranscription.isEmpty {
                Divider()
                lastTranscriptionSection
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }
            
            Divider()
            
            // MARK: - Quit
            Button(action: {
                NSApplication.shared.terminate(nil)
            }) {
                HStack {
                    Text("Quit SpeakType")
                    Spacer()
                    Text("⌘Q")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .frame(width: 280)
        .onAppear {
            coordinator.refreshPermissions()
        }
    }
    
    // MARK: - Status Header
    
    @ViewBuilder
    private var statusHeader: some View {
        HStack(spacing: 8) {
            statusIcon
            
            VStack(alignment: .leading, spacing: 2) {
                Text("SpeakType")
                    .font(.headline)
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
        }
    }
    
    @ViewBuilder
    private var statusIcon: some View {
        if appState.isRecording {
            Image(systemName: "mic.fill")
                .foregroundStyle(.red)
                .font(.title2)
                .symbolEffect(.pulse, isActive: true)
        } else if appState.isTranscribing {
            Image(systemName: "waveform.circle")
                .foregroundStyle(.orange)
                .font(.title2)
                .symbolEffect(.variableColor, isActive: true)
        } else {
            Image(systemName: "mic")
                .foregroundStyle(.primary)
                .font(.title2)
        }
    }
    
    private var statusText: String {
        if appState.isRecording {
            return "Recording... Release Fn to stop"
        } else if appState.isTranscribing {
            return "Transcribing..."
        } else if appState.modelState == .ready {
            return "Ready — Hold Fn to dictate"
        } else {
            return "Initializing..."
        }
    }
    
    // MARK: - Model Section
    
    @ViewBuilder
    private var modelSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("AI Model")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            
            switch appState.modelState {
            case .uninitialized:
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Initializing...")
                        .font(.caption)
                }
                
            case .downloading:
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: appState.downloadProgress)
                        .progressViewStyle(.linear)
                    Text("Downloading model… \(Int(appState.downloadProgress * 100))%")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                
            case .ready:
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                    Text("whisper-base.en loaded")
                        .font(.caption)
                }
                
            case .error(let message):
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.caption)
                    Text(message)
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
            }
        }
    }
    
    // MARK: - Permissions Section
    
    @ViewBuilder
    private var permissionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Permissions")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            
            // Microphone
            permissionRow(
                icon: appState.micPermissionGranted ? "mic.fill" : "mic.slash.fill",
                label: "Microphone",
                granted: appState.micPermissionGranted,
                action: {
                    Task {
                        _ = await coordinator.permissionsManager.requestMicrophonePermission()
                        coordinator.refreshPermissions()
                    }
                }
            )
            
            // Accessibility
            permissionRow(
                icon: appState.accessibilityPermissionGranted ? "keyboard.fill" : "keyboard",
                label: "Accessibility",
                granted: appState.accessibilityPermissionGranted,
                action: {
                    coordinator.permissionsManager.openAccessibilitySettings()
                    // Poll for change after user grants
                    Task {
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        coordinator.refreshPermissions()
                    }
                }
            )
        }
    }
    
    @ViewBuilder
    private func permissionRow(icon: String, label: String, granted: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(granted ? .green : .red)
                .font(.caption)
                .frame(width: 16)
            
            Text(label)
                .font(.caption)
            
            Spacer()
            
            if granted {
                Text("Granted")
                    .font(.caption2)
                    .foregroundStyle(.green)
            } else {
                Button("Grant") {
                    action()
                }
                .font(.caption2)
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
    }
    
    // MARK: - Last Transcription
    
    @ViewBuilder
    private var lastTranscriptionSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Last Transcription")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            
            Text(appState.lastTranscription)
                .font(.caption)
                .lineLimit(3)
                .textSelection(.enabled)
        }
    }
}
