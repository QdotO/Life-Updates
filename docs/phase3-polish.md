# Phase 3: Platform Integration & Polish (Weeks 7-8)

## Overview

This phase focuses on deep platform integration with App Intents, Shortcuts, Widgets, and platform-specific optimizations for iOS and macOS. The goal is to create a truly native experience that leverages each platform's unique capabilities.

## App Intents & Shortcuts Integration

### Core App Intents Implementation

```swift
// TrackingIntents.swift
import AppIntents
import SwiftData

// Primary tracking intent for Siri and Shortcuts
struct LogTrackingDataIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Tracking Data"
    static let description = IntentDescription("Log data for your tracking goals")
    static let openAppWhenRun: Bool = false
    
    @Parameter(title: "Goal", description: "The tracking goal to update")
    var goal: TrackingGoalEntity
    
    @Parameter(title: "Value", description: "The value to log")
    var value: Double
    
    @Parameter(title: "Question", description: "The specific question to answer", optionsProvider: QuestionOptionsProvider())
    var question: QuestionEntity?
    
    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$value) for \(\.$goal)")
    }
    
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // Access SwiftData context
        let context = ModelContext(DataManager.shared.container)
        
        // Find the actual goal
        guard let actualGoal = try? context.fetch(
            FetchDescriptor<TrackingGoal>(
                predicate: #Predicate { $0.id.uuidString == goal.id }
            )
        ).first else {
            throw TrackingError.goalNotFound
        }
        
        // Find the question
        let targetQuestion = question?.id.flatMap { questionId in
            actualGoal.questions.first { $0.id.uuidString == questionId }
        } ?? actualGoal.questions.first
        
        guard let targetQuestion = targetQuestion else {
            throw TrackingError.questionNotFound
        }
        
        // Create data point
        let dataPoint = DataPoint(
            questionId: targetQuestion.id,
            goal: actualGoal,
            timestamp: Date()
        )
        dataPoint.numericValue = value
        
        actualGoal.dataPoints.append(dataPoint)
        actualGoal.updatedAt = Date()
        
        // Save to context
        context.insert(dataPoint)
        try context.save()
        
        // Update Live Activity if active
        await LiveActivityManager().updateLiveActivity(for: actualGoal, with: value)
        
        // Return confirmation
        return .result(dialog: IntentDialog("Logged \(Int(value)) for \(actualGoal.title)"))
    }
}

// Entity definitions for App Intents
struct TrackingGoalEntity: AppEntity {
    let id: String
    let title: String
    let category: String
    
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Tracking Goal")
    static let defaultQuery = TrackingGoalQuery()
    
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(category)",
            image: .init(systemName: TrackingCategory(rawValue: category)?.iconName ?? "target")
        )
    }
}

struct QuestionEntity: AppEntity {
    let id: String
    let text: String
    let responseType: String
    
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Question")
    static let defaultQuery = QuestionQuery()
    
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(text)")
    }
}

// Query providers
struct TrackingGoalQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TrackingGoalEntity] {
        let context = ModelContext(DataManager.shared.container)
        let goals = try context.fetch(FetchDescriptor<TrackingGoal>())
        
        return goals
            .filter { identifiers.contains($0.id.uuidString) }
            .map { TrackingGoalEntity(id: $0.id.uuidString, title: $0.title, category: $0.category.rawValue) }
    }
    
    func suggestedEntities() async throws -> [TrackingGoalEntity] {
        let context = ModelContext(DataManager.shared.container)
        let goals = try context.fetch(
            FetchDescriptor<TrackingGoal>(
                predicate: #Predicate { $0.isActive },
                sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
            )
        )
        
        return goals.prefix(5).map { 
            TrackingGoalEntity(id: $0.id.uuidString, title: $0.title, category: $0.category.rawValue) 
        }
    }
}

struct QuestionOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [QuestionEntity] {
        let context = ModelContext(DataManager.shared.container)
        let goals = try context.fetch(FetchDescriptor<TrackingGoal>(predicate: #Predicate { $0.isActive }))
        
        return goals.flatMap { goal in
            goal.questions.filter { $0.isActive }.map { question in
                QuestionEntity(
                    id: question.id.uuidString,
                    text: question.text,
                    responseType: question.responseType.rawValue
                )
            }
        }
    }
}

// Quick tracking intent for fast data entry
struct QuickTrackIntent: AppIntent {
    static let title: LocalizedStringResource = "Quick Track"
    static let description = IntentDescription("Quickly log data for your most recent goal")
    static let openAppWhenRun: Bool = false
    
    @Parameter(title: "Value")
    var value: Double
    
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = ModelContext(DataManager.shared.container)
        
        // Get most recently updated goal
        guard let recentGoal = try context.fetch(
            FetchDescriptor<TrackingGoal>(
                predicate: #Predicate { $0.isActive },
                sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
            )
        ).first else {
            throw TrackingError.noActiveGoals
        }
        
        // Log to first question
        guard let firstQuestion = recentGoal.questions.first(where: { $0.isActive }) else {
            throw TrackingError.questionNotFound
        }
        
        let dataPoint = DataPoint(questionId: firstQuestion.id, goal: recentGoal)
        dataPoint.numericValue = value
        
        recentGoal.dataPoints.append(dataPoint)
        recentGoal.updatedAt = Date()
        
        context.insert(dataPoint)
        try context.save()
        
        return .result(dialog: IntentDialog("Quick logged \(Int(value)) for \(recentGoal.title)"))
    }
}

// View progress intent
struct ViewProgressIntent: AppIntent {
    static let title: LocalizedStringResource = "View Progress"
    static let description = IntentDescription("View progress for a tracking goal")
    static let openAppWhenRun: Bool = true
    
    @Parameter(title: "Goal")
    var goal: TrackingGoalEntity
    
    func perform() async throws -> some IntentResult {
        // This would open the app to the specific goal's progress view
        return .result()
    }
}

enum TrackingError: Error, LocalizedError {
    case goalNotFound
    case questionNotFound
    case noActiveGoals
    case invalidValue
    
    var errorDescription: String? {
        switch self {
        case .goalNotFound:
            return "Could not find the specified goal"
        case .questionNotFound:
            return "Could not find a question for this goal"
        case .noActiveGoals:
            return "No active tracking goals found"
        case .invalidValue:
            return "Invalid value provided"
        }
    }
}
```

### Shortcuts Automation Examples

```swift
// SuggestedShortcuts.swift
import AppIntents

struct ShortcutsProvider {
    static func provideSuggestedShortcuts() -> [AppShortcut] {
        return [
            AppShortcut(
                intent: QuickTrackIntent(),
                phrases: [
                    "Log \(.applicationName)",
                    "Track with \(.applicationName)",
                    "Quick track",
                    "Log my progress"
                ],
                shortTitle: "Quick Track",
                systemImageName: "plus.circle.fill"
            ),
            
            AppShortcut(
                intent: LogTrackingDataIntent(),
                phrases: [
                    "Log \(\.$value) for \(\.$goal) in \(.applicationName)",
                    "Track \(\.$value) \(\.$goal)",
                    "Update \(\.$goal) with \(\.$value)"
                ],
                shortTitle: "Log Data",
                systemImageName: "target"
            ),
            
            AppShortcut(
                intent: ViewProgressIntent(),
                phrases: [
                    "Show my progress in \(.applicationName)",
                    "View \(\.$goal) progress",
                    "How am I doing with \(\.$goal)"
                ],
                shortTitle: "View Progress",
                systemImageName: "chart.line.uptrend.xyaxis"
            )
        ]
    }
}
```

## Interactive Widgets

### Home Screen Widget

```swift
// TrackingWidget.swift
import WidgetKit
import SwiftUI
import SwiftData

struct TrackingWidget: Widget {
    let kind: String = "TrackingWidget"
    
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: TrackingWidgetConfigurationIntent.self, provider: Provider()) { entry in
            TrackingWidgetEntryView(entry: entry)
                .modelContainer(DataManager.shared.container)
        }
        .configurationDisplayName("Tracking Progress")
        .description("View and update your tracking goals")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TrackingEntry {
        TrackingEntry(
            date: Date(),
            goal: TrackingGoalEntity(id: "preview", title: "Water Intake", category: "health"),
            currentValue: 6,
            targetValue: 8,
            lastUpdated: Date(),
            configuration: TrackingWidgetConfigurationIntent()
        )
    }
    
    func snapshot(for configuration: TrackingWidgetConfigurationIntent, in context: Context) async -> TrackingEntry {
        return await createEntry(for: configuration)
    }
    
    func timeline(for configuration: TrackingWidgetConfigurationIntent, in context: Context) async -> Timeline<TrackingEntry> {
        let entry = await createEntry(for: configuration)
        
        // Update every 15 minutes
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date()
        return Timeline(entries: [entry], policy: .after(nextUpdate))
    }
    
    private func createEntry(for configuration: TrackingWidgetConfigurationIntent) async -> TrackingEntry {
        let context = ModelContext(DataManager.shared.container)
        
        // Get the configured goal or most recent goal
        let goalId = configuration.goal?.id ?? ""
        let goals = try? context.fetch(FetchDescriptor<TrackingGoal>(predicate: #Predicate { $0.isActive }))
        
        let goal = goals?.first { $0.id.uuidString == goalId } ?? goals?.first
        
        guard let goal = goal else {
            return TrackingEntry(
                date: Date(),
                goal: TrackingGoalEntity(id: "", title: "No Goals", category: ""),
                currentValue: 0,
                targetValue: 1,
                lastUpdated: Date(),
                configuration: configuration
            )
        }
        
        let currentValue = goal.latestDataPoint?.numericValue ?? 0
        let targetValue = goal.questions.first?.maxValue ?? 100
        
        return TrackingEntry(
            date: Date(),
            goal: TrackingGoalEntity(id: goal.id.uuidString, title: goal.title, category: goal.category.rawValue),
            currentValue: currentValue,
            targetValue: targetValue,
            lastUpdated: goal.latestDataPoint?.timestamp ?? goal.createdAt,
            configuration: configuration
        )
    }
}

struct TrackingEntry: TimelineEntry {
    let date: Date
    let goal: TrackingGoalEntity
    let currentValue: Double
    let targetValue: Double
    let lastUpdated: Date
    let configuration: TrackingWidgetConfigurationIntent
    
    var progress: Double {
        guard targetValue > 0 else { return 0 }
        return min(currentValue / targetValue, 1.0)
    }
}

struct TrackingWidgetEntryView: View {
    var entry: Provider.Entry
    
    var body: some View {
        switch entry.configuration.widgetFamily {
        case .systemSmall:
            SmallWidgetView(entry: entry)
        case .systemMedium:
            MediumWidgetView(entry: entry)
        case .systemLarge:
            LargeWidgetView(entry: entry)
        default:
            SmallWidgetView(entry: entry)
        }
    }
}

struct SmallWidgetView: View {
    let entry: TrackingEntry
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: TrackingCategory(rawValue: entry.goal.category)?.iconName ?? "target")
                    .foregroundColor(.blue)
                Spacer()
                Text("\(Int(entry.progress * 100))%")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.goal.title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                
                ProgressView(value: entry.progress)
                    .progressViewStyle(.linear)
                    .tint(.blue)
                
                Text("\(Int(entry.currentValue))/\(Int(entry.targetValue))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

struct MediumWidgetView: View {
    let entry: TrackingEntry
    
    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: TrackingCategory(rawValue: entry.goal.category)?.iconName ?? "target")
                        .foregroundColor(.blue)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.goal.title)
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Text("Last updated \(entry.lastUpdated, format: .relative(presentation: .named))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                
                ProgressView(value: entry.progress)
                    .progressViewStyle(.linear)
                    .tint(.blue)
                    .scaleEffect(y: 2)
                
                HStack {
                    Text("\(Int(entry.currentValue))/\(Int(entry.targetValue))")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Spacer()
                    
                    Text("\(Int(entry.progress * 100))%")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.blue)
                }
            }
            
            // Quick action buttons
            VStack(spacing: 8) {
                Button(intent: LogTrackingDataIntent()) {
                    Image(systemName: "plus")
                        .font(.title2)
                        .foregroundColor(.white)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(.blue))
                }
                .buttonStyle(.plain)
                
                Button(intent: ViewProgressIntent()) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.title3)
                        .foregroundColor(.blue)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(.blue.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

struct LargeWidgetView: View {
    let entry: TrackingEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                Image(systemName: TrackingCategory(rawValue: entry.goal.category)?.iconName ?? "target")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.goal.title)
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text(entry.goal.category.capitalized)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.blue.opacity(0.1)))
                }
                
                Spacer()
                
                Text("\(Int(entry.progress * 100))%")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.blue)
            }
            
            // Progress visualization
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Progress")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Spacer()
                    
                    Text("\(Int(entry.currentValue))/\(Int(entry.targetValue))")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                ProgressView(value: entry.progress)
                    .progressViewStyle(.linear)
                    .tint(.blue)
                    .scaleEffect(y: 3)
            }
            
            // Mini chart placeholder
            RoundedRectangle(cornerRadius: 8)
                .fill(.blue.opacity(0.1))
                .frame(height: 60)
                .overlay(
                    Text("View detailed chart in app")
                        .font(.caption)
                        .foregroundColor(.secondary)
                )
            
            // Action buttons
            HStack(spacing: 12) {
                Button(intent: LogTrackingDataIntent()) {
                    Label("Log Data", systemImage: "plus")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(.blue))
                }
                .buttonStyle(.plain)
                
                Button(intent: ViewProgressIntent()) {
                    Label("View Details", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(.blue.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

// Widget configuration intent
struct TrackingWidgetConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Choose Goal"
    static var description = IntentDescription("Select which goal to display in the widget")
    
    @Parameter(title: "Goal", description: "The tracking goal to display")
    var goal: TrackingGoalEntity?
    
    @Parameter(title: "Widget Size", description: "Widget family size")
    var widgetFamily: WidgetFamily
    
    init() {
        self.goal = nil
        self.widgetFamily = .systemMedium
    }
}
```

## macOS-Specific Features

### Menu Bar App

```swift
// MenuBarManager.swift (macOS)
import AppKit
import SwiftUI
import SwiftData

class MenuBarManager: ObservableObject {
    private var statusBarItem: NSStatusItem?
    private var popover: NSPopover?
    
    func setupMenuBar() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusBarItem?.button {
            button.image = NSImage(systemSymbolName: "target", accessibilityDescription: "Life Updates")
            button.action = #selector(togglePopover)
            button.target = self
        }
        
        setupPopover()
    }
    
    private func setupPopover() {
        popover = NSPopover()
        popover?.contentSize = NSSize(width: 320, height: 480)
        popover?.behavior = .transient
        popover?.contentViewController = NSHostingController(
            rootView: MenuBarContentView()
                .modelContainer(DataManager.shared.container)
        )
    }
    
    @objc private func togglePopover() {
        guard let popover = popover,
              let button = statusBarItem?.button else { return }
        
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}

struct MenuBarContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<TrackingGoal> { $0.isActive }, sort: \TrackingGoal.updatedAt, order: .reverse) 
    private var goals: [TrackingGoal]
    
    @State private var selectedGoal: TrackingGoal?
    @State private var quickValue: String = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Life Updates")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button("Open App") {
                    NSApplication.shared.activate(ignoringOtherApps: true)
                    // Open main window
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }
            .padding()
            .background(Color(.controlBackgroundColor))
            
            Divider()
            
            // Quick goals list
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(goals.prefix(5)) { goal in
                        MenuBarGoalRow(goal: goal)
                    }
                    
                    if goals.isEmpty {
                        ContentUnavailableView {
                            Label("No Active Goals", systemImage: "target")
                        } description: {
                            Text("Create your first goal in the main app")
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .padding(.horizontal)
            }
            
            Divider()
            
            // Quick entry
            VStack(alignment: .leading, spacing: 8) {
                Text("Quick Entry")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                HStack {
                    Picker("Goal", selection: $selectedGoal) {
                        Text("Select Goal").tag(nil as TrackingGoal?)
                        ForEach(goals) { goal in
                            Text(goal.title).tag(goal as TrackingGoal?)
                        }
                    }
                    .frame(maxWidth: 150)
                    
                    TextField("Value", text: $quickValue)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                    
                    Button("Log") {
                        logQuickValue()
                    }
                    .disabled(selectedGoal == nil || quickValue.isEmpty)
                }
            }
            .padding()
            .background(Color(.controlBackgroundColor))
        }
        .frame(width: 320, height: 480)
    }
    
    private func logQuickValue() {
        guard let goal = selectedGoal,
              let value = Double(quickValue),
              let question = goal.questions.first else { return }
        
        let dataPoint = DataPoint(questionId: question.id, goal: goal)
        dataPoint.numericValue = value
        
        goal.dataPoints.append(dataPoint)
        goal.updatedAt = Date()
        
        modelContext.insert(dataPoint)
        try? modelContext.save()
        
        quickValue = ""
        selectedGoal = nil
    }
}

struct MenuBarGoalRow: View {
    let goal: TrackingGoal
    
    var body: some View {
        HStack {
            Image(systemName: goal.category.iconName)
                .foregroundColor(goal.category.color)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(goal.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                if let latestValue = goal.latestDataPoint?.numericValue {
                    Text("Latest: \(Int(latestValue))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            Text("\(Int(goal.completionRate * 100))%")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(goal.category.color)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            // Quick increment action
            incrementGoal()
        }
    }
    
    private func incrementGoal() {
        guard let question = goal.questions.first else { return }
        
        let dataPoint = DataPoint(questionId: question.id, goal: goal)
        dataPoint.numericValue = 1 // Quick increment by 1
        
        goal.dataPoints.append(dataPoint)
        goal.updatedAt = Date()
        
        // This would need access to model context
        // Implementation would save the data point
    }
}
```

### Desktop Widgets (macOS)

```swift
// DesktopWidget.swift (macOS)
import WidgetKit
import SwiftUI

struct DesktopTrackingWidget: Widget {
    let kind: String = "DesktopTrackingWidget"
    
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: TrackingWidgetConfigurationIntent.self, provider: Provider()) { entry in
            DesktopWidgetView(entry: entry)
                .modelContainer(DataManager.shared.container)
        }
        .configurationDisplayName("Desktop Progress")
        .description("Always-visible progress tracking on your desktop")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct DesktopWidgetView: View {
    let entry: TrackingEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with icon and title
            HStack {
                Image(systemName: TrackingCategory(rawValue: entry.goal.category)?.iconName ?? "target")
                    .font(.title2)
                    .foregroundColor(.accentColor)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.goal.title)
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("Updated \(entry.lastUpdated, format: .relative(presentation: .named))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Large progress indicator
                ZStack {
                    Circle()
                        .stroke(.tertiary, lineWidth: 4)
                    
                    Circle()
                        .trim(from: 0, to: entry.progress)
                        .stroke(.accentColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    
                    Text("\(Int(entry.progress * 100))%")
                        .font(.caption)
                        .fontWeight(.bold)
                }
                .frame(width: 40, height: 40)
            }
            
            // Current value display
            HStack {
                Text("\(Int(entry.currentValue))")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.accentColor)
                
                Text("/ \(Int(entry.targetValue))")
                    .font(.title3)
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            
            // Quick action buttons
            HStack(spacing: 8) {
                Button(intent: QuickTrackIntent()) {
                    Image(systemName: "plus")
                        .font(.subheadline)
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(.accentColor))
                }
                .buttonStyle(.plain)
                
                Button(intent: ViewProgressIntent()) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.subheadline)
                        .foregroundColor(.accentColor)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(.accentColor.opacity(0.1)))
                }
                .buttonStyle(.plain)
                
                Spacer()
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
```

## Control Center Integration (iOS)

```swift
// ControlCenterWidget.swift
import WidgetKit
import SwiftUI

struct ControlCenterWidget: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(
            kind: "com.lifeupdate.control-center",
            intent: QuickTrackControlIntent.self
        ) { value in
            ControlWidgetToggle(
                "Quick Track",
                isOn: value.isActive,
                action: QuickTrackControlIntent()
            ) { isOn in
                Label {
                    Text(value.goalTitle ?? "Track Goal")
                } icon: {
                    Image(systemName: "target")
                }
            }
        }
        .displayName("Quick Track")
        .description("Quickly log tracking data")
    }
}

struct QuickTrackControlIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Quick Track Control"
    
    @Parameter(title: "Goal")
    var goal: TrackingGoalEntity?
    
    @Parameter(title: "Is Active")
    var isActive: Bool
    
    @Parameter(title: "Goal Title")
    var goalTitle: String?
    
    func perform() async throws -> some IntentResult {
        // Toggle tracking state or log a quick value
        if isActive {
            // Log a default value (e.g., 1) for the selected goal
            let logIntent = QuickTrackIntent()
            logIntent.value = 1
            try await logIntent.perform()
        }
        
        return .result()
    }
}
```

## Platform Optimization

### Performance Optimizations

```swift
// PerformanceManager.swift
import SwiftUI
import SwiftData

class PerformanceManager: ObservableObject {
    static let shared = PerformanceManager()
    
    // Lazy loading for large datasets
    func createPaginatedQuery<T: PersistentModel>(
        for type: T.Type,
        pageSize: Int = 50,
        sortBy: [SortDescriptor<T>] = []
    ) -> FetchDescriptor<T> {
        return FetchDescriptor<T>(
            sortBy: sortBy,
            fetchLimit: pageSize
        )
    }
    
    // Image caching for chart rendering
    private var chartImageCache: [String: NSImage] = [:]
    
    func cachedChartImage(for goalId: String, timeframe: TimeFrame) -> NSImage? {
        let key = "\(goalId)-\(timeframe.rawValue)"
        return chartImageCache[key]
    }
    
    func cacheChartImage(_ image: NSImage, for goalId: String, timeframe: TimeFrame) {
        let key = "\(goalId)-\(timeframe.rawValue)"
        chartImageCache[key] = image
        
        // Limit cache size
        if chartImageCache.count > 20 {
            let oldestKey = chartImageCache.keys.first
            chartImageCache.removeValue(forKey: oldestKey!)
        }
    }
    
    // Memory management for notifications
    func cleanupNotificationMemory() {
        // Remove old notification data
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [])
        
        // Clear expired Live Activities
        if #available(iOS 16.1, *) {
            Task {
                let activities = Activity<TrackingActivityAttributes>.activities
                for activity in activities {
                    if activity.activityState == .ended {
                        await activity.end(dismissalPolicy: .immediate)
                    }
                }
            }
        }
    }
}

// Efficient data loading view modifier
struct EfficientDataLoading: ViewModifier {
    let isVisible: Bool
    
    func body(content: Content) -> some View {
        content
            .onAppear {
                if isVisible {
                    // Load data when view becomes visible
                }
            }
            .onDisappear {
                // Clean up when view disappears
            }
    }
}

extension View {
    func efficientDataLoading(isVisible: Bool = true) -> some View {
        modifier(EfficientDataLoading(isVisible: isVisible))
    }
}
```

### Privacy & Security

```swift
// PrivacyManager.swift
import LocalAuthentication

class PrivacyManager: ObservableObject {
    @Published var requiresAuthentication = false
    @Published var isAuthenticated = false
    
    func requestBiometricAuthentication() async -> Bool {
        let context = LAContext()
        var error: NSError?
        
        // Check if biometric authentication is available
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        
        do {
            let result = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Authenticate to view your tracking data"
            )
            
            await MainActor.run {
                isAuthenticated = result
            }
            
            return result
        } catch {
            return false
        }
    }
    
    func enableDataEncryption() {
        // Implement data encryption for sensitive tracking data
        // This would work with SwiftData to encrypt certain fields
    }
    
    func generatePrivacyReport() -> PrivacyReport {
        // Generate a privacy report showing what data is collected
        return PrivacyReport(
            dataTypesCollected: [
                "Tracking responses",
                "Notification preferences", 
                "Usage patterns"
            ],
            dataSharing: "No data is shared with third parties",
            dataRetention: "Data is stored locally on device",
            userControls: [
                "Delete all data",
                "Export data",
                "Pause tracking"
            ]
        )
    }
}

struct PrivacyReport {
    let dataTypesCollected: [String]
    let dataSharing: String
    let dataRetention: String
    let userControls: [String]
}
```

## Deliverables

### Week 7: App Intents & Platform Integration

- [ ] **App Intents Implementation**
  - [ ] Core tracking intents (Log Data, Quick Track, View Progress)
  - [ ] Entity definitions and query providers
  - [ ] Shortcuts suggestions and automation
  - [ ] Siri voice command support

- [ ] **Widget Development**
  - [ ] Home screen widgets (Small, Medium, Large)
  - [ ] Interactive widget buttons
  - [ ] Configuration intents
  - [ ] Timeline providers

- [ ] **macOS Features**
  - [ ] Menu bar app implementation
  - [ ] Desktop widgets
  - [ ] macOS-specific UI adaptations
  - [ ] Keyboard shortcuts

### Week 8: Polish & Optimization

- [ ] **Control Center Integration**
  - [ ] Quick track control widget
  - [ ] Toggle-based interactions
  - [ ] Status indicators

- [ ] **Performance Optimization**
  - [ ] Lazy loading implementation
  - [ ] Memory management
  - [ ] Cache optimization
  - [ ] Battery usage optimization

- [ ] **Privacy & Security**
  - [ ] Biometric authentication
  - [ ] Data encryption
  - [ ] Privacy dashboard
  - [ ] User data controls

- [ ] **Final Polish**
  - [ ] Accessibility improvements
  - [ ] Localization preparation
  - [ ] Advanced settings
  - [ ] User onboarding

## Success Criteria

- Voice commands work reliably with Siri
- Widgets provide useful quick actions
- macOS app feels native to the platform
- Performance remains smooth with large datasets
- Privacy features provide user confidence
- All platform-specific features are properly integrated
- User experience is consistent across devices

## Technical Considerations

### Cross-Platform Consistency
- Shared business logic between iOS and macOS
- Platform-specific UI adaptations
- Consistent data synchronization
- Unified notification handling

### Accessibility
- VoiceOver support for all interactive elements
- Dynamic Type support for text scaling
- High contrast mode compatibility
- Keyboard navigation for macOS

### Future-Proofing
- Modular architecture for easy feature additions
- API design that supports future platform features
- Scalable data model for new question types
- Extensible notification system

This comprehensive Phase 3 implementation ensures the app feels truly native on both iOS and macOS while providing powerful automation and integration capabilities that leverage the full potential of Apple's platforms.