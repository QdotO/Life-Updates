//
//  AppShortcuts.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import Foundation
import AppIntents

struct LifeUpdatesShortcuts: AppShortcutsProvider {
    static var shortcutTileColor: ShortcutTileColor = .blue

    @MainActor
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogGoalEntryIntent(), phrases: [
            "Log entry in \(.applicationName)"
        ], shortTitle: "Log Entry", systemImageName: "square.and.pencil")
    }
}
