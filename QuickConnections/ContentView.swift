import SwiftUI

struct ContentView: View {
    enum AppTab: String {
        case connections
        case chat
    }

    @SceneStorage("selectedTab") private var selectedTab: AppTab = .connections
    @Environment(\.scenePhase) private var scenePhase

    // Owned here so each mode keeps its state while switching tabs.
    #if os(macOS)
    // The app owns the settings stores on macOS so the Settings window and every open window edit the same values.
    let quickConnectionsSettings: ModelSettingsStore
    let chatSettings: ModelSettingsStore
    #else
    @State private var quickConnectionsSettings = ModelSettingsStore(mode: .quickConnections)
    @State private var chatSettings = ModelSettingsStore(mode: .chat)
    #endif
    @State private var generationViewModel = GenerationViewModel()
    @State private var chatViewModel = ChatViewModel()

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("QuickConnections", systemImage: "sparkles.rectangle.stack", value: .connections) {
                NavigationStack {
                    QuickConnectionsView(
                        viewModel: generationViewModel,
                        settingsStore: quickConnectionsSettings
                    )
                }
            }

            Tab("Chat", systemImage: "bubble.left.and.text.bubble.right", value: .chat) {
                NavigationStack {
                    ChatView(viewModel: chatViewModel, settingsStore: chatSettings)
                }
            }
        }
        #if os(macOS)
        // Modes appear in a collapsible source list, like other multi-mode Mac apps.
        .tabViewStyle(.sidebarAdaptable)
        // Keep the window controls and sidebar toggle, but drop the toolbar's title and bar background so toolbar items float over the content as Liquid Glass.
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        // Enables File > New Chat while this window is showing its chat.
        .focusedSceneValue(selectedTab == .chat ? chatViewModel : nil)
        #endif
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            // Apple Intelligence can be turned on or finish downloading while the app is in the background.
            if newPhase == .active {
                generationViewModel.refreshAvailability()
                chatViewModel.refreshAvailability()
            }
        }
    }
}

#Preview {
    #if os(macOS)
    ContentView(
        quickConnectionsSettings: ModelSettingsStore(mode: .quickConnections),
        chatSettings: ModelSettingsStore(mode: .chat)
    )
    #else
    ContentView()
    #endif
}
