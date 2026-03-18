//
//  SpeakTypeApp.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import SwiftUI

@main
struct SpeakTypeApp: App {
    @StateObject private var coordinator = AppCoordinator()
    
    var body: some Scene {
        MenuBarExtra {
            MenuView(appState: coordinator.appState, coordinator: coordinator)
                .task {
                    await coordinator.bootstrap()
                }
        } label: {
            menuBarIcon
        }
        .menuBarExtraStyle(.window)
    }
    
    /// Dynamic menu bar icon based on app state
    @ViewBuilder
    private var menuBarIcon: some View {
        if coordinator.appState.isRecording {
            Image(systemName: "mic.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(.red)
        } else if coordinator.appState.isTranscribing {
            Image(systemName: "waveform.circle")
        } else {
            Image(systemName: "mic")
        }
    }
}
