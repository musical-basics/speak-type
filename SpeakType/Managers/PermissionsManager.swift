//
//  PermissionsManager.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import AVFoundation
import AppKit

final class PermissionsManager {
    
    // MARK: - Microphone
    
    /// Check current microphone authorization status
    func checkMicrophonePermission() -> Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        return status == .authorized
    }
    
    /// Request microphone permission from the user
    func requestMicrophonePermission() async -> Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        
        switch status {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        case .denied, .restricted:
            // Open System Settings to let user grant manually
            await MainActor.run {
                openMicrophoneSettings()
            }
            return false
        @unknown default:
            return false
        }
    }
    
    /// Open microphone privacy settings
    @MainActor
    private func openMicrophoneSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }
    
    // MARK: - Accessibility
    
    /// Check if Accessibility permission is granted (AXIsProcessTrusted)
    func checkAccessibilityPermission() -> Bool {
        return AXIsProcessTrusted()
    }
    
    /// Prompt the user to grant Accessibility permission.
    /// This opens System Settings → Privacy & Security → Accessibility.
    @MainActor
    func promptAccessibilityPermission() {
        // AXIsProcessTrustedWithOptions can show the native prompt
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }
    
    /// Open the Accessibility pane in System Settings directly
    @MainActor
    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
