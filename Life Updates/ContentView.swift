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
            VStack(spacing: 0) {
                // Header
                HStack {
                    Text("Life Updates")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Spacer()
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.title3)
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
                            .font(.title2)
                            .padding(12)
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .clipShape(Circle())
                    }
                }
                .padding()
                
                // Content
                if viewModel.isLoading {
                    ProgressView("Loading goals...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.goals.isEmpty {
                    ContentUnavailableView(
                        "No Goals Yet",
                        systemImage: "target",
                        description: Text("Create your first tracking goal to start building better habits.")
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(viewModel.goals) { goal in
                            GoalCardView(goal: goal, onTitleTapped: {
                                goalForDetails = goal
                            })
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    // Tapping the card opens the log form
                                    selectedGoalForEntry = goal
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        viewModel.deleteGoal(goal)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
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
                                }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        viewModel.toggleGoalActive(goal)
                                    } label: {
                                        Label(goal.isActive ? "Pause" : "Resume", systemImage: goal.isActive ? "pause" : "play")
                                    }
                                    .tint(goal.isActive ? .orange : .green)
                                }
                                // Inline history and per-card Log button removed to keep Home concise
                        }
                    }
                    .listStyle(.plain)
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

struct GoalCardView: View {
    let goal: TrackingGoal
    var onTitleTapped: (() -> Void)? = nil
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Group {
                    if let onTitleTapped {
                        Button(action: onTitleTapped) {
                            Text(goal.title)
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text(goal.title)
                            .font(.title2)
                            .fontWeight(.semibold)
                    }
                }
                Spacer()
                Circle()
                    .fill(goal.isActive ? Color.green : Color.gray)
                    .frame(width: 8, height: 8)
            }

            // Category de-emphasized: removed from header to feature the title
            
            /* Group {
                if let onTitleTapped {
                    Button(action: onTitleTapped) {
                        Text(goal.title)
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(goal.title)
                        .font(.title2)
                        .fontWeight(.semibold)
                }
            } */
            
            if !goal.goalDescription.isEmpty {
                Text(goal.goalDescription)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            
            HStack {
                Label("\(goal.questions.count) questions", systemImage: "questionmark.circle")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Label(goal.schedule?.frequency.rawValue.capitalized ?? "Daily", systemImage: "clock")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            if let lastDataPoint = goal.dataPoints.sorted(by: { $0.timestamp > $1.timestamp }).first {
                HStack {
                    Text("Last updated: \(lastDataPoint.timestamp.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text("\(goal.dataPoints.count) entries")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(radius: 2)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [TrackingGoal.self, Question.self, Schedule.self, DataPoint.self], inMemory: true)
}
