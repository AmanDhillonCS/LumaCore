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

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .tint(Color(red: 0.93, green: 0.42, blue: 0.62))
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
