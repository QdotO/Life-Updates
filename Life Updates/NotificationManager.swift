//
//  NotificationManager.swift
//  Life Updates
//
//  Created by Quincy Obeng on 9/11/25.
//

import Foundation
import UserNotifications
import SwiftData
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

class NotificationManager: NSObject {
    static let shared = NotificationManager()
    
    private let notificationCenter = UNUserNotificationCenter.current()
    
    private override init() {
        super.init()
        notificationCenter.delegate = self
        setupNotificationCategories()
    }
    
    // MARK: - Authorization
    
    func requestAuthorization() async throws {
        let options: UNAuthorizationOptions = [.alert, .sound, .badge]
        let granted = try await notificationCenter.requestAuthorization(options: options)
        
        if !granted {
            throw NotificationError.authorizationDenied
        }
    }

    func getAuthorizationStatus() async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            notificationCenter.getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
    }

    /// Opens the app's Settings page (iOS & Mac Catalyst), or System Settings on macOS
    func openSystemNotificationSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
            return
        }
        #elseif canImport(AppKit)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") {
            NSWorkspace.shared.open(url)
            return
        }
        #endif
    }

    // MARK: - Test

    func scheduleTestNotification(after seconds: TimeInterval = 10) async {
        let content = UNMutableNotificationContent()
        content.title = "Life Updates Test"
        content.body = "This is a test notification."
        content.sound = .default
        content.categoryIdentifier = "LIFE_UPDATE"
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(5, seconds), repeats: false)
        let request = UNNotificationRequest(identifier: "TEST_\(Int(Date().timeIntervalSince1970))", content: content, trigger: trigger)
        do { try await notificationCenter.add(request) } catch { print("Test notification error: \(error)") }
    }
    
    // MARK: - Scheduling
    
    func scheduleNotifications(for goal: TrackingGoal) async {
        // Remove existing notifications for this goal
        await removeNotifications(for: goal)
        
        guard goal.isActive else { return }
        
    let baseContent = UNMutableNotificationContent()
    baseContent.title = "Life Update: \(goal.title)"
    baseContent.sound = .default
    baseContent.categoryIdentifier = "LIFE_UPDATE"
        
        // Schedule notifications based on the goal's schedule
        guard let schedule = goal.schedule else { return }
        
        // Calculate next occurrences based on frequency
        let triggerDates: [Date] = {
            switch schedule.frequency {
            case .daily:
                return calculateDailyTriggers(from: schedule.startDate, times: schedule.times)
            case .weekly:
                return calculateWeeklyTriggers(from: schedule.startDate, times: schedule.times)
            case .monthly:
                return calculateMonthlyTriggers(from: schedule.startDate, times: schedule.times)
            case .once:
                return calculateOnceTriggers(from: schedule.startDate, times: schedule.times)
            case .custom:
                return calculateCustomTriggers(from: schedule.startDate, times: schedule.times)
            }
        }()
        
        // Create per-question requests so we can tailor actions and userInfo
        var counter = 0
        let focus = FocusFilterManager()
        for question in goal.questions where question.isActive {
            let content = baseContent.mutableCopy() as! UNMutableNotificationContent
            content.body = question.text
            content.userInfo = [
                "goalId": goal.id.uuidString,
                "questionId": question.id.uuidString,
                "responseType": question.responseType.rawValue
            ]
            content.categoryIdentifier = categoryIdentifier(for: question.responseType)
            
            for triggerDate in triggerDates {
                let adjusted = focus.adjustDeliveryTime(triggerDate, for: goal.category)
                let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: adjusted)
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(goal.id.uuidString)_\(question.id.uuidString)_\(counter)",
                    content: content,
                    trigger: trigger
                )
                counter += 1
                do {
                    try await notificationCenter.add(request)
                } catch {
                    print("Failed to schedule notification: \(error)")
                }
            }
        }
    }
    
    func removeNotifications(for goal: TrackingGoal) async {
        let identifiers = await notificationCenter.pendingNotificationRequests()
            .filter { $0.identifier.hasPrefix(goal.id.uuidString) }
            .map { $0.identifier }
        
        notificationCenter.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
    
    // MARK: - Helper Methods
    
    private func calculateDailyTriggers(from startDate: Date, times: [DateComponents]) -> [Date] {
        let calendar = Calendar.current
        let now = Date()
        var triggers: [Date] = []
        
        // Schedule for today and tomorrow
        for dayOffset in 0..<2 {
            let baseDate = calendar.date(byAdding: .day, value: dayOffset, to: startDate) ?? startDate
            
            for timeComponents in times {
                var components = calendar.dateComponents([.year, .month, .day], from: baseDate)
                components.hour = timeComponents.hour
                components.minute = timeComponents.minute
                
                if let triggerDate = calendar.date(from: components), triggerDate > now {
                    triggers.append(triggerDate)
                }
            }
        }
        
        return triggers.sorted()
    }
    
    private func calculateWeeklyTriggers(from startDate: Date, times: [DateComponents]) -> [Date] {
        let calendar = Calendar.current
        let now = Date()
        var triggers: [Date] = []
        
        // Schedule for this week and next week
        for weekOffset in 0..<2 {
            let baseDate = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: startDate) ?? startDate
            
            for timeComponents in times {
                var components = calendar.dateComponents([.year, .month, .day], from: baseDate)
                components.hour = timeComponents.hour
                components.minute = timeComponents.minute
                
                if let triggerDate = calendar.date(from: components), triggerDate > now {
                    triggers.append(triggerDate)
                }
            }
        }
        
        return triggers.sorted()
    }
    
    private func calculateMonthlyTriggers(from startDate: Date, times: [DateComponents]) -> [Date] {
        let calendar = Calendar.current
        let now = Date()
        var triggers: [Date] = []
        
        // Schedule for this month and next month
        for monthOffset in 0..<2 {
            let baseDate = calendar.date(byAdding: .month, value: monthOffset, to: startDate) ?? startDate
            
            for timeComponents in times {
                var components = calendar.dateComponents([.year, .month, .day], from: baseDate)
                components.hour = timeComponents.hour
                components.minute = timeComponents.minute
                
                if let triggerDate = calendar.date(from: components), triggerDate > now {
                    triggers.append(triggerDate)
                }
            }
        }
        
        return triggers.sorted()
    }
    
    private func calculateOnceTriggers(from startDate: Date, times: [DateComponents]) -> [Date] {
        let calendar = Calendar.current
        let now = Date()
        var triggers: [Date] = []
        
        for timeComponents in times {
            var components = calendar.dateComponents([.year, .month, .day], from: startDate)
            components.hour = timeComponents.hour
            components.minute = timeComponents.minute
            
            if let triggerDate = calendar.date(from: components), triggerDate > now {
                triggers.append(triggerDate)
            }
        }
        
        return triggers.sorted()
    }
    
    private func calculateCustomTriggers(from startDate: Date, times: [DateComponents]) -> [Date] {
        // For custom frequency, we'll treat it as daily for now
        // This can be enhanced later with more complex scheduling logic
        return calculateDailyTriggers(from: startDate, times: times)
    }
    
    private func setupNotificationCategories() {
        let open = UNNotificationAction(identifier: "OPEN_APP", title: "Update", options: [.foreground])
        let yes = UNNotificationAction(identifier: "YES_ACTION", title: "Yes", options: [])
        let no = UNNotificationAction(identifier: "NO_ACTION", title: "No", options: [])
        let snooze = UNNotificationAction(identifier: "SNOOZE_ACTION", title: "Remind Later", options: [])
        let s1 = UNNotificationAction(identifier: "SCALE_1", title: "1", options: [])
        let s5 = UNNotificationAction(identifier: "SCALE_5", title: "5", options: [])
        let s10 = UNNotificationAction(identifier: "SCALE_10", title: "10", options: [])
        
        let base = UNNotificationCategory(
            identifier: "LIFE_UPDATE",
            actions: [snooze, open],
            intentIdentifiers: [],
            options: .customDismissAction
        )
        let boolCat = UNNotificationCategory(
            identifier: "LIFE_UPDATE_BOOLEAN",
            actions: [yes, no, snooze, open],
            intentIdentifiers: [],
            options: []
        )
        let scaleCat = UNNotificationCategory(
            identifier: "LIFE_UPDATE_SCALE",
            actions: [s1, s5, s10, snooze, open],
            intentIdentifiers: [],
            options: []
        )
        notificationCenter.setNotificationCategories([base, boolCat, scaleCat])
    }

    private func categoryIdentifier(for type: ResponseType) -> String {
        switch type {
        case .boolean: return "LIFE_UPDATE_BOOLEAN"
        case .scale, .slider, .numeric: return "LIFE_UPDATE_SCALE"
        default: return "LIFE_UPDATE"
        }
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        
        if let goalIdString = userInfo["goalId"] as? String,
           let goalId = UUID(uuidString: goalIdString) {
            if response.actionIdentifier == "YES_ACTION" || response.actionIdentifier == "NO_ACTION" ||
                response.actionIdentifier == "SCALE_1" || response.actionIdentifier == "SCALE_5" || response.actionIdentifier == "SCALE_10" {
                // Quick save
                let questionId = (userInfo["questionId"] as? String).flatMap(UUID.init)
                Task { await self.handleQuickAction(response: response, goalId: goalId, questionId: questionId) }
            } else if response.actionIdentifier == "SNOOZE_ACTION" {
                // Snooze for 1 hour by default
                Task { await self.handleSnooze(for: response.notification.request, after: 60 * 60) }
            } else {
                // Default: open app
                NotificationCenter.default.post(
                    name: .didSelectGoalFromNotification,
                    object: nil,
                    userInfo: ["goalId": goalId]
                )
            }
        }
        
        completionHandler()
    }
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show notification even when app is in foreground
        completionHandler([.banner, .sound])
    }
}

// MARK: - Quick Action Handling

extension NotificationManager {
    @MainActor
    private func handleQuickAction(response: UNNotificationResponse, goalId: UUID, questionId: UUID?) async {
        guard let questionId else { return }
        guard let context = AppEnvironment.shared.modelContainer?.mainContext else { return }
        do {
            let descriptor = FetchDescriptor<TrackingGoal>(predicate: #Predicate { $0.id == goalId })
            let goals = try context.fetch(descriptor)
            guard let goal = goals.first else { return }
            let dp = DataPoint(questionId: questionId, goal: goal)
            switch response.actionIdentifier {
            case "YES_ACTION": dp.boolValue = true
            case "NO_ACTION": dp.boolValue = false
            case "SCALE_1": dp.numericValue = 1
            case "SCALE_5": dp.numericValue = 5
            case "SCALE_10": dp.numericValue = 10
            default: break
            }
            context.insert(dp)
            goal.dataPoints.append(dp)
            try context.save()
        } catch {
            print("Quick action save failed: \(error)")
        }
    }
    
    private func handleSnooze(for request: UNNotificationRequest, after seconds: TimeInterval) async {
        // Recreate the same content and schedule it after a delay
        let content = request.content.mutableCopy() as! UNMutableNotificationContent
        let identifier = request.identifier + "_snooze_" + String(Int(Date().timeIntervalSince1970))
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, seconds), repeats: false)
        let newRequest = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        do {
            try await notificationCenter.add(newRequest)
        } catch {
            print("Snooze scheduling failed: \(error)")
        }
    }
}

// MARK: - Errors

enum NotificationError: Error {
    case authorizationDenied
    case schedulingFailed
}