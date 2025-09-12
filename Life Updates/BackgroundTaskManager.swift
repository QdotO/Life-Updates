//
//  BackgroundTaskManager.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import Foundation

#if os(iOS) || targetEnvironment(macCatalyst)
import BackgroundTasks

/// Background task scaffolding for intelligent scheduling.
/// Note: Add required identifiers to Info.plist under BGTaskSchedulerPermittedIdentifiers.
final class BackgroundTaskManager {
    static let shared = BackgroundTaskManager()
    private init() {}

    private let refreshTaskId = "com.lifeupdates.refresh"

    func registerTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTaskId, using: nil) { task in
            self.handleRefreshTask(task: task as! BGAppRefreshTask)
        }
    }

    func scheduleRefresh(after interval: TimeInterval = 4 * 60 * 60) {
        let request = BGAppRefreshTaskRequest(identifier: refreshTaskId)
        request.earliestBeginDate = Date().addingTimeInterval(interval)
        do { try BGTaskScheduler.shared.submit(request) } catch { }
    }

    private func handleRefreshTask(task: BGAppRefreshTask) {
        task.expirationHandler = {
            task.setTaskCompleted(success: false)
        }
        Task {
            // TODO: Analyze engagement patterns and reschedule notifications
            await MainActor.run {
                self.scheduleRefresh()
            }
            task.setTaskCompleted(success: true)
        }
    }
}

#else

/// No-op implementation for platforms where BackgroundTasks is unavailable (pure macOS builds)
final class BackgroundTaskManager {
    static let shared = BackgroundTaskManager()
    private init() {}
    func registerTasks() {}
    func scheduleRefresh(after interval: TimeInterval = 4 * 60 * 60) {}
}

#endif
