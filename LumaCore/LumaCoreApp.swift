//
//  LumaCoreApp.swift
//  LumaCore
//
//  Created by Aman Dhillon on 2026-04-03.
//

import SwiftUI

@main
struct LumaCoreApp: App {
    @StateObject private var session = VideoSessionManager()
    @AppStorage(AppPreferenceKey.theme) private var themeRawValue: String = AppTheme.sunset.rawValue

    private var selectedTheme: AppTheme {
        AppTheme(rawValue: themeRawValue) ?? .sunset
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .tint(selectedTheme.tint)
        }
        .commands {
            CommandMenu("Project") {
                Button("Open Project…") {
                    session.openProjectUsingOpenPanel()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button("Save Project…") {
                    session.saveProjectUsingSavePanel()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            }

            CommandMenu("Navigate") {
                Button("Home") {
                    NotificationCenter.default.post(name: .lumaSwitchToHub, object: nil)
                }
                .keyboardShortcut("h", modifiers: [.command, .shift])

                Button("Analysis workspace") {
                    NotificationCenter.default.post(name: .lumaSwitchToAnalysis, object: nil)
                }
                .keyboardShortcut("1", modifiers: [.command, .shift])
            }
        }
    }
}
