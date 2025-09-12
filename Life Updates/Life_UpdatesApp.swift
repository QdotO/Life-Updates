//
//  Life_UpdatesApp.swift
//  Life Updates
//
//  Created by Quincy Obeng on 9/11/25.
//

import SwiftUI
import SwiftData

@main
struct Life_UpdatesApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Item.self,
            TrackingGoal.self,
            Question.self,
            Schedule.self,
            DataPoint.self,
            Conversation.self,
            ChatMessage.self
        ])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic
        )

        do {
            return try ModelContainer(
                for: schema,
                configurations: [modelConfiguration]
            )
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()
    
    init() {
        // Set global environment and initialize notifications early on the main actor
        AppEnvironment.shared.modelContainer = sharedModelContainer
        _ = NotificationManager.shared
    }

    var body: some Scene {
        WindowGroup {
            #if targetEnvironment(macCatalyst)
            MacRootView()
            #else
            ContentView()
            #endif
        }
        .modelContainer(sharedModelContainer)
    }
}
