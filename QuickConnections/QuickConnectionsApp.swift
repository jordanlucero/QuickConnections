//
//  QuickConnectionsApp.swift
//  QuickConnections
//
//  Created by Jordan Lucero on 6/10/25.
//

import SwiftUI

@main
struct QuickConnectionsApp: App {
    #if os(macOS)
    // On macOS, settings live in the app's Settings window, so the stores are shared by every window instead of being owned by each ContentView.
    @State private var quickConnectionsSettings = ModelSettingsStore(mode: .quickConnections)
    @State private var chatSettings = ModelSettingsStore(mode: .chat)
    #endif

    var body: some Scene {
        #if os(macOS)
        WindowGroup {
            ContentView(quickConnectionsSettings: quickConnectionsSettings, chatSettings: chatSettings)
                .frame(minWidth: 560, minHeight: 420)
        }
        .defaultSize(width: 820, height: 640)
        .commands {
            SidebarCommands()
            CommandGroup(after: .newItem) {
                NewChatCommand()
            }
        }
        // About QuickConnections uses the standard About panel, which picks up Credits.html.

        Settings {
            MacSettingsView(
                quickConnectionsSettings: quickConnectionsSettings,
                chatSettings: chatSettings
            )
        }
        #elseif os(visionOS)
        WindowGroup {
            ContentView()
        }
        .defaultSize(width: 900, height: 700)
        #else
        WindowGroup {
            ContentView()
        }
        #endif
    }
}
