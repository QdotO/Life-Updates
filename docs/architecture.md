# Technical Architecture

## System Overview

The Life Updates app is built as a modern Apple ecosystem application leveraging the latest frameworks and design patterns for iOS 18+ and macOS 15+. The architecture follows Apple's recommended patterns while incorporating cutting-edge features like Apple Intelligence, SwiftData, and advanced notification systems.

## Implementation progress (snapshot)

- AppEnvironment singleton provides global access to the shared SwiftData ModelContainer/main context for notification and background handlers (resolves MainActor isolation)
- NotificationManager supports per-question categories with quick actions (Yes/No, Scale presets) that save DataPoints immediately
- Deep links from notifications route into the app and refresh views
- TrendsView added with Swift Charts for numeric/scale goals; timeframe filters included
- Home list refresh fixed after goal creation and data entry dismissals; two-step Question Builder with live preview implemented

## Architecture Diagram

```text
┌─────────────────────────────────────────────────────────────────┐
│                           Presentation Layer                    │
├─────────────────┬─────────────────┬─────────────────────────────┤
│   SwiftUI Views │   Widgets       │   Notification Extensions   │
│   - HomeView    │   - Home Screen │   - Interactive Content     │
│   - CreateGoal  │   - Control     │   - Rich Notifications      │
│   - Progress    │   - Menu Bar    │   - Live Activities         │
└─────────────────┴─────────────────┴─────────────────────────────┘
                            │
┌─────────────────────────────────────────────────────────────────┐
│                        Business Logic Layer                     │
├─────────────────┬─────────────────┬─────────────────────────────┤
│   ViewModels    │   Services      │   Managers                  │
│   - Observable  │   - AI Question │   - Notification            │
│   - MVVM        │   - Smart Cat   │   - Background Task         │
│   - State Mgmt  │   - HealthKit   │   - Privacy                 │
└─────────────────┴─────────────────┴─────────────────────────────┘
                            │
┌─────────────────────────────────────────────────────────────────┐
│                         Data Layer                              │
├─────────────────┬─────────────────┬─────────────────────────────┤
│   SwiftData     │   CloudKit      │   Core ML                   │
│   - Models      │   - Sync        │   - AI Models               │
│   - Persistence │   - Backup      │   - On-device Processing    │
│   - Queries     │   - Multi-device│   - Privacy Focused         │
└─────────────────┴─────────────────┴─────────────────────────────┘
                            │
┌─────────────────────────────────────────────────────────────────┐
│                      Platform Integration                       │
├─────────────────┬─────────────────┬─────────────────────────────┤
│   App Intents   │   System APIs   │   External Services         │
│   - Siri        │   - UserNotif   │   - Apple Intelligence      │
│   - Shortcuts   │   - HealthKit   │   - (Optional) OpenAI        │
│   - Voice       │   - Background  │   - Privacy Focused          │
└─────────────────┴─────────────────┴─────────────────────────────┘
```

## Data Architecture

### SwiftData Model Relationships

```swift
TrackingGoal (1) ──── (M) Question
     │                     │
     │                     │
     │ (1)               (M) │
     │                     │
Schedule (1)          DataPoint (M)
     │                     │
     └─────────────────────┘
```

### Data Flow Patterns

1. **Create Goal Flow**

    ```text
   User Input → AI Enhancement → Validation → SwiftData → CloudKit Sync
   ```

2. **Notification Flow**

    ```text
   Schedule → Background Task → Notification → User Response → Data Storage
   ```

3. **Progress Tracking Flow**

    ```text
   Data Entry → Validation → Storage → Chart Update → Insights Generation
   ```

## Core Components

### 1. Data Management

#### SwiftData Configuration

```swift
// DataManager.swift
import SwiftData
import CloudKit

class DataManager: ObservableObject {
    static let shared = DataManager()
    
    lazy var container: ModelContainer = {
        let schema = Schema([
            TrackingGoal.self,
            Question.self,
            Schedule.self,
            DataPoint.self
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
    
    // Migration handling for future updates
    func handleModelMigration() {
        // SwiftData handles automatic migration for compatible changes
        // Custom migration logic for breaking changes would go here
    }
    
    // Data validation and integrity checks
    func validateDataIntegrity() async throws {
        let context = ModelContext(container)
        
        // Check for orphaned data points
        let dataPoints = try context.fetch(FetchDescriptor<DataPoint>())
        let goals = try context.fetch(FetchDescriptor<TrackingGoal>())
        
        let goalIds = Set(goals.map { $0.id })
        let orphanedPoints = dataPoints.filter { !goalIds.contains($0.goal?.id ?? UUID()) }
        
        // Clean up orphaned data
        for orphan in orphanedPoints {
            context.delete(orphan)
        }
        
        try context.save()
    }
}
```

#### CloudKit Synchronization

```swift
// CloudSyncManager.swift
import CloudKit
import SwiftData

class CloudSyncManager: ObservableObject {
    @Published var syncStatus: SyncStatus = .idle
    @Published var lastSyncDate: Date?
    
    private let container = CKContainer.default()
    
    enum SyncStatus {
        case idle
        case syncing
        case success
        case error(Error)
    }
    
    func enableCloudSync() async -> Bool {
        // Check CloudKit availability
        let accountStatus = try? await container.accountStatus()
        
        guard accountStatus == .available else {
            await MainActor.run {
                syncStatus = .error(CloudSyncError.accountUnavailable)
            }
            return false
        }
        
        // Initialize CloudKit schema if needed
        await initializeCloudKitSchema()
        
        await MainActor.run {
            syncStatus = .success
            lastSyncDate = Date()
        }
        
        return true
    }
    
    private func initializeCloudKitSchema() async {
        // SwiftData automatically handles CloudKit schema creation
        // Custom CloudKit operations would go here
    }
    
    func forceSyncFromCloud() async {
        await MainActor.run {
            syncStatus = .syncing
        }
        
        do {
            // Trigger CloudKit sync
            // SwiftData handles this automatically, but we can force it
            try await Task.sleep(nanoseconds: 2_000_000_000) // Simulate sync
            
            await MainActor.run {
                syncStatus = .success
                lastSyncDate = Date()
            }
        } catch {
            await MainActor.run {
                syncStatus = .error(error)
            }
        }
    }
}

enum CloudSyncError: Error, LocalizedError {
    case accountUnavailable
    case networkUnavailable
    case quotaExceeded
    
    var errorDescription: String? {
        switch self {
        case .accountUnavailable:
            return "iCloud account is not available. Please sign in to iCloud in Settings."
        case .networkUnavailable:
            return "Network connection is required for sync."
        case .quotaExceeded:
            return "iCloud storage quota exceeded."
        }
    }
}
```

### 2. Notification System Architecture

#### Notification Orchestrator

```swift
// NotificationOrchestrator.swift
import UserNotifications
import BackgroundTasks

class NotificationOrchestrator: ObservableObject {
    private let userNotificationManager = NotificationManager()
    private let liveActivityManager = LiveActivityManager()
    private let focusFilterManager = FocusFilterManager()
    private let backgroundTaskManager = BackgroundTaskManager.shared
    
    @Published var notificationSettings: NotificationSettings?
    
    struct NotificationSettings {
        var isEnabled: Bool
        var allowsCriticalAlerts: Bool
        var allowsScheduledDelivery: Bool
        var soundEnabled: Bool
        var badgeEnabled: Bool
        var focusFilterEnabled: Bool
        var intelligentTimingEnabled: Bool
    }
    
    func setupNotificationSystem() async {
        // Request permissions
        let granted = await userNotificationManager.requestAuthorization()
        guard granted else { return }
        
        // Setup notification categories
        await setupNotificationCategories()
        
        // Register background tasks
        backgroundTaskManager.registerBackgroundTasks()
        
        // Load user settings
        await loadNotificationSettings()
        
        // Setup Focus Filter integration
        focusFilterManager.loadFocusFilters()
    }
    
    private func setupNotificationCategories() async {
        let categories: Set<UNNotificationCategory> = [
            // Quick response category
            UNNotificationCategory(
                identifier: "QUICK_RESPONSE",
                actions: [
                    UNNotificationAction(identifier: "YES", title: "Yes", options: []),
                    UNNotificationAction(identifier: "NO", title: "No", options: []),
                    UNNotificationAction(identifier: "SNOOZE", title: "Remind Later", options: [])
                ],
                intentIdentifiers: [],
                options: []
            ),
            
            // Numeric input category
            UNNotificationCategory(
                identifier: "NUMERIC_INPUT",
                actions: [
                    UNTextInputNotificationAction(
                        identifier: "NUMERIC_INPUT",
                        title: "Enter Value",
                        options: [],
                        textInputButtonTitle: "Submit",
                        textInputPlaceholder: "Enter number"
                    ),
                    UNNotificationAction(identifier: "SNOOZE", title: "Remind Later", options: [])
                ],
                intentIdentifiers: [],
                options: []
            ),
            
            // Scale response category
            UNNotificationCategory(
                identifier: "SCALE_RESPONSE",
                actions: [
                    UNNotificationAction(identifier: "SCALE_1", title: "1", options: []),
                    UNNotificationAction(identifier: "SCALE_5", title: "5", options: []),
                    UNNotificationAction(identifier: "SCALE_10", title: "10", options: []),
                    UNNotificationAction(identifier: "CUSTOM", title: "Custom", options: [.foreground])
                ],
                intentIdentifiers: [],
                options: []
            )
        ]
        
        UNUserNotificationCenter.current().setNotificationCategories(categories)
    }
    
    func scheduleIntelligentNotifications(for goal: TrackingGoal) async {
        // Analyze user patterns
        let patterns = await analyzeUserPatterns(for: goal)
        
        // Apply Focus Filter logic
        let optimalTimes = await calculateOptimalDeliveryTimes(
            for: goal,
            basedOn: patterns
        )
        
        // Schedule notifications
        for time in optimalTimes {
            await scheduleNotification(for: goal, at: time, patterns: patterns)
        }
        
        // Setup Live Activity if appropriate
        if goal.category.supportsLiveActivity {
            await liveActivityManager.startLiveActivity(for: goal)
        }
    }
    
    private func analyzeUserPatterns(for goal: TrackingGoal) async -> UserEngagementPatterns {
        // Analyze when user typically responds to notifications
        let dataPoints = goal.dataPoints.sorted { $0.timestamp < $1.timestamp }
        
        var hourlyResponseCounts: [Int: Int] = [:]
        var dailyResponseCounts: [Int: Int] = [:]
        
        for dataPoint in dataPoints {
            let hour = Calendar.current.component(.hour, from: dataPoint.timestamp)
            let weekday = Calendar.current.component(.weekday, from: dataPoint.timestamp)
            
            hourlyResponseCounts[hour, default: 0] += 1
            dailyResponseCounts[weekday, default: 0] += 1
        }
        
        return UserEngagementPatterns(
            preferredHours: hourlyResponseCounts.sorted { $0.value > $1.value }.prefix(3).map { $0.key },
            preferredDays: dailyResponseCounts.sorted { $0.value > $1.value }.prefix(3).map { $0.key },
            averageResponseTime: calculateAverageResponseTime(for: goal),
            consistency: calculateConsistencyScore(for: goal)
        )
    }
    
    private func calculateOptimalDeliveryTimes(
        for goal: TrackingGoal,
        basedOn patterns: UserEngagementPatterns
    ) async -> [Date] {
        guard let schedule = goal.schedule else { return [] }
        
        var optimalTimes: [Date] = []
        
        for timeComponent in schedule.times {
            // Get base scheduled time
            var scheduledTime = Calendar.current.date(from: timeComponent) ?? Date()
            
            // Adjust based on user patterns
            if let preferredHour = patterns.preferredHours.first,
               Calendar.current.component(.hour, from: scheduledTime) != preferredHour {
                
                // Shift to preferred hour if within reasonable range
                let hourDifference = abs(Calendar.current.component(.hour, from: scheduledTime) - preferredHour)
                if hourDifference <= 2 {
                    scheduledTime = Calendar.current.date(
                        bySettingHour: preferredHour,
                        minute: Calendar.current.component(.minute, from: scheduledTime),
                        second: 0,
                        of: scheduledTime
                    ) ?? scheduledTime
                }
            }
            
            // Apply Focus Filter adjustments
            scheduledTime = focusFilterManager.getOptimalDeliveryTime(
                for: goal,
                scheduledTime: scheduledTime
            )
            
            optimalTimes.append(scheduledTime)
        }
        
        return optimalTimes
    }
    
    private func calculateAverageResponseTime(for goal: TrackingGoal) -> TimeInterval {
        // This would calculate based on notification delivery vs response time
        // For now, return a default
        return 15 * 60 // 15 minutes
    }
    
    private func calculateConsistencyScore(for goal: TrackingGoal) -> Double {
        // Calculate how consistent the user is with this goal
        let dataPoints = goal.dataPoints
        guard dataPoints.count >= 7 else { return 0.5 } // Not enough data
        
        let totalDays = Calendar.current.dateInterval(
            from: dataPoints.first!.timestamp,
            to: dataPoints.last!.timestamp
        )?.duration ?? 1
        
        let daysWithData = Set(dataPoints.map { Calendar.current.startOfDay(for: $0.timestamp) }).count
        
        return Double(daysWithData) / (totalDays / 86400) // Convert seconds to days
    }
    
    private func loadNotificationSettings() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        
        await MainActor.run {
            self.notificationSettings = NotificationSettings(
                isEnabled: settings.authorizationStatus == .authorized,
                allowsCriticalAlerts: settings.criticalAlertSetting == .enabled,
                allowsScheduledDelivery: settings.scheduledDeliverySetting == .enabled,
                soundEnabled: settings.soundSetting == .enabled,
                badgeEnabled: settings.badgeSetting == .enabled,
                focusFilterEnabled: true, // Default to enabled
                intelligentTimingEnabled: true // Default to enabled
            )
        }
    }
}

struct UserEngagementPatterns {
    let preferredHours: [Int]
    let preferredDays: [Int]
    let averageResponseTime: TimeInterval
    let consistency: Double
}
```

### 3. AI Integration Architecture

#### AI Service Layer

```swift
// AIServiceManager.swift
import CoreML
import NaturalLanguage

class AIServiceManager: ObservableObject {
    private let questionGenerator: AIQuestionGenerator
    private let categorizationService: SmartCategorizationService
    private let insightsEngine: AIInsightsEngine
    
    @Published var isAppleIntelligenceAvailable = false
    @Published var processingStatus: AIProcessingStatus = .idle
    
    enum AIProcessingStatus {
        case idle
        case processing
        case completed
        case error(Error)
    }
    
    init() {
        self.questionGenerator = AIQuestionGenerator()
        self.categorizationService = SmartCategorizationService()
        self.insightsEngine = AIInsightsEngine()
        
        Task {
            await checkAppleIntelligenceAvailability()
        }
    }
    
    private func checkAppleIntelligenceAvailability() async {
        // Check if Apple Intelligence APIs are available
        // This would use the actual iOS 18 Apple Intelligence detection
        await MainActor.run {
            self.isAppleIntelligenceAvailable = true // Placeholder
        }
    }
    
    func generateSmartSuggestions(for input: String) async -> SmartSuggestions {
        await MainActor.run {
            processingStatus = .processing
        }
        
        do {
            async let questions = questionGenerator.generateQuestions(
                for: input,
                category: await categorizationService.suggestCategory(for: input, description: "")
            )
            
            async let category = categorizationService.suggestCategory(for: input, description: "")
            
            async let schedule = generateSmartSchedule(for: input, category: await category)
            
            let suggestions = SmartSuggestions(
                questions: await questions,
                category: await category,
                schedule: await schedule
            )
            
            await MainActor.run {
                processingStatus = .completed
            }
            
            return suggestions
            
        } catch {
            await MainActor.run {
                processingStatus = .error(error)
            }
            
            // Return fallback suggestions
            return SmartSuggestions(
                questions: [],
                category: .custom,
                schedule: ScheduleSuggestion(frequency: .daily, times: [])
            )
        }
    }
    
    private func generateSmartSchedule(for input: String, category: TrackingCategory) async -> ScheduleSuggestion {
        // Use AI to suggest optimal scheduling based on the goal type
        switch category {
        case .health:
            return ScheduleSuggestion(
                frequency: .daily,
                times: [
                    DateComponents(hour: 8, minute: 0), // Morning
                    DateComponents(hour: 20, minute: 0)  // Evening
                ]
            )
        case .fitness:
            return ScheduleSuggestion(
                frequency: .daily,
                times: [
                    DateComponents(hour: 7, minute: 0), // Pre-workout
                    DateComponents(hour: 18, minute: 0) // Post-work
                ]
            )
        case .productivity:
            return ScheduleSuggestion(
                frequency: .daily,
                times: [
                    DateComponents(hour: 9, minute: 0),  // Start of work
                    DateComponents(hour: 15, minute: 0), // Mid-afternoon
                    DateComponents(hour: 17, minute: 0)  // End of work
                ]
            )
        default:
            return ScheduleSuggestion(
                frequency: .daily,
                times: [DateComponents(hour: 12, minute: 0)]
            )
        }
    }
    
    func generateInsights(for goal: TrackingGoal) async -> [AIInsight] {
        return await insightsEngine.generateInsights(for: goal)
    }
}

struct SmartSuggestions {
    let questions: [QuestionSuggestion]
    let category: TrackingCategory
    let schedule: ScheduleSuggestion
}

struct ScheduleSuggestion {
    let frequency: Frequency
    let times: [DateComponents]
}

// AI Insights Engine
class AIInsightsEngine {
    func generateInsights(for goal: TrackingGoal) async -> [AIInsight] {
        let dataPoints = goal.dataPoints.sorted { $0.timestamp < $1.timestamp }
        var insights: [AIInsight] = []
        
        // Trend analysis
        if let trendInsight = analyzeTrend(dataPoints) {
            insights.append(trendInsight)
        }
        
        // Pattern recognition
        if let patternInsight = recognizePatterns(dataPoints) {
            insights.append(patternInsight)
        }
        
        // Goal achievement prediction
        if let predictionInsight = predictGoalAchievement(for: goal, dataPoints: dataPoints) {
            insights.append(predictionInsight)
        }
        
        return insights
    }
    
    private func analyzeTrend(_ dataPoints: [DataPoint]) -> AIInsight? {
        guard dataPoints.count >= 7 else { return nil }
        
        let recentValues = dataPoints.suffix(7).compactMap { $0.numericValue }
        let previousValues = dataPoints.dropLast(7).suffix(7).compactMap { $0.numericValue }
        
        guard !recentValues.isEmpty && !previousValues.isEmpty else { return nil }
        
        let recentAverage = recentValues.reduce(0, +) / Double(recentValues.count)
        let previousAverage = previousValues.reduce(0, +) / Double(previousValues.count)
        
        let changePercent = ((recentAverage - previousAverage) / previousAverage) * 100
        
        if abs(changePercent) > 10 {
            return AIInsight(
                type: .trend,
                title: changePercent > 0 ? "Improving Trend" : "Declining Trend",
                message: "Your progress has \(changePercent > 0 ? "improved" : "declined") by \(Int(abs(changePercent)))% this week.",
                confidence: 0.8,
                actionable: true,
                suggestions: changePercent < 0 ? ["Consider adjusting your schedule", "Review what worked in previous weeks"] : []
            )
        }
        
        return nil
    }
    
    private func recognizePatterns(_ dataPoints: [DataPoint]) -> AIInsight? {
        // Analyze day-of-week patterns
        var weekdayPerformance: [Int: [Double]] = [:]
        
        for dataPoint in dataPoints {
            let weekday = Calendar.current.component(.weekday, from: dataPoint.timestamp)
            if let value = dataPoint.numericValue {
                weekdayPerformance[weekday, default: []].append(value)
            }
        }
        
        // Find best and worst performing days
        var dayAverages: [(Int, Double)] = []
        for (day, values) in weekdayPerformance {
            let average = values.reduce(0, +) / Double(values.count)
            dayAverages.append((day, average))
        }
        
        dayAverages.sort { $0.1 > $1.1 }
        
        if dayAverages.count >= 2 {
            let bestDay = dayAverages[0]
            let worstDay = dayAverages.last!
            
            let dayFormatter = DateFormatter()
            dayFormatter.dateFormat = "EEEE"
            
            let bestDayName = dayFormatter.weekdaySymbols[bestDay.0 - 1]
            let worstDayName = dayFormatter.weekdaySymbols[worstDay.0 - 1]
            
            return AIInsight(
                type: .pattern,
                title: "Weekly Pattern Detected",
                message: "You perform best on \(bestDayName) and struggle most on \(worstDayName).",
                confidence: 0.7,
                actionable: true,
                suggestions: ["Schedule more reminders on \(worstDayName)", "Replicate \(bestDayName)'s success factors"]
            )
        }
        
        return nil
    }
    
    private func predictGoalAchievement(for goal: TrackingGoal, dataPoints: [DataPoint]) -> AIInsight? {
        // Simple linear prediction based on recent trend
        guard dataPoints.count >= 14 else { return nil }
        
        let recentData = dataPoints.suffix(14)
        let values = recentData.compactMap { $0.numericValue }
        
        guard values.count >= 10 else { return nil }
        
        // Calculate trend slope
        let n = Double(values.count)
        let sumX = (1...values.count).reduce(0, +)
        let sumY = values.reduce(0, +)
        let sumXY = zip(1...values.count, values).map { Double($0.0) * $0.1 }.reduce(0, +)
        let sumXX = (1...values.count).map { $0 * $0 }.reduce(0, +)
        
        let slope = (n * sumXY - Double(sumX) * sumY) / (n * Double(sumXX) - Double(sumX * sumX))
        
        // Predict next week's performance
        let currentAverage = values.reduce(0, +) / Double(values.count)
        let predictedValue = currentAverage + (slope * 7)
        
        let targetValue = goal.questions.first?.maxValue ?? 100
        
        if predictedValue >= targetValue * 0.9 {
            return AIInsight(
                type: .prediction,
                title: "Goal Achievement Likely",
                message: "Based on your current trend, you're likely to achieve your goal this week!",
                confidence: 0.75,
                actionable: false,
                suggestions: []
            )
        } else if predictedValue < targetValue * 0.5 {
            return AIInsight(
                type: .prediction,
                title: "Goal At Risk",
                message: "Current trend suggests you may not reach your goal. Consider increasing frequency.",
                confidence: 0.65,
                actionable: true,
                suggestions: ["Increase reminder frequency", "Lower target temporarily", "Review obstacles"]
            )
        }
        
        return nil
    }
}

struct AIInsight {
    let type: InsightType
    let title: String
    let message: String
    let confidence: Double
    let actionable: Bool
    let suggestions: [String]
    
    enum InsightType {
        case trend
        case pattern
        case prediction
        case achievement
    }
}
```

### 4. Error Handling & Resilience

#### Comprehensive Error Management

```swift
// ErrorManager.swift
import Foundation
import OSLog

class ErrorManager: ObservableObject {
    static let shared = ErrorManager()
    
    private let logger = Logger(subsystem: "com.lifeupdate.app", category: "ErrorManager")
    
    @Published var currentError: AppError?
    @Published var errorHistory: [ErrorRecord] = []
    
    func handle(error: Error, context: String = "", file: String = #file, function: String = #function, line: Int = #line) {
        let appError = AppError.from(error, context: context, file: file, function: function, line: line)
        
        // Log error
        logger.error("Error in \(function): \(appError.localizedDescription)")
        
        // Record error
        let record = ErrorRecord(
            error: appError,
            timestamp: Date(),
            context: context,
            location: "\(file):\(function):\(line)"
        )
        
        DispatchQueue.main.async {
            self.errorHistory.append(record)
            
            // Show user-facing errors
            if appError.shouldDisplayToUser {
                self.currentError = appError
            }
            
            // Cleanup old errors
            if self.errorHistory.count > 100 {
                self.errorHistory.removeFirst()
            }
        }
        
        // Send analytics (if user consented)
        sendErrorAnalytics(appError)
    }
    
    func dismissCurrentError() {
        currentError = nil
    }
    
    private func sendErrorAnalytics(_ error: AppError) {
        // Only send anonymized error data if user has consented
        // This would integrate with privacy-focused analytics
    }
}

enum AppError: Error, LocalizedError, Identifiable {
    case dataCorruption(String)
    case networkUnavailable
    case authenticationFailed
    case notificationPermissionDenied
    case cloudSyncFailed(Error)
    case aiProcessingFailed(Error)
    case invalidInput(String)
    case resourceNotFound(String)
    case unknown(Error)
    
    var id: String {
        switch self {
        case .dataCorruption(let message): return "dataCorruption_\(message.hashValue)"
        case .networkUnavailable: return "networkUnavailable"
        case .authenticationFailed: return "authenticationFailed"
        case .notificationPermissionDenied: return "notificationPermissionDenied"
        case .cloudSyncFailed: return "cloudSyncFailed"
        case .aiProcessingFailed: return "aiProcessingFailed"
        case .invalidInput(let message): return "invalidInput_\(message.hashValue)"
        case .resourceNotFound(let message): return "resourceNotFound_\(message.hashValue)"
        case .unknown: return "unknown"
        }
    }
    
    var errorDescription: String? {
        switch self {
        case .dataCorruption(let message):
            return "Data corruption detected: \(message)"
        case .networkUnavailable:
            return "Network connection is not available"
        case .authenticationFailed:
            return "Authentication failed. Please try again."
        case .notificationPermissionDenied:
            return "Notification permission is required for this feature"
        case .cloudSyncFailed(let error):
            return "Cloud sync failed: \(error.localizedDescription)"
        case .aiProcessingFailed(let error):
            return "AI processing failed: \(error.localizedDescription)"
        case .invalidInput(let message):
            return "Invalid input: \(message)"
        case .resourceNotFound(let resource):
            return "Resource not found: \(resource)"
        case .unknown(let error):
            return "An unexpected error occurred: \(error.localizedDescription)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .dataCorruption:
            return "Try restarting the app or contact support if the problem persists."
        case .networkUnavailable:
            return "Check your internet connection and try again."
        case .authenticationFailed:
            return "Check your credentials and try again."
        case .notificationPermissionDenied:
            return "Enable notifications in Settings to use this feature."
        case .cloudSyncFailed:
            return "Check your iCloud settings and internet connection."
        case .aiProcessingFailed:
            return "Try again or use manual input options."
        case .invalidInput:
            return "Please check your input and try again."
        case .resourceNotFound:
            return "The requested resource could not be found."
        case .unknown:
            return "Please try again or contact support if the problem persists."
        }
    }
    
    var shouldDisplayToUser: Bool {
        switch self {
        case .dataCorruption, .authenticationFailed, .notificationPermissionDenied, .invalidInput:
            return true
        case .networkUnavailable, .cloudSyncFailed, .aiProcessingFailed:
            return true
        case .resourceNotFound, .unknown:
            return false
        }
    }
    
    static func from(_ error: Error, context: String, file: String, function: String, line: Int) -> AppError {
        if let appError = error as? AppError {
            return appError
        }
        
        // Map system errors to app errors
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
                return .networkUnavailable
            default:
                return .unknown(error)
            }
        }
        
        if let ckError = error as? CKError {
            return .cloudSyncFailed(error)
        }
        
        return .unknown(error)
    }
}

struct ErrorRecord {
    let error: AppError
    let timestamp: Date
    let context: String
    let location: String
}
```

## Performance Optimization

### Memory Management

```swift
// PerformanceOptimizer.swift
import SwiftUI
import SwiftData

class PerformanceOptimizer: ObservableObject {
    static let shared = PerformanceOptimizer()
    
    // Chart image caching
    private var chartImageCache = NSCache<NSString, NSImage>()
    
    // Data pagination
    private let defaultPageSize = 50
    
    init() {
        setupCacheConfiguration()
    }
    
    private func setupCacheConfiguration() {
        chartImageCache.countLimit = 20
        chartImageCache.totalCostLimit = 50 * 1024 * 1024 // 50MB
    }
    
    // Efficient data loading
    func createPaginatedDescriptor<T: PersistentModel>(
        for type: T.Type,
        page: Int = 0,
        pageSize: Int? = nil
    ) -> FetchDescriptor<T> {
        let limit = pageSize ?? defaultPageSize
        let offset = page * limit
        
        return FetchDescriptor<T>(
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)],
            fetchLimit: limit,
            fetchOffset: offset
        )
    }
    
    // Background processing
    func performBackgroundTask<T>(_ task: @escaping () async throws -> T) async throws -> T {
        return try await withCheckedThrowingContinuation { continuation in
            Task.detached {
                do {
                    let result = try await task()
                    continuation.resume(returning: result)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    
    // Memory pressure handling
    func handleMemoryPressure() {
        chartImageCache.removeAllObjects()
        
        // Force garbage collection
        autoreleasepool {
            // Cleanup temporary objects
        }
    }
}

// Efficient view loading modifier
struct LazyLoadingModifier: ViewModifier {
    let threshold: CGFloat
    let onAppear: () -> Void
    
    func body(content: Content) -> some View {
        content
            .onAppear {
                onAppear()
            }
            .onDisappear {
                // Cleanup when view disappears
            }
    }
}

extension View {
    func lazyLoad(threshold: CGFloat = 100, onAppear: @escaping () -> Void) -> some View {
        modifier(LazyLoadingModifier(threshold: threshold, onAppear: onAppear))
    }
}
```

## Security & Privacy

### Data Protection

```swift
// SecurityManager.swift
import CryptoKit
import LocalAuthentication

class SecurityManager: ObservableObject {
    static let shared = SecurityManager()
    
    @Published var isDeviceSecure = false
    @Published var biometricType: LABiometryType = .none
    
    private let keychain = KeychainManager()
    
    func initializeSecurity() async {
        await checkDeviceSecurity()
        await checkBiometricCapabilities()
    }
    
    private func checkDeviceSecurity() async {
        let context = LAContext()
        var error: NSError?
        
        let canEvaluate = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
        
        await MainActor.run {
            isDeviceSecure = canEvaluate
        }
    }
    
    private func checkBiometricCapabilities() async {
        let context = LAContext()
        var error: NSError?
        
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            await MainActor.run {
                biometricType = .none
            }
            return
        }
        
        await MainActor.run {
            biometricType = context.biometryType
        }
    }
    
    func encryptSensitiveData(_ data: Data) throws -> Data {
        let key = SymmetricKey(size: .bits256)
        return try AES.GCM.seal(data, using: key).combined!
    }
    
    func decryptSensitiveData(_ encryptedData: Data) throws -> Data {
        let key = SymmetricKey(size: .bits256)
        let sealedBox = try AES.GCM.SealedBox(combined: encryptedData)
        return try AES.GCM.open(sealedBox, using: key)
    }
}

class KeychainManager {
    func store(_ data: Data, for key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        
        let status = SecItemAdd(query as CFDictionary, nil)
        
        if status == errSecDuplicateItem {
            try update(data, for: key)
        } else if status != errSecSuccess {
            throw KeychainError.storeFailed(status)
        }
    }
    
    func retrieve(for key: String) throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        guard status == errSecSuccess,
              let data = result as? Data else {
            throw KeychainError.retrieveFailed(status)
        }
        
        return data
    }
    
    private func update(_ data: Data, for key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ]
        
        let updateData: [String: Any] = [
            kSecValueData as String: data
        ]
        
        let status = SecItemUpdate(query as CFDictionary, updateData as CFDictionary)
        
        guard status == errSecSuccess else {
            throw KeychainError.updateFailed(status)
        }
    }
}

enum KeychainError: Error {
    case storeFailed(OSStatus)
    case retrieveFailed(OSStatus)
    case updateFailed(OSStatus)
}
```

## Testing Strategy

### Unit Testing Framework

```swift
// TestingFramework.swift
import XCTest
import SwiftData
@testable import LifeUpdates

class LifeUpdatesTests: XCTestCase {
    var container: ModelContainer!
    var context: ModelContext!
    
    override func setUp() async throws {
        // Create in-memory container for testing
        let schema = Schema([TrackingGoal.self, Question.self, DataPoint.self])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [configuration])
        context = ModelContext(container)
    }
    
    override func tearDown() async throws {
        container = nil
        context = nil
    }
    
    func testGoalCreation() throws {
        let goal = TrackingGoal(title: "Test Goal", description: "Test", category: .health)
        context.insert(goal)
        try context.save()
        
        let goals = try context.fetch(FetchDescriptor<TrackingGoal>())
        XCTAssertEqual(goals.count, 1)
        XCTAssertEqual(goals.first?.title, "Test Goal")
    }
    
    func testDataPointCalculations() throws {
        let goal = TrackingGoal(title: "Water", description: "Daily water", category: .health)
        
        // Add test data points
        for i in 1...10 {
            let question = Question(text: "How much water?", responseType: .numeric)
            let dataPoint = DataPoint(questionId: question.id, goal: goal)
            dataPoint.numericValue = Double(i)
            goal.dataPoints.append(dataPoint)
        }
        
        // Test completion rate calculation
        let expectedRate = 1.0 // All data points have values
        XCTAssertEqual(goal.completionRate, expectedRate, accuracy: 0.01)
    }
}

// Mock services for testing
class MockNotificationManager: NotificationManager {
    var scheduledNotifications: [String] = []
    
    override func scheduleNotifications(for goal: TrackingGoal) async {
        scheduledNotifications.append(goal.id.uuidString)
    }
}

class MockAIService: AIServiceManager {
    override func generateSmartSuggestions(for input: String) async -> SmartSuggestions {
        return SmartSuggestions(
            questions: [
                QuestionSuggestion(text: "Mock question", responseType: .numeric)
            ],
            category: .health,
            schedule: ScheduleSuggestion(frequency: .daily, times: [])
        )
    }
}
```

This comprehensive technical architecture provides a solid foundation for building a sophisticated, Apple platform-native tracking application that leverages the latest iOS and macOS technologies while maintaining privacy, performance, and user experience standards.
