# Phase 1: MVP Foundation (Weeks 1-3)

## Overview

This phase establishes the core foundation using the latest Apple technologies, focusing on SwiftData for persistence, modern SwiftUI patterns, and basic notification functionality.

## Progress status (updated)

- App builds and runs on Simulator with SwiftData + CloudKit enabled
- Home list, goal creation wizard, data entry, history, and trends views are wired and functional
- Two-step Question Builder with live input preview is implemented (non-truncated question text)
- Notification permissions, per-question scheduling, categories, deep link handling, and quick actions are working
- Quick actions save DataPoints directly via the main SwiftData context
- Basic validation and error paths present; further tests and cross-device verification to follow

## Technical Stack

### Core Frameworks

- **SwiftUI 6.0**: Latest declarative UI with enhanced state management
- **SwiftData**: Apple's modern data persistence framework
- **UserNotifications**: Local and remote notification handling
- **CloudKit**: Cross-device data synchronization
- **Combine**: Reactive programming for data flow

### Project Structure

```text
Life Updates/
├── App/
│   ├── Life_UpdatesApp.swift
│   └── ContentView.swift
├── Models/
│   ├── TrackingGoal.swift
│   ├── Question.swift
│   ├── Schedule.swift
│   └── DataPoint.swift
├── Views/
│   ├── Home/
│   │   ├── HomeView.swift
│   │   └── GoalCardView.swift
│   ├── Creation/
│   │   ├── CreateGoalView.swift
│   │   ├── QuestionSelectionView.swift
│   │   └── SchedulingView.swift
│   └── Tracking/
│       ├── DataEntryView.swift
│       └── ProgressView.swift
├── ViewModels/
│   ├── HomeViewModel.swift
│   ├── CreateGoalViewModel.swift
│   └── TrackingViewModel.swift
├── Services/
│   ├── NotificationManager.swift
│   ├── DataManager.swift
│   └── CloudSyncManager.swift
└── Extensions/
    ├── Date+Extensions.swift
    └── View+Extensions.swift
```

## Implementation Details

### 1. SwiftData Setup & Models

#### App Configuration

```swift
// Life_UpdatesApp.swift
import SwiftUI
import SwiftData

@main
struct Life_UpdatesApp: App {
    var sharedModelContainer: ModelContainer = {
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

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
```

#### Enhanced SwiftData Models

```swift
// TrackingGoal.swift
import SwiftData
import Foundation

@Model
class TrackingGoal {
    @Attribute(.unique) var id: UUID
    var title: String
    var goalDescription: String
    var category: TrackingCategory
    var isActive: Bool
    var createdAt: Date
    var updatedAt: Date
    var notificationIdentifiers: [String] // For managing scheduled notifications
    
    // Relationships
    @Relationship(deleteRule: .cascade, inverse: \Question.goal) 
    var questions: [Question] = []
    
    @Relationship(deleteRule: .cascade, inverse: \Schedule.goal) 
    var schedule: Schedule?
    
    @Relationship(deleteRule: .cascade, inverse: \DataPoint.goal) 
    var dataPoints: [DataPoint] = []
    
    init(title: String, description: String, category: TrackingCategory) {
        self.id = UUID()
        self.title = title
        self.goalDescription = description
        self.category = category
        self.isActive = true
        self.createdAt = Date()
        self.updatedAt = Date()
        self.notificationIdentifiers = []
    }
    
    // Computed properties
    var latestDataPoint: DataPoint? {
        dataPoints.sorted(by: { $0.timestamp > $1.timestamp }).first
    }
    
    var completionRate: Double {
        guard !dataPoints.isEmpty else { return 0.0 }
        let completedPoints = dataPoints.filter { $0.hasValue }.count
        return Double(completedPoints) / Double(dataPoints.count)
    }
}

// Question.swift
@Model
class Question {
    @Attribute(.unique) var id: UUID
    var text: String
    var responseType: ResponseType
    var isActive: Bool
    var options: [String] = [] // For multiple choice
    var minValue: Double? // For numeric/slider
    var maxValue: Double? // For numeric/slider
    var placeholder: String?
    
    // Relationships
    var goal: TrackingGoal?
    
    init(text: String, responseType: ResponseType) {
        self.id = UUID()
        self.text = text
        self.responseType = responseType
        self.isActive = true
    }
}

// Schedule.swift
@Model
class Schedule {
    @Attribute(.unique) var id: UUID
    var startDate: Date
    var frequency: Frequency
    var times: [DateComponents] = []
    var endDate: Date?
    var timeZone: String // Store timezone identifier
    var isActive: Bool
    
    // Relationships
    var goal: TrackingGoal?
    
    init(startDate: Date = Date(), frequency: Frequency = .daily) {
        self.id = UUID()
        self.startDate = startDate
        self.frequency = frequency
        self.timeZone = TimeZone.current.identifier
        self.isActive = true
    }
    
    var timeZoneObject: TimeZone {
        TimeZone(identifier: timeZone) ?? TimeZone.current
    }
}

// DataPoint.swift
@Model
class DataPoint {
    @Attribute(.unique) var id: UUID
    var questionId: UUID
    var numericValue: Double?
    var textValue: String?
    var boolValue: Bool?
    var selectedOptions: [String] = []
    var timestamp: Date
    var mood: Int? // 1-5 scale for additional context
    
    // Relationships
    var goal: TrackingGoal?
    
    init(questionId: UUID, goal: TrackingGoal, timestamp: Date = Date()) {
        self.id = UUID()
        self.questionId = questionId
        self.goal = goal
        self.timestamp = timestamp
    }
    
    var hasValue: Bool {
        numericValue != nil || textValue != nil || boolValue != nil || !selectedOptions.isEmpty
    }
}
```

### 2. SwiftUI Architecture with Modern Patterns

#### Observable ViewModels

```swift
// HomeViewModel.swift
import SwiftUI
import SwiftData
import Observation

@Observable
class HomeViewModel {
    var goals: [TrackingGoal] = []
    var isLoading = false
    var errorMessage: String?
    
    private var modelContext: ModelContext
    private let notificationManager: NotificationManager
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        self.notificationManager = NotificationManager()
        loadGoals()
    }
    
    func loadGoals() {
        isLoading = true
        
        do {
            let descriptor = FetchDescriptor<TrackingGoal>(
                predicate: #Predicate { $0.isActive },
                sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
            )
            goals = try modelContext.fetch(descriptor)
        } catch {
            errorMessage = "Failed to load goals: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func deleteGoal(_ goal: TrackingGoal) {
        // Cancel associated notifications
        notificationManager.cancelNotifications(withIdentifiers: goal.notificationIdentifiers)
        
        // Remove from context
        modelContext.delete(goal)
        
        do {
            try modelContext.save()
            loadGoals()
        } catch {
            errorMessage = "Failed to delete goal: \(error.localizedDescription)"
        }
    }
    
    func toggleGoalActive(_ goal: TrackingGoal) {
        goal.isActive.toggle()
        goal.updatedAt = Date()
        
        if goal.isActive {
            // Reschedule notifications
            Task {
                await notificationManager.scheduleNotifications(for: goal)
            }
        } else {
            // Cancel notifications
            notificationManager.cancelNotifications(withIdentifiers: goal.notificationIdentifiers)
        }
        
        do {
            try modelContext.save()
        } catch {
            errorMessage = "Failed to update goal: \(error.localizedDescription)"
        }
    }
}
```

#### Home View with Modern SwiftUI

```swift
// HomeView.swift
import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: HomeViewModel
    @State private var showingCreateGoal = false
    
    init() {
        // Initialize with empty context, will be set in onAppear
        self._viewModel = State(initialValue: HomeViewModel(modelContext: ModelContext(Schema([TrackingGoal.self]))))
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if viewModel.goals.isEmpty {
                    emptyStateView
                } else {
                    goalsList
                }
            }
            .navigationTitle("Life Updates")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Goal", systemImage: "plus") {
                        showingCreateGoal = true
                    }
                }
            }
            .sheet(isPresented: $showingCreateGoal) {
                CreateGoalView()
                    .presentationDetents([.large])
            }
            .refreshable {
                viewModel.loadGoals()
            }
        }
        .onAppear {
            viewModel = HomeViewModel(modelContext: modelContext)
        }
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
    
    private var emptyStateView: some View {
        ContentUnavailableView {
            Label("No Tracking Goals", systemImage: "target")
        } description: {
            Text("Create your first tracking goal to start building better habits through proactive notifications.")
        } actions: {
            Button("Create Goal") {
                showingCreateGoal = true
            }
            .buttonStyle(.borderedProminent)
        }
        .symbolVariant(.fill)
    }
    
    private var goalsList: some View {
        List {
            ForEach(viewModel.goals) { goal in
                GoalCardView(goal: goal)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            viewModel.deleteGoal(goal)
                        }
                        
                        Button(goal.isActive ? "Pause" : "Resume", 
                               systemImage: goal.isActive ? "pause" : "play") {
                            viewModel.toggleGoalActive(goal)
                        }
                        .tint(.orange)
                    }
            }
        }
        .listStyle(.insetGrouped)
    }
}

// GoalCardView.swift
struct GoalCardView: View {
    let goal: TrackingGoal
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(goal.title)
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text(goal.category.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(goal.category.color.opacity(0.2))
                        .clipShape(Capsule())
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(Int(goal.completionRate * 100))%")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(goal.category.color)
                    
                    Text("Complete")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            if !goal.isActive {
                Label("Paused", systemImage: "pause.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            
            // Progress indicator
            ProgressView(value: goal.completionRate)
                .progressViewStyle(.linear)
                .tint(goal.category.color)
                .scaleEffect(y: 1.5)
            
            if let latestDataPoint = goal.latestDataPoint {
                HStack {
                    Text("Last updated")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    Text(latestDataPoint.timestamp, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
```

### 3. Basic Notification System

#### NotificationManager Service

```swift
// NotificationManager.swift
import UserNotifications
import SwiftData

@MainActor
class NotificationManager: ObservableObject {
    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined
    
    init() {
        Task {
            await updateAuthorizationStatus()
        }
    }
    
    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await updateAuthorizationStatus()
            return granted
        } catch {
            print("Failed to request notification authorization: \(error)")
            return false
        }
    }
    
    private func updateAuthorizationStatus() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }
    
    func scheduleNotifications(for goal: TrackingGoal) async {
        guard authorizationStatus == .authorized,
              let schedule = goal.schedule,
              schedule.isActive else {
            return
        }
        
        // Cancel existing notifications
        cancelNotifications(withIdentifiers: goal.notificationIdentifiers)
        
        var newIdentifiers: [String] = []
        
        for time in schedule.times {
            for question in goal.questions where question.isActive {
                let identifier = "\(goal.id.uuidString)-\(question.id.uuidString)-\(time.hashValue)"
                
                let content = UNMutableNotificationContent()
                content.title = goal.title
                content.body = question.text
                content.sound = .default
                content.categoryIdentifier = "TRACKING_QUESTION"
                content.userInfo = [
                    "goalId": goal.id.uuidString,
                    "questionId": question.id.uuidString,
                    "responseType": question.responseType.rawValue
                ]
                
                // Add quick response actions based on question type
                content = addQuickActions(to: content, for: question)
                
                let trigger = createTrigger(for: time, frequency: schedule.frequency, timeZone: schedule.timeZoneObject)
                let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
                
                do {
                    try await UNUserNotificationCenter.current().add(request)
                    newIdentifiers.append(identifier)
                } catch {
                    print("Failed to schedule notification: \(error)")
                }
            }
        }
        
        // Update goal with new notification identifiers
        goal.notificationIdentifiers = newIdentifiers
    }
    
    private func addQuickActions(to content: UNMutableNotificationContent, for question: Question) -> UNMutableNotificationContent {
        var actions: [UNNotificationAction] = []
        
        switch question.responseType {
        case .boolean:
            actions = [
                UNNotificationAction(identifier: "YES_ACTION", title: "Yes", options: []),
                UNNotificationAction(identifier: "NO_ACTION", title: "No", options: [])
            ]
        case .scale:
            // For scale, provide a few quick options
            actions = [
                UNNotificationAction(identifier: "SCALE_1", title: "1", options: []),
                UNNotificationAction(identifier: "SCALE_5", title: "5", options: []),
                UNNotificationAction(identifier: "SCALE_10", title: "10", options: [])
            ]
        default:
            // For other types, just provide an "Open App" action
            actions = [
                UNNotificationAction(identifier: "OPEN_APP", title: "Update", options: [.foreground])
            ]
        }
        
        actions.append(UNNotificationAction(identifier: "SNOOZE_ACTION", title: "Remind Later", options: []))
        
        let category = UNNotificationCategory(
            identifier: "TRACKING_QUESTION",
            actions: actions,
            intentIdentifiers: [],
            options: []
        )
        
        UNUserNotificationCenter.current().setNotificationCategories([category])
        
        return content
    }
    
    private func createTrigger(for time: DateComponents, frequency: Frequency, timeZone: TimeZone) -> UNNotificationTrigger {
        var triggerComponents = DateComponents()
        triggerComponents.hour = time.hour
        triggerComponents.minute = time.minute
        triggerComponents.timeZone = timeZone
        
        switch frequency {
        case .daily:
            return UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
        case .weekly:
            triggerComponents.weekday = time.weekday ?? 1
            return UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
        case .monthly:
            triggerComponents.day = time.day ?? 1
            return UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
        case .once:
            triggerComponents.year = time.year
            triggerComponents.month = time.month
            triggerComponents.day = time.day
            return UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: false)
        case .custom:
            // For custom frequency, default to daily for now
            return UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
        }
    }
    
    func cancelNotifications(withIdentifiers identifiers: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }
    
    func handleNotificationResponse(_ response: UNNotificationResponse) async {
        let userInfo = response.notification.request.content.userInfo
        guard let goalIdString = userInfo["goalId"] as? String,
              let goalId = UUID(uuidString: goalIdString),
              let questionIdString = userInfo["questionId"] as? String,
              let questionId = UUID(uuidString: questionIdString) else {
            return
        }
        
        // Handle quick actions
        switch response.actionIdentifier {
        case "YES_ACTION":
            await saveQuickResponse(goalId: goalId, questionId: questionId, boolValue: true)
        case "NO_ACTION":
            await saveQuickResponse(goalId: goalId, questionId: questionId, boolValue: false)
        case "SCALE_1":
            await saveQuickResponse(goalId: goalId, questionId: questionId, numericValue: 1)
        case "SCALE_5":
            await saveQuickResponse(goalId: goalId, questionId: questionId, numericValue: 5)
        case "SCALE_10":
            await saveQuickResponse(goalId: goalId, questionId: questionId, numericValue: 10)
        case "SNOOZE_ACTION":
            await snoozeNotification(goalId: goalId, questionId: questionId)
        default:
            // Handle default tap - open app to specific goal
            break
        }
    }
    
    private func saveQuickResponse(goalId: UUID, questionId: UUID, boolValue: Bool? = nil, numericValue: Double? = nil) async {
        // This would need access to the model context
        // Implementation would save the data point directly
    }
    
    private func snoozeNotification(goalId: UUID, questionId: UUID) async {
        // Schedule a new notification 1 hour from now
        let identifier = "\(goalId.uuidString)-\(questionId.uuidString)-snooze"
        
        // Implementation would create a new notification request
        // with a 1-hour delay
    }
}
```

### 4. Goal Creation Flow

#### CreateGoalView with Form Validation and Two-Step Question Builder

```swift
// CreateGoalView.swift
import SwiftUI
import SwiftData

struct CreateGoalView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var title = ""
    @State private var description = ""
    @State private var selectedCategory: TrackingCategory = .health
    @State private var questions: [QuestionDraft] = []
    @State private var schedule = ScheduleDraft()
    
    @State private var currentStep: CreateGoalStep = .details
    @State private var isCreating = false
    @State private var errorMessage: String?
    
    private let notificationManager = NotificationManager()
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Progress indicator
                ProgressView(value: currentStep.progress)
                    .progressViewStyle(.linear)
                    .padding()
                
                // Step content
                ScrollView {
                    Group {
                        switch currentStep {
                        case .details:
                            goalDetailsStep
                        case .questions:
                            questionsStep
                        case .schedule:
                            scheduleStep
                        case .review:
                            reviewStep
                        }
                    }
                    .padding()
                }
                
                // Navigation buttons
                HStack {
                    if currentStep != .details {
                        Button("Back") {
                            currentStep = currentStep.previous()
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    Spacer()
                    
                    Button(currentStep == .review ? "Create Goal" : "Next") {
                        if currentStep == .review {
                            createGoal()
                        } else {
                            currentStep = currentStep.next()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canProceed)
                    .loading(isCreating)
                }
                .padding()
            }
            .navigationTitle("New Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            Text(errorMessage ?? "")
        }
    }
    
    private var goalDetailsStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Goal Details")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("What would you like to track?")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            VStack(alignment: .leading, spacing: 16) {
                LabeledContent("Title") {
                    TextField("e.g., Daily Water Intake", text: $title)
                        .textFieldStyle(.roundedBorder)
                }
                
                LabeledContent("Description") {
                    TextField("Optional description", text: $description, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                }
                
                LabeledContent("Category") {
                    Picker("Category", selection: $selectedCategory) {
                        ForEach(TrackingCategory.allCases, id: \.self) { category in
                            Label(category.displayName, systemImage: category.iconName)
                                .tag(category)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
    }
    
    private var questionsStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Questions")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("What questions should we ask you?")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            LazyVStack(spacing: 12) {
                ForEach(questions.indices, id: \.self) { index in
                    // Two-step builder: Step 1 question text, Step 2 input style + live preview
                    QuestionBuilderCard(question: $questions[index]) {
                        questions.remove(at: index)
                    }
                }
                Button("Add Question", systemImage: "plus") { questions.append(QuestionDraft()) }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    
    private var scheduleStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Schedule")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("When should we ask these questions?")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            ScheduleConfigView(schedule: $schedule)
        }
    }
    
    private var reviewStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Review")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("Review your tracking goal")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            VStack(alignment: .leading, spacing: 16) {
                LabeledContent("Title", value: title)
                LabeledContent("Category", value: selectedCategory.displayName)
                LabeledContent("Questions", value: "\(questions.count) questions")
                LabeledContent("Frequency", value: schedule.frequency.displayName)
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private var canProceed: Bool {
        switch currentStep {
        case .details:
            return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .questions:
            return !questions.isEmpty && questions.allSatisfy { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        case .schedule:
            return !schedule.times.isEmpty
        case .review:
            return true
        }
    }
    
    private func createGoal() {
        isCreating = true
        
        Task {
            do {
                // Create the goal
                let goal = TrackingGoal(
                    title: title,
                    description: description,
                    category: selectedCategory
                )
                
                // Create questions
                for questionDraft in questions {
                    let question = Question(
                        text: questionDraft.text,
                        responseType: questionDraft.responseType
                    )
                    question.goal = goal
                    goal.questions.append(question)
                }
                
                // Create schedule
                let goalSchedule = Schedule(
                    startDate: schedule.startDate,
                    frequency: schedule.frequency
                )
                goalSchedule.times = schedule.times
                goalSchedule.goal = goal
                goal.schedule = goalSchedule
                
                // Save to context
                modelContext.insert(goal)
                try modelContext.save()
                
                // Schedule notifications
                await notificationManager.scheduleNotifications(for: goal)
                
                await MainActor.run {
                    isCreating = false
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    isCreating = false
                    errorMessage = "Failed to create goal: \(error.localizedDescription)"
                }
            }
        }
    }
}

// Supporting types
enum CreateGoalStep: CaseIterable {
    case details, questions, schedule, review
    
    var progress: Double {
        switch self {
        case .details: return 0.25
        case .questions: return 0.5
        case .schedule: return 0.75
        case .review: return 1.0
        }
    }
    
    func next() -> CreateGoalStep {
        let allCases = CreateGoalStep.allCases
        guard let currentIndex = allCases.firstIndex(of: self),
              currentIndex < allCases.count - 1 else {
            return self
        }
        return allCases[currentIndex + 1]
    }
    
    func previous() -> CreateGoalStep {
        let allCases = CreateGoalStep.allCases
        guard let currentIndex = allCases.firstIndex(of: self),
              currentIndex > 0 else {
            return self
        }
        return allCases[currentIndex - 1]
    }
}

struct QuestionDraft {
    var text: String = ""
    var responseType: ResponseType = .numeric
    var options: [String] = []
    var minValue: Double? = nil
    var maxValue: Double? = nil
    var placeholder: String? = nil
}

struct ScheduleDraft {
    var startDate: Date = Date()
    var frequency: Frequency = .daily
    var times: [DateComponents] = []
    var endDate: Date?
}
```

## Deliverables

### Week 1: Foundation

- [x] Project setup with SwiftData and CloudKit
- [x] Core data models implementation
- [x] Basic navigation structure
- [x] Notification permissions and basic scheduling

### Week 2: Core Features

- [x] Goal creation flow (steps 1-3)
- [x] Home view with goal listing
- [x] Basic data entry interface
- [x] Local notification system
- [x] Two-step Question Builder with live input preview (question text, then input style with visualizer; long titles show fully without truncation)

### Week 3: Polish & Testing

- [x] Goal creation review step
- [x] Notification action handling (deep links + quick actions saving)
- [x] Error handling and validation (initial coverage)
- [x] Basic data persistence testing (initial tests pass in Simulator)
- [ ] Cross-device sync verification (pending physical device validation)

## Testing Strategy

### Unit Tests

- SwiftData model validation
- Notification scheduling logic
- Data validation rules
- Date/time calculations

### UI Tests

- Goal creation flow
- Notification permission flow
- Data entry workflows
- Navigation and state management

### Integration Tests

- CloudKit synchronization
- Notification delivery
- Cross-device functionality
- Background app refresh

## Success Criteria

- Users can create tracking goals with custom questions
- Notifications are delivered reliably at scheduled times
- Data persists across app launches and devices
- Basic UI is intuitive and performant
- Foundation supports Phase 2 enhancements

## Technical Debt & Considerations

- **Performance**: Large datasets may need pagination
- **Privacy**: Implement Privacy Manifests for notification tracking
- **Accessibility**: Ensure VoiceOver support for all UI elements
- **Localization**: Prepare string externalization for future localization
- **Testing**: Notification testing requires physical device testing
