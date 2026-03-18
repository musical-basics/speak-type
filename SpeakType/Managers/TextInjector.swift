//
//  TextInjector.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import AppKit
import CoreGraphics

final class TextInjector {
    
    // MARK: - Clipboard Cache
    
    /// Cached clipboard items for restoring after paste
    private var cachedPasteboardItems: [NSPasteboardItem]?
    private var cachedChangeCount: Int = 0
    
    // MARK: - Master Inject
    
    /// Full injection pipeline: save clipboard → write text → paste → restore clipboard
    func inject(text: String) async {
        guard !text.isEmpty else {
            print("[TextInjector] Empty text, skipping injection")
            return
        }
        
        print("[TextInjector] Injecting text: \"\(text.prefix(50))...\"")
        
        saveClipboard()
        writeToClipboard(text: text)
        simulatePaste()
        
        // CRITICAL: Wait 150ms for the foreground app to process the paste
        // This is the golden sweet spot — too short and macOS pastes the old clipboard
        try? await Task.sleep(nanoseconds: 150_000_000)
        
        restoreClipboard()
        
        print("[TextInjector] Injection complete")
    }
    
    // MARK: - Clipboard Operations
    
    /// Save the current clipboard contents so we can restore them after pasting
    private func saveClipboard() {
        let pasteboard = NSPasteboard.general
        cachedChangeCount = pasteboard.changeCount
        
        // Deep-copy pasteboard items
        guard let items = pasteboard.pasteboardItems else {
            cachedPasteboardItems = nil
            return
        }
        
        var savedItems: [NSPasteboardItem] = []
        for item in items {
            let newItem = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) {
                    newItem.setData(data, forType: type)
                }
            }
            savedItems.append(newItem)
        }
        cachedPasteboardItems = savedItems
        
        print("[TextInjector] Saved \(savedItems.count) clipboard item(s)")
    }
    
    /// Write the transcribed text to the system clipboard
    private func writeToClipboard(text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        print("[TextInjector] Wrote text to clipboard")
    }
    
    /// Simulate Cmd+V keystroke via CGEvent to paste into the foreground app
    private func simulatePaste() {
        let vKeyCode: CGKeyCode = 0x09
        
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            print("[TextInjector] Failed to create CGEventSource")
            return
        }
        
        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false) else {
            print("[TextInjector] Failed to create CGEvent for Cmd+V")
            return
        }
        
        // Set Command flag
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        
        // Post to cghidEventTap so it reaches the foreground app
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        
        print("[TextInjector] Simulated Cmd+V")
    }
    
    /// Restore the previously cached clipboard contents
    private func restoreClipboard() {
        guard let items = cachedPasteboardItems, !items.isEmpty else {
            print("[TextInjector] No cached clipboard items to restore")
            cachedPasteboardItems = nil
            return
        }
        
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects(items)
        
        cachedPasteboardItems = nil
        print("[TextInjector] Restored clipboard")
    }
}
