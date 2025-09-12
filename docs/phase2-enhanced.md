# Phase 2: Enhanced Features (Weeks 4-6)

## Overview

This phase introduces advanced Apple platform capabilities including Apple Intelligence integration, sophisticated notification systems, data visualization with Swift Charts, and intelligent scheduling features.

## Progress status (updated)

- Swift Charts: Initial Trends view implemented with basic numeric/scale charts and timeframe filters
- Notifications: Per-question categories created; quick actions for Yes/No and scales save DataPoints directly on main context; deep link to open the app from notifications wired
- AppEnvironment: Introduced global ModelContainer access for notification/background handlers, resolving MainActor isolation
- Snooze: "Remind Later" quick action now schedules a follow-up notification (+1h)
- Focus/Background/HealthKit: Initial scaffolding added (FocusFilterManager placeholder, BackgroundTaskManager skeleton, HealthKitManager with auth UI)
- AI suggestions: Not yet implemented (planned)

## Technical Enhancements

### Apple Intelligence Integration

#### On-Device AI Processing

```swift
// AIQuestionGenerator.swift
import CoreML
import NaturalLanguage

@MainActor
class AIQuestionGenerator: ObservableObject {
    private let nlModel: NLModel?
    private let embeddingModel: MLModel?
    
    init() {
        // Load Core ML model for question generation
        self.nlModel = try? NLModel(mlModel: MLModel(contentsOf: Bundle.main.url(forResource: "QuestionGenerator", withExtension: "mlmodelc")!))
        self.embeddingModel = try? MLModel(contentsOf: Bundle.main.url(forResource: "TextEmbedding", withExtension: "mlmodelc")!)
    }
    
    func generateQuestions(for goal: String, category: TrackingCategory) async -> [QuestionSuggestion] {
        // Use Apple Intelligence APIs for question generation
        let suggestions = await generateQuestionsUsingAppleIntelligence(goal: goal, category: category)
        
        // Fallback to Core ML if Apple Intelligence unavailable
        if suggestions.isEmpty {
            return await generateQuestionsUsingCoreML(goal: goal, category: category)
        }
        
        return suggestions
    }
    
    private func generateQuestionsUsingAppleIntelligence(goal: String, category: TrackingCategory) async -> [QuestionSuggestion] {
        // Implementation using Apple Intelligence APIs
        // This would use the new AI frameworks introduced in iOS 18
        
        let prompt = """
        Generate 5 relevant tracking questions for the goal: "\(goal)" in the \(category.displayName) category.
        Questions should be:
        - Clear and specific
        - Easy to answer quickly
        - Measurable or quantifiable
        - Motivating and positive
        
        Format as JSON array with question text and response type.
        """
        
        // Use Apple Intelligence text generation
        // This is a placeholder for the actual Apple Intelligence API
        return await processWithAppleIntelligence(prompt: prompt)
    }
    
    private func generateQuestionsUsingCoreML(goal: String, category: TrackingCategory) async -> [QuestionSuggestion] {
        guard let nlModel = nlModel else { return defaultQuestions(for: category) }
        
        // Use Core ML for on-device processing
        let input = "\(goal) \(category.rawValue)"
        
        do {
            let prediction = try nlModel.prediction(from: input)
            return parseMLOutput(prediction)
        } catch {
            print("Core ML prediction failed: \(error)")
            return defaultQuestions(for: category)
        }
    }
    
    private func defaultQuestions(for category: TrackingCategory) -> [QuestionSuggestion] {
        // Curated questions by category
        switch category {
        case .health:
            return [
                QuestionSuggestion(text: "How many glasses of water have you had today?", responseType: .numeric),
                QuestionSuggestion(text: "How would you rate your energy level today (1-10)?", responseType: .scale),
                QuestionSuggestion(text: "Did you take your vitamins today?", responseType: .boolean),
                QuestionSuggestion(text: "How many hours of sleep did you get last night?", responseType: .numeric),
                QuestionSuggestion(text: "How are you feeling overall today?", responseType: .scale)
            ]
        case .fitness:
            return [
                QuestionSuggestion(text: "How many minutes did you exercise today?", responseType: .numeric),
                QuestionSuggestion(text: "Did you reach your step goal today?", responseType: .boolean),
                QuestionSuggestion(text: "How intense was your workout (1-10)?", responseType: .scale),
                QuestionSuggestion(text: "What type of exercise did you do?", responseType: .multipleChoice, options: ["Cardio", "Strength", "Yoga", "Sports", "Walking"]),
                QuestionSuggestion(text: "How motivated do you feel to exercise tomorrow?", responseType: .scale)
            ]
        case .productivity:
            return [
                QuestionSuggestion(text: "How many important tasks did you complete today?", responseType: .numeric),
                QuestionSuggestion(text: "How focused were you today (1-10)?", responseType: .scale),
                QuestionSuggestion(text: "Did you achieve your main goal for today?", responseType: .boolean),
                QuestionSuggestion(text: "How many hours did you spend on focused work?", responseType: .numeric),
                QuestionSuggestion(text: "How satisfied are you with today's progress?", responseType: .scale)
            ]
        case .habits:
            return [
                QuestionSuggestion(text: "Did you practice your habit today?", responseType: .boolean),
                QuestionSuggestion(text: "How consistent have you been this week (1-10)?", responseType: .scale),
                QuestionSuggestion(text: "How many days in a row have you maintained this habit?", responseType: .numeric),
                QuestionSuggestion(text: "How challenging was it to maintain your habit today?", responseType: .scale),
                QuestionSuggestion(text: "What helped you succeed today?", responseType: .text)
            ]
        default:
            return [
                QuestionSuggestion(text: "How would you rate your progress today (1-10)?", responseType: .scale),
                QuestionSuggestion(text: "Did you make progress toward your goal?", responseType: .boolean),
                QuestionSuggestion(text: "What's one thing you accomplished today?", responseType: .text)
            ]
        }
    }
    
    private func processWithAppleIntelligence(prompt: String) async -> [QuestionSuggestion] {
        // Placeholder for Apple Intelligence API integration
        // This would use the new iOS 18 AI capabilities
        return []
    }
    
    private func parseMLOutput(_ prediction: Any) -> [QuestionSuggestion] {
        // Parse Core ML output into question suggestions
        return []
    }
}

struct QuestionSuggestion {
    let text: String
    let responseType: ResponseType
    let options: [String]?
    let confidence: Double
    
    init(text: String, responseType: ResponseType, options: [String]? = nil, confidence: Double = 1.0) {
        self.text = text
        self.responseType = responseType
        self.options = options
        self.confidence = confidence
    }
}
```

#### Smart Categorization

```swift
// SmartCategorizationService.swift
import CoreML
import NaturalLanguage

class SmartCategorizationService: ObservableObject {
    private let classifier: NLModel?
    
    init() {
        // Load pre-trained categorization model
        self.classifier = try? NLModel(mlModel: MLModel(contentsOf: Bundle.main.url(forResource: "CategoryClassifier", withExtension: "mlmodelc")!))
    }
    
    func suggestCategory(for goalTitle: String, description: String) async -> TrackingCategory {
        let combinedText = "\(goalTitle) \(description)".lowercased()
        
        // Use Natural Language framework for classification
        let language = NLLanguageRecognizer.dominantLanguage(for: combinedText) ?? .english
        
        guard let classifier = classifier else {
            return classifyWithKeywords(combinedText)
        }
        
        do {
            let prediction = try classifier.prediction(from: combinedText)
            return parseCategory(prediction) ?? classifyWithKeywords(combinedText)
        } catch {
            return classifyWithKeywords(combinedText)
        }
    }
    
    private func classifyWithKeywords(_ text: String) -> TrackingCategory {
        let healthKeywords = ["water", "sleep", "vitamin", "medication", "health", "wellness", "nutrition", "diet"]
        let fitnessKeywords = ["exercise", "workout", "run", "gym", "fitness", "strength", "cardio", "steps"]
        let productivityKeywords = ["work", "task", "productivity", "focus", "goal", "project", "deadline"]
        let habitKeywords = ["habit", "routine", "daily", "practice", "consistency", "meditation"]
        let moodKeywords = ["mood", "feeling", "emotion", "stress", "anxiety", "happiness", "mental"]
        let learningKeywords = ["learn", "study", "read", "book", "course", "skill", "education"]
        
        if healthKeywords.contains(where: text.contains) { return .health }
        if fitnessKeywords.contains(where: text.contains) { return .fitness }
        if productivityKeywords.contains(where: text.contains) { return .productivity }
        if habitKeywords.contains(where: text.contains) { return .habits }
        if moodKeywords.contains(where: text.contains) { return .mood }
        if learningKeywords.contains(where: text.contains) { return .learning }
        
        return .custom
    }
    
    private func parseCategory(_ prediction: Any) -> TrackingCategory? {
        // Parse ML model output to category
        return nil
    }
}
```

### Advanced Notification System

#### Live Activities Integration

```swift
// LiveActivityManager.swift
import ActivityKit
import WidgetKit

@available(iOS 16.1, *)
class LiveActivityManager: ObservableObject {
    
    func startLiveActivity(for goal: TrackingGoal) async {
        let attributes = TrackingActivityAttributes(goalTitle: goal.title)
        let initialState = TrackingActivityAttributes.ContentState(
            currentValue: goal.latestDataPoint?.numericValue ?? 0,
            targetValue: goal.questions.first?.maxValue ?? 100,
            lastUpdated: Date()
        )
        
        do {
            let activity = try Activity<TrackingActivityAttributes>.request(
                attributes: attributes,
                contentState: initialState,
                pushType: .token
            )
            
            print("Started Live Activity: \(activity.id)")
        } catch {
            print("Failed to start Live Activity: \(error)")
        }
    }
    
    func updateLiveActivity(for goal: TrackingGoal, with value: Double) async {
        let activities = Activity<TrackingActivityAttributes>.activities
        
        guard let activity = activities.first(where: { $0.attributes.goalTitle == goal.title }) else {
            return
        }
        
        let updatedState = TrackingActivityAttributes.ContentState(
            currentValue: value,
            targetValue: goal.questions.first?.maxValue ?? 100,
            lastUpdated: Date()
        )
        
        await activity.update(using: updatedState)
    }
    
    func endLiveActivity(for goal: TrackingGoal) async {
        let activities = Activity<TrackingActivityAttributes>.activities
        
        guard let activity = activities.first(where: { $0.attributes.goalTitle == goal.title }) else {
            return
        }
        
        await activity.end(dismissalPolicy: .immediate)
    }
}

// TrackingActivityAttributes.swift
import ActivityKit

struct TrackingActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var currentValue: Double
        var targetValue: Double
        var lastUpdated: Date
        
        var progress: Double {
            guard targetValue > 0 else { return 0 }
            return min(currentValue / targetValue, 1.0)
        }
        
        var isComplete: Bool {
            currentValue >= targetValue
        }
    }
    
    var goalTitle: String
}
```

#### Interactive Notifications with Custom UI

```swift
// NotificationContentExtension.swift
import UserNotifications
import UserNotificationsUI
import SwiftUI

class NotificationViewController: UIViewController, UNNotificationContentExtension {
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupSwiftUIContent()
    }
    
    func didReceive(_ notification: UNNotification) {
        let userInfo = notification.request.content.userInfo
        
        guard let goalId = userInfo["goalId"] as? String,
              let questionId = userInfo["questionId"] as? String,
              let responseType = userInfo["responseType"] as? String else {
            return
        }
        
        // Update SwiftUI content with notification data
        updateContent(goalId: goalId, questionId: questionId, responseType: responseType)
    }
    
    private func setupSwiftUIContent() {
        let hostingController = UIHostingController(rootView: NotificationContentView())
        addChild(hostingController)
        view.addSubview(hostingController.view)
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            hostingController.view.topAnchor.constraint(equalTo: view.topAnchor),
            hostingController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        
        hostingController.didMove(toParent: self)
    }
    
    private func updateContent(goalId: String, questionId: String, responseType: String) {
        // Update the SwiftUI view with notification context
    }
}

struct NotificationContentView: View {
    @State private var selectedValue: Double = 5
    @State private var textResponse: String = ""
    @State private var boolResponse: Bool?
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "target")
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading) {
                    Text("Water Intake")
                        .font(.headline)
                    Text("How many glasses have you had?")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            
            // Dynamic input based on response type
            VStack(spacing: 12) {
                HStack {
                    Text("0")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Slider(value: $selectedValue, in: 0...20, step: 1)
                    
                    Text("20")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Text("\(Int(selectedValue)) glasses")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.blue)
            }
            
            HStack(spacing: 12) {
                Button("Submit") {
                    submitResponse()
                }
                .buttonStyle(.borderedProminent)
                
                Button("Remind Later") {
                    snoozeNotification()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
    }
    
    private func submitResponse() {
        // Submit response and dismiss notification
    }
    
    private func snoozeNotification() {
        // Schedule snooze notification
    }
}
```

### Data Visualization with Swift Charts

#### Advanced Chart Components

```swift
// ProgressChartView.swift
import SwiftUI
import Charts

struct ProgressChartView: View {
    let goal: TrackingGoal
    let dataPoints: [DataPoint]
    @State private var selectedTimeframe: TimeFrame = .week
    @State private var selectedDataPoint: DataPoint?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Chart header
            HStack {
                VStack(alignment: .leading) {
                    Text(goal.title)
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("Progress over time")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Picker("Timeframe", selection: $selectedTimeframe) {
                    ForEach(TimeFrame.allCases, id: \.self) { timeframe in
                        Text(timeframe.displayName).tag(timeframe)
                    }
                }
                .pickerStyle(.segmented)
            }
            
            // Main chart
            Chart(filteredDataPoints) { dataPoint in
                LineMark(
                    x: .value("Date", dataPoint.timestamp),
                    y: .value("Value", dataPoint.numericValue ?? 0)
                )
                .foregroundStyle(goal.category.color.gradient)
                .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                
                AreaMark(
                    x: .value("Date", dataPoint.timestamp),
                    y: .value("Value", dataPoint.numericValue ?? 0)
                )
                .foregroundStyle(goal.category.color.opacity(0.1))
                
                if let selectedDataPoint, selectedDataPoint.id == dataPoint.id {
                    RuleMark(x: .value("Date", dataPoint.timestamp))
                        .foregroundStyle(.gray.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [5]))
                    
                    PointMark(
                        x: .value("Date", dataPoint.timestamp),
                        y: .value("Value", dataPoint.numericValue ?? 0)
                    )
                    .foregroundStyle(goal.category.color)
                    .symbolSize(100)
                }
            }
            .frame(height: 200)
            .chartXAxis {
                AxisMarks(values: .stride(by: selectedTimeframe.axisStride)) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel(format: selectedTimeframe.dateFormat)
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel()
                }
            }
            .chartAngleSelection(value: .constant(nil))
            .chartBackground { proxy in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                updateSelection(at: value.location, proxy: proxy)
                            }
                            .onEnded { _ in
                                selectedDataPoint = nil
                            }
                    )
            }
            
            // Statistics
            statisticsView
            
            // Insights
            if let insights = generateInsights() {
                insightsView(insights)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 8)
    }
    
    private var filteredDataPoints: [DataPoint] {
        let cutoffDate = Calendar.current.date(byAdding: selectedTimeframe.dateComponent, value: -selectedTimeframe.value, to: Date()) ?? Date()
        return dataPoints
            .filter { $0.timestamp >= cutoffDate }
            .sorted { $0.timestamp < $1.timestamp }
    }
    
    private var statisticsView: some View {
        HStack(spacing: 20) {
            StatisticView(
                title: "Average",
                value: String(format: "%.1f", averageValue),
                color: goal.category.color
            )
            
            StatisticView(
                title: "Best",
                value: String(format: "%.1f", maxValue),
                color: .green
            )
            
            StatisticView(
                title: "Trend",
                value: trendDirection,
                color: trendColor
            )
            
            StatisticView(
                title: "Streak",
                value: "\(currentStreak) days",
                color: .orange
            )
        }
    }
    
    private func insightsView(_ insights: [Insight]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Insights")
                .font(.headline)
                .fontWeight(.semibold)
            
            ForEach(insights) { insight in
                HStack {
                    Image(systemName: insight.iconName)
                        .foregroundColor(insight.color)
                    
                    Text(insight.message)
                        .font(.subheadline)
                    
                    Spacer()
                }
                .padding(.vertical, 4)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func updateSelection(at location: CGPoint, proxy: ChartProxy) {
        guard let date: Date = proxy.value(atX: location.x) else { return }
        
        // Find the closest data point
        selectedDataPoint = filteredDataPoints.min { dataPoint1, dataPoint2 in
            abs(dataPoint1.timestamp.timeIntervalSince(date)) < abs(dataPoint2.timestamp.timeIntervalSince(date))
        }
    }
    
    private var averageValue: Double {
        guard !filteredDataPoints.isEmpty else { return 0 }
        let sum = filteredDataPoints.compactMap { $0.numericValue }.reduce(0, +)
        return sum / Double(filteredDataPoints.count)
    }
    
    private var maxValue: Double {
        filteredDataPoints.compactMap { $0.numericValue }.max() ?? 0
    }
    
    private var trendDirection: String {
        guard filteredDataPoints.count >= 2 else { return "—" }
        let recent = filteredDataPoints.suffix(7).compactMap { $0.numericValue }.average
        let previous = filteredDataPoints.dropLast(7).suffix(7).compactMap { $0.numericValue }.average
        
        if recent > previous { return "↗" }
        else if recent < previous { return "↘" }
        else { return "→" }
    }
    
    private var trendColor: Color {
        switch trendDirection {
        case "↗": return .green
        case "↘": return .red
        default: return .gray
        }
    }
    
    private var currentStreak: Int {
        // Calculate consecutive days with data
        let calendar = Calendar.current
        var streak = 0
        var currentDate = calendar.startOfDay(for: Date())
        
        while true {
            let hasDataForDate = filteredDataPoints.contains { calendar.isDate($0.timestamp, inSameDayAs: currentDate) }
            if hasDataForDate {
                streak += 1
                currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate
            } else {
                break
            }
        }
        
        return streak
    }
    
    private func generateInsights() -> [Insight]? {
        var insights: [Insight] = []
        
        // Consistency insight
        if currentStreak >= 7 {
            insights.append(Insight(
                message: "Great job! You've been consistent for \(currentStreak) days.",
                iconName: "flame.fill",
                color: .orange
            ))
        }
        
        // Improvement insight
        let recentAverage = filteredDataPoints.suffix(7).compactMap { $0.numericValue }.average
        let previousAverage = filteredDataPoints.dropLast(7).suffix(7).compactMap { $0.numericValue }.average
        
        if recentAverage > previousAverage * 1.1 {
            insights.append(Insight(
                message: "You're improving! \(Int((recentAverage - previousAverage) / previousAverage * 100))% better than last week.",
                iconName: "chart.line.uptrend.xyaxis",
                color: .green
            ))
        }
        
        // Weekend pattern insight
        let weekendData = filteredDataPoints.filter { Calendar.current.isDateInWeekend($0.timestamp) }
        let weekdayData = filteredDataPoints.filter { !Calendar.current.isDateInWeekend($0.timestamp) }
        
        if weekendData.compactMap({ $0.numericValue }).average < weekdayData.compactMap({ $0.numericValue }).average * 0.8 {
            insights.append(Insight(
                message: "Consider setting weekend reminders to maintain consistency.",
                iconName: "calendar.badge.exclamationmark",
                color: .blue
            ))
        }
        
        return insights.isEmpty ? nil : insights
    }
}

// Supporting types
struct StatisticView: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(color)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

struct Insight: Identifiable {
    let id = UUID()
    let message: String
    let iconName: String
    let color: Color
}

enum TimeFrame: CaseIterable {
    case week, month, quarter, year
    
    var displayName: String {
        switch self {
        case .week: return "1W"
        case .month: return "1M"
        case .quarter: return "3M"
        case .year: return "1Y"
        }
    }
    
    var dateComponent: Calendar.Component {
        switch self {
        case .week: return .day
        case .month: return .day
        case .quarter: return .month
        case .year: return .month
        }
    }
    
    var value: Int {
        switch self {
        case .week: return 7
        case .month: return 30
        case .quarter: return 3
        case .year: return 12
        }
    }
    
    var axisStride: Calendar.Component {
        switch self {
        case .week: return .day
        case .month: return .day
        case .quarter: return .weekOfYear
        case .year: return .month
        }
    }
    
    var dateFormat: Date.FormatStyle {
        switch self {
        case .week: return .dateTime.weekday(.abbreviated)
        case .month: return .dateTime.day()
        case .quarter: return .dateTime.week()
        case .year: return .dateTime.month(.abbreviated)
        }
    }
}

extension Array where Element == Double {
    var average: Double {
        guard !isEmpty else { return 0 }
        return reduce(0, +) / Double(count)
    }
}
```

### Intelligent Scheduling with Focus Integration

#### FocusFilterManager

```swift
// FocusFilterManager.swift
import UserNotifications

class FocusFilterManager: ObservableObject {
    @Published var currentFocusFilter: String?
    @Published var availableFilters: [FocusFilter] = []
    
    init() {
        loadFocusFilters()
    }
    
    func loadFocusFilters() {
        // Get available Focus filters from the system
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                // Update available filters based on system settings
                self.updateAvailableFilters(settings)
            }
        }
    }
    
    private func updateAvailableFilters(_ settings: UNNotificationSettings) {
        // Parse system focus filters and update available filters
        availableFilters = [
            FocusFilter(id: "work", name: "Work", systemImageName: "briefcase.fill"),
            FocusFilter(id: "personal", name: "Personal Time", systemImageName: "house.fill"),
            FocusFilter(id: "fitness", name: "Fitness", systemImageName: "figure.run"),
            FocusFilter(id: "sleep", name: "Sleep", systemImageName: "bed.double.fill"),
            FocusFilter(id: "driving", name: "Driving", systemImageName: "car.fill")
        ]
    }
    
    func shouldDeliverNotification(for goal: TrackingGoal, currentFocus: String?) -> Bool {
        guard let currentFocus = currentFocus else { return true }
        
        // Check if the goal category is appropriate for current focus
        switch currentFocus {
        case "work":
            return goal.category == .productivity || goal.category == .habits
        case "fitness":
            return goal.category == .fitness || goal.category == .health
        case "sleep":
            return false // Don't deliver notifications during sleep
        case "driving":
            return false // Don't deliver complex notifications while driving
        default:
            return true
        }
    }
    
    func getOptimalDeliveryTime(for goal: TrackingGoal, scheduledTime: Date) -> Date {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: scheduledTime)
        
        // Adjust delivery time based on goal category and typical focus patterns
        switch goal.category {
        case .health:
            // Health goals work well during personal time
            if hour >= 8 && hour <= 10 { return scheduledTime } // Morning routine
            if hour >= 18 && hour <= 20 { return scheduledTime } // Evening routine
            
        case .fitness:
            // Fitness reminders work best before typical workout times
            if hour >= 6 && hour <= 8 { return scheduledTime } // Morning workout
            if hour >= 17 && hour <= 19 { return scheduledTime } // Evening workout
            
        case .productivity:
            // Productivity checks work best during work hours
            if hour >= 9 && hour <= 17 { return scheduledTime }
            
        default:
            return scheduledTime
        }
        
        // If current time isn't optimal, suggest next optimal time
        return findNextOptimalTime(after: scheduledTime, for: goal.category)
    }
    
    private func findNextOptimalTime(after date: Date, for category: TrackingCategory) -> Date {
        let calendar = Calendar.current
        var nextTime = date
        
        // Find the next optimal time slot for this category
        switch category {
        case .health:
            if calendar.component(.hour, from: date) < 8 {
                nextTime = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: date) ?? date
            } else {
                nextTime = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: date) ?? date
            }
            
        case .fitness:
            if calendar.component(.hour, from: date) < 7 {
                nextTime = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: date) ?? date
            } else {
                nextTime = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: date) ?? date
            }
            
        case .productivity:
            if calendar.component(.hour, from: date) < 9 {
                nextTime = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date
            } else if calendar.component(.hour, from: date) > 17 {
                nextTime = calendar.date(byAdding: .day, value: 1, to: date) ?? date
                nextTime = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: nextTime) ?? date
            }
            
        default:
            break
        }
        
        return nextTime
    }
}

struct FocusFilter {
    let id: String
    let name: String
    let systemImageName: String
}
```

#### Background Task Manager

```swift
// BackgroundTaskManager.swift
import BackgroundTasks
import SwiftData

class BackgroundTaskManager: ObservableObject {
    static let shared = BackgroundTaskManager()
    
    private let taskIdentifier = "com.lifeupdate.intelligent-scheduling"
    
    func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            self.handleIntelligentScheduling(task: task as! BGAppRefreshTask)
        }
    }
    
    func scheduleBackgroundTask() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 4 * 60 * 60) // 4 hours
        
        do {
            try BGTaskScheduler.shared.submit(request)
            print("Background task scheduled successfully")
        } catch {
            print("Failed to schedule background task: \(error)")
        }
    }
    
    private func handleIntelligentScheduling(task: BGAppRefreshTask) {
        // Set up expiration handler
        task.expirationHandler = {
            task.setTaskCompleted(success: false)
        }
        
        // Perform intelligent scheduling updates
        Task {
            await performIntelligentScheduling()
            task.setTaskCompleted(success: true)
            
            // Schedule next background task
            scheduleBackgroundTask()
        }
    }
    
    private func performIntelligentScheduling() async {
        // Analyze user response patterns
        let patterns = await analyzeUserPatterns()
        
        // Update notification timing based on patterns
        await updateNotificationTiming(basedOn: patterns)
        
        // Clean up expired notifications
        await cleanupExpiredNotifications()
    }
    
    private func analyzeUserPatterns() async -> UserPatterns {
        // Analyze when users typically respond to notifications
        // This would use SwiftData to query response patterns
        
        return UserPatterns(
            mostActiveHours: [8, 12, 18, 21],
            preferredDaysOfWeek: [1, 2, 3, 4, 5], // Weekdays
            averageResponseTime: 15 * 60, // 15 minutes
            categoryPreferences: [
                .health: [8, 20],
                .fitness: [7, 18],
                .productivity: [9, 17]
            ]
        )
    }
    
    private func updateNotificationTiming(basedOn patterns: UserPatterns) async {
        // Update scheduled notifications based on learned patterns
        // This would reschedule notifications for optimal times
    }
    
    private func cleanupExpiredNotifications() async {
        // Remove old notification requests that are no longer needed
        let center = UNUserNotificationCenter.current()
        let pendingRequests = await center.pendingNotificationRequests()
        
        let expiredIdentifiers = pendingRequests
            .filter { request in
                // Check if notification is expired or no longer relevant
                return false // Implementation would check actual expiration logic
            }
            .map { $0.identifier }
        
        center.removePendingNotificationRequests(withIdentifiers: expiredIdentifiers)
    }
}

struct UserPatterns {
    let mostActiveHours: [Int]
    let preferredDaysOfWeek: [Int]
    let averageResponseTime: TimeInterval
    let categoryPreferences: [TrackingCategory: [Int]]
}
```

## Integration with HealthKit

```swift
// HealthKitManager.swift
import HealthKit

class HealthKitManager: ObservableObject {
    private let healthStore = HKHealthStore()
    @Published var isAuthorized = false
    
    private let typesToRead: Set<HKSampleType> = [
        HKQuantityType.quantityType(forIdentifier: .stepCount)!,
        HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning)!,
        HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!,
        HKQuantityType.quantityType(forIdentifier: .heartRate)!,
        HKQuantityType.quantityType(forIdentifier: .sleepAnalysis)!,
        HKQuantityType.quantityType(forIdentifier: .bodyMass)!,
        HKQuantityType.quantityType(forIdentifier: .height)!
    ]
    
    private let typesToWrite: Set<HKSampleType> = [
        HKQuantityType.quantityType(forIdentifier: .dietaryWater)!,
        HKCategoryType.categoryType(forIdentifier: .mindfulSession)!
    ]
    
    func requestAuthorization() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else {
            return false
        }
        
        do {
            try await healthStore.requestAuthorization(toShare: typesToWrite, read: typesToRead)
            await MainActor.run {
                isAuthorized = true
            }
            return true
        } catch {
            print("HealthKit authorization failed: \(error)")
            return false
        }
    }
    
    func writeWaterIntake(_ amount: Double, date: Date = Date()) async {
        guard let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else { return }
        
        let quantity = HKQuantity(unit: .fluidOunceUS(), doubleValue: amount)
        let sample = HKQuantitySample(type: waterType, quantity: quantity, start: date, end: date)
        
        do {
            try await healthStore.save(sample)
            print("Water intake saved to HealthKit: \(amount) fl oz")
        } catch {
            print("Failed to save water intake: \(error)")
        }
    }
    
    func readStepCount(for date: Date) async -> Double? {
        guard let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return nil }
        
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: endOfDay, options: .strictStartDate)
        
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error = error {
                    print("Failed to read step count: \(error)")
                    continuation.resume(returning: nil)
                    return
                }
                
                let stepCount = statistics?.sumQuantity()?.doubleValue(for: .count()) ?? 0
                continuation.resume(returning: stepCount)
            }
            
            healthStore.execute(query)
        }
    }
    
    func suggestHealthGoals() async -> [GoalSuggestion] {
        var suggestions: [GoalSuggestion] = []
        
        // Check if user has health data and suggest relevant goals
        if let stepCount = await readStepCount(for: Date()) {
            if stepCount > 0 {
                suggestions.append(GoalSuggestion(
                    title: "Daily Steps",
                    description: "Track your daily step count",
                    category: .fitness,
                    questions: [
                        QuestionSuggestion(text: "How many steps did you take today?", responseType: .numeric),
                        QuestionSuggestion(text: "Did you reach your step goal?", responseType: .boolean)
                    ]
                ))
            }
        }
        
        // Add more health-based suggestions
        suggestions.append(GoalSuggestion(
            title: "Water Intake",
            description: "Stay hydrated throughout the day",
            category: .health,
            questions: [
                QuestionSuggestion(text: "How many glasses of water have you had?", responseType: .numeric),
                QuestionSuggestion(text: "Are you feeling hydrated?", responseType: .boolean)
            ]
        ))
        
        return suggestions
    }
}

struct GoalSuggestion {
    let title: String
    let description: String
    let category: TrackingCategory
    let questions: [QuestionSuggestion]
}
```

## Deliverables

### Week 4: AI Integration

- [ ] Apple Intelligence question generation
- [ ] Smart categorization service
- [ ] Enhanced goal creation with AI suggestions
- [ ] Core ML model integration

### Week 5: Advanced Notifications & Visualization

- [ ] Live Activities implementation
- [ ] Interactive notification extensions
- [x] Swift Charts integration (initial TrendsView)
- [ ] Focus Filter integration
- [ ] HealthKit connectivity (auth UI added; data wiring pending)

### Week 6: Intelligence & Optimization

- [ ] Background task scheduling
- [ ] User pattern analysis
- [ ] Adaptive notification timing
- [ ] Advanced chart insights
- [ ] Performance optimization

## Success Criteria

- AI generates relevant, contextual questions for user goals
- Live Activities provide real-time progress updates
- Charts display meaningful insights and trends
- Notifications respect user's Focus settings
- HealthKit integration provides seamless data flow
- Background processing improves notification timing
- User engagement increases through intelligent features

## Technical Considerations

### Privacy & Security

- All AI processing happens on-device when possible
- Health data remains encrypted and local
- User consent for all data integrations
- Privacy manifests for data collection

### Performance

- Efficient Core ML model loading
- Chart rendering optimization for large datasets
- Background task resource management
- Memory management for Live Activities

### Platform Features

- iOS 18+ Apple Intelligence APIs
- Dynamic Island optimization
- Focus Filter compliance
- HealthKit best practices
- CloudKit sync reliability
