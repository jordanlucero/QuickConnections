# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

QuickConnections is a SwiftUI application for iOS/macOS that allows users to input two-word phrases. The app uses SwiftData for persistence and includes input validation to restrict entries to two words maximum.

## Common Development Commands

### Building the project
```bash
# Build from command line
xcodebuild -project QuickConnections.xcodeproj -scheme QuickConnections -configuration Debug build

# Clean build
xcodebuild -project QuickConnections.xcodeproj -scheme QuickConnections clean build
```

### Running the app
The app is designed to be run through Xcode. Open QuickConnections.xcodeproj in Xcode and press Cmd+R to build and run.

### Testing
Currently no test targets are configured. To add tests, create a new test target in Xcode.

## Architecture

The app is a SwiftUI `TabView` with two modes that share the on-device Foundation Model:

- **QuickConnectionsApp.swift**: App entry point.
- **ContentView.swift**: Root `TabView` (Connections and Chat tabs, each in a `NavigationStack`). Owns both view models and both settings stores so state survives tab switches, and refreshes model availability when the scene becomes active.
- **QuickConnectionsView.swift** / **GenerationViewModel.swift**: Two-word input that generates a grid of related words using guided generation (`@Generable RelatedWords`) over several rounds.
- **ChatView.swift** / **ChatViewModel.swift**: Single in-memory conversation with streamed responses, stop, and New Chat.
- **InputBar.swift**: Shared Messages-style input bar (text field in a Liquid Glass capsule with a capsule action/Stop button) used by both modes.
- **ModelSettings.swift**: `ModelSettings` (instructions, temperature, sampling mode/seed, max response tokens, guardrails, reasoning level) and `ModelSettingsStore`, persisted per mode as JSON in `UserDefaults`.
- **SettingsView.swift**: Per-mode settings sheet; Connections adds the generation count (`@AppStorage("generationCount")`).
- **ModelMessages.swift**: User-facing text for availability and `LanguageModelError` cases.

Conventions:
- `@Observable` view models, async/await (no Combine); default actor isolation is `MainActor`.
- Settings and About live in the system `ToolbarOverflowMenu`; input bars use `safeAreaBar(edge: .bottom)` so iPhone Duo can place bars vertically.
- Changing instructions or guardrails rebuilds the session but carries over `transcript.history`. On `contextSizeExceeded`, the transcript is trimmed to the instructions plus the last exchange, and the request is retried once.
- Targets iOS 27.0, Swift 6.
- SwiftUI only: don't import UIKit or AppKit.
- Also runs on macOS and visionOS. Platform differences are inline `#if os(...)` blocks, and the iOS/iPadOS layout must stay unchanged. On macOS the App owns the settings stores and shows them in a `Settings` scene (`MacSettingsView`). About is the system About panel, which shows `Credits.html` (`InfoView` is iOS/visionOS only), and New Chat is a File menu command (⇧⌘N) driven by the `ChatViewModel` that `ContentView` publishes as a focused scene value. The Mac window keeps its toolbar (window controls, sidebar toggle, New Chat) but uses `toolbar(removing: .title)` and `toolbarBackgroundVisibility(.hidden, for: .windowToolbar)` so items float as Liquid Glass with no bar or title. Only visionOS shows navigation titles. On visionOS, Liquid Glass styles become `.borderedProminent` and `glassBackgroundEffect`.
