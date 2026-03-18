//
//  HotkeyManager.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import AppKit

final class HotkeyManager {
    
    // MARK: - Callbacks
    
    var onKeyDown: (() -> Void)?
    var onKeyUp: (() -> Void)?
    
    // MARK: - Internal State
    
    /// Tracks whether Fn is currently held to prevent duplicate fires
    private var isFnPressed: Bool = false
    
    /// Event monitor references for cleanup
    private var globalMonitor: Any?
    private var localMonitor: Any?
    
    // MARK: - Setup
    
    /// Install both global and local event monitors for .flagsChanged
    func startMonitoring() {
        guard globalMonitor == nil else { return } // Already monitoring
        
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handleFlagsChanged(event)
        }
        
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handleFlagsChanged(event)
            return event
        }
        
        print("[HotkeyManager] Started monitoring Fn key (global + local)")
    }
    
    /// Remove event monitors
    func stopMonitoring() {
        if let globalMonitor = globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor = localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        isFnPressed = false
        print("[HotkeyManager] Stopped monitoring")
    }
    
    // MARK: - Event Handling
    
    private func handleFlagsChanged(_ event: NSEvent) {
        let fnPressed = event.modifierFlags.contains(.function)
        
        if fnPressed && !isFnPressed {
            // Fn key just pressed
            isFnPressed = true
            onKeyDown?()
        } else if !fnPressed && isFnPressed {
            // Fn key just released
            isFnPressed = false
            onKeyUp?()
        }
    }
    
    deinit {
        stopMonitoring()
    }
}
