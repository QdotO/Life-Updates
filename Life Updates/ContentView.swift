//
//  ContentView.swift
//  Life Updates
//
//  Created by Quincy Obeng on 9/11/25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: HomeViewModel
    @State private var showingCreateGoal = false
    @State private var showingSettings = false
    @State private var selectedGoalForEntry: TrackingGoal? = nil
    @State private var goalForDetails: TrackingGoal? = nil
    @State private var goalForTrends: TrackingGoal? = nil
    
    
    init() {
        let schema = Schema([TrackingGoal.self, Question.self, Schedule.self, DataPoint.self])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [modelConfiguration])
        self._viewModel = State(initialValue: HomeViewModel(modelContext: container.mainContext))
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                // Sky gradient background
                SkyGradientBackground()
                
                VStack(spacing: 0) {
                    // Header with new design
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text("Life Updates")
                                        .font(.largeTitle)
                                        .fontWeight(.bold)
                                        .foregroundColor(.slate)
                                    
                                    // Subtle sun glyph
                                    Image(systemName: "sun.max.fill")
                                        .font(.title3)
                                        .foregroundColor(.sun)
                                }
                                
                                Text("Today")
                                    .font(.title2)
                                    .fontWeight(.medium)
                                    .foregroundColor(.slate.opacity(0.7))
                            }
                            
                            Spacer()
                            
                            HStack(spacing: 12) {
                                Button {
                                    showingSettings = true
                                } label: {
                                    Image(systemName: "gearshape")
                                        .font(.title3)
                                        .foregroundColor(.slate)
                                }
#if targetEnvironment(macCatalyst)
                                // On macOS (Catalyst), show Settings as a popover so clicking away dismisses it
                                .popover(isPresented: $showingSettings, arrowEdge: .top) {
                                    SettingsView()
                                        .frame(minWidth: 420, minHeight: 520)
                                }
#endif
                                
                                Button {
                                    showingCreateGoal = true
                                } label: {
                                    Image(systemName: "plus")
                                        .fontWeight(.medium)
                                }
                                .buttonStyle(FloatingActionButtonStyle())
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top)
                
                    // Content area
                    if viewModel.isLoading {
                        VStack {
                            ProgressView("Loading goals...")
                                .foregroundColor(.slate)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if viewModel.goals.isEmpty {
                        VStack(spacing: 16) {
                            Image(systemName: "target")
                                .font(.system(size: 48))
                                .foregroundColor(.slate.opacity(0.6))
                            
                            VStack(spacing: 8) {
                                Text("No Goals Yet")
                                    .font(.title2)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.slate)
                                
                                Text("Create your first tracking goal to start building better habits.")
                                    .font(.body)
                                    .foregroundColor(.slate.opacity(0.7))
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 32)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 16) {
                                ForEach(viewModel.goals) { goal in
                                    HabitCardView(
                                        goal: goal,
                                        onTitleTapped: {
                                            goalForDetails = goal
                                        },
                                        onCardTapped: {
                                            selectedGoalForEntry = goal
                                        }
                                    )
                                        .contextMenu {
                                            Button {
                                                goalForDetails = goal
                                            } label: {
                                                Label("Details", systemImage: "info.circle")
                                            }
                                            Button {
                                                goalForTrends = goal
                                            } label: {
                                                Label("Trends", systemImage: "chart.xyaxis.line")
                                            }
                                            Button {
                                                viewModel.toggleGoalActive(goal)
                                            } label: {
                                                Label(goal.isActive ? "Pause" : "Resume", systemImage: goal.isActive ? "pause" : "play")
                                            }
                                            Button(role: .destructive) {
                                                viewModel.deleteGoal(goal)
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }
                                        }
                                }
                            }
                            .padding(.horizontal)
                            .padding(.bottom, 100) // Space for potential FAB
                        }
                    }
                }
            }
            .sheet(isPresented: $showingCreateGoal) {
                CreateGoalView {
                    // Reload after creation
                    viewModel.loadGoals()
                }
            }
            .sheet(isPresented: Binding(get: { selectedGoalForEntry != nil }, set: { if !$0 {
                selectedGoalForEntry = nil
                // Reload goals to refresh last-entry and counts
                viewModel.loadGoals()
            } })) {
                if let goal = selectedGoalForEntry {
                    DataEntryView(goal: goal)
                }
            }
#if !targetEnvironment(macCatalyst)
            // On iOS, present Settings as a sheet
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
#endif
            // Details presentation differs by platform: popover on Mac (click-away dismiss), sheet on iOS
#if targetEnvironment(macCatalyst)
            .popover(isPresented: Binding(get: { goalForDetails != nil }, set: { if !$0 { goalForDetails = nil } }), arrowEdge: .top) {
                if let goal = goalForDetails {
                    GoalDetailView(goal: goal)
                        .frame(minWidth: 460, minHeight: 520)
                        .padding()
                }
            }
#else
            .sheet(isPresented: Binding(get: { goalForDetails != nil }, set: { if !$0 { goalForDetails = nil } })) {
                if let goal = goalForDetails {
                    GoalDetailView(goal: goal)
                }
            }
#endif
            .sheet(isPresented: Binding(get: { goalForTrends != nil }, set: { if !$0 { goalForTrends = nil } })) {
                if let goal = goalForTrends {
                    TrendsView(goal: goal)
                }
            }
            .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
                Button("OK") {
                    viewModel.errorMessage = nil
                }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .onAppear {
                viewModel = HomeViewModel(modelContext: modelContext)
            }
            .onReceive(NotificationCenter.default.publisher(for: .didSelectGoalFromNotification)) { notif in
                guard let userInfo = notif.userInfo, let goalId = userInfo["goalId"] as? UUID else { return }
                if let goal = viewModel.goals.first(where: { $0.id == goalId }) {
                    selectedGoalForEntry = goal
                }
            }
        }
    }
}

struct HabitCardView: View {
    let goal: TrackingGoal
    var onTitleTapped: (() -> Void)? = nil
    var onCardTapped: (() -> Void)? = nil
    
    // Calculate goal status based on recent activity
    private var goalStatus: StatusDotView.Status {
        let now = Date()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        
        // Check if there's an entry today
        let todaysEntries = goal.dataPoints.filter { dataPoint in
            calendar.isDate(dataPoint.timestamp, inSameDayAs: today)
        }
        
        if !todaysEntries.isEmpty {
            return .done
        } else if goal.isActive {
            return .pending
        } else {
            return .missed
        }
    }
    
    // Calculate progress text based on today's activity
    private var progressText: String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        let todaysEntries = goal.dataPoints.filter { dataPoint in
            calendar.isDate(dataPoint.timestamp, inSameDayAs: today)
        }
        
        if todaysEntries.isEmpty {
            return "No entries today"
        } else {
            return "\(todaysEntries.count) entries today"
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Top row: Title + Progress Ring
            HStack(alignment: .center) {
                Group {
                    if let onTitleTapped {
                        Button(action: onTitleTapped) {
                            Text(goal.title)
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(.slate)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text(goal.title)
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(.slate)
                    }
                }
                
                Spacer()
                
                HStack(spacing: 12) {
                    ProgressRingView(progress: goal.completionRate)
                    
                    StatusDotView(status: goalStatus)
                }
            }
            
            // Subline with progress text
            Text(progressText)
                .font(.subheadline)
                .foregroundColor(.slate.opacity(0.6))
            
            // Description if available
            if !goal.goalDescription.isEmpty {
                Text(goal.goalDescription)
                    .font(.caption)
                    .foregroundColor(.slate.opacity(0.5))
                    .lineLimit(2)
            }
            
            // Footer with Check In button
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 16) {
                        Label("\(goal.questions.count)", systemImage: "questionmark.circle")
                            .font(.caption2)
                            .foregroundColor(.slate.opacity(0.5))
                        
                        Label(goal.schedule?.frequency.rawValue.capitalized ?? "Daily", systemImage: "clock")
                            .font(.caption2)
                            .foregroundColor(.slate.opacity(0.5))
                    }
                    
                    if let lastDataPoint = goal.dataPoints.sorted(by: { $0.timestamp > $1.timestamp }).first {
                        Text("Last: \(lastDataPoint.timestamp.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption2)
                            .foregroundColor(.slate.opacity(0.4))
                    }
                }
                
                Spacer()
                
                // Check in button - visual only, tap handled by card
                HStack {
                    Text("Check in")
                        .foregroundColor(.cloud)
                        .font(.system(size: 16, weight: .medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.scarf)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(20)
        .habitCardStyle {
            onCardTapped?()
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [TrackingGoal.self, Question.self, Schedule.self, DataPoint.self], inMemory: true)
}
