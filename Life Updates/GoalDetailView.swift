//
//  GoalDetailView.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import SwiftUI
import SwiftData

struct GoalDetailView: View {
    let goal: TrackingGoal
    @State private var showingEntry = false

    private var sortedEntries: [DataPoint] {
        goal.dataPoints.sorted(by: { $0.timestamp > $1.timestamp })
    }

    var body: some View {
        NavigationStack {
            List {
                Section(header: Text("Goal")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(goal.title)
                            .font(.title2)
                            .fontWeight(.semibold)
                        if !goal.goalDescription.isEmpty {
                            Text(goal.goalDescription)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        HStack {
                            Label(goal.category.displayName, systemImage: goal.category.iconName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Label(goal.schedule?.frequency.rawValue.capitalized ?? "Daily", systemImage: "clock")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(header: Text("History")) {
                    if sortedEntries.isEmpty {
                        Text("No entries yet")
                            .foregroundStyle(.tertiary)
                    } else {
                        ForEach(sortedEntries) { entry in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(summary(for: entry))
                                    .font(.body)
                                Text(entry.timestamp.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Details")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingEntry = true
                    } label: {
                        Label("Add Entry", systemImage: "square.and.pencil")
                    }
                }
            }
        }
        .sheet(isPresented: $showingEntry) {
            DataEntryView(goal: goal)
        }
    }

    private func summary(for entry: DataPoint) -> String {
        let qText = goal.questions.first(where: { $0.id == entry.questionId })?.text ?? "Entry"
        if let n = entry.numericValue {
            return "\(qText): \(n.clean)"
        }
        if let b = entry.boolValue {
            return "\(qText): \(b ? "Yes" : "No")"
        }
        if let t = entry.textValue, !t.isEmpty {
            return "\(qText): \(t)"
        }
        if !entry.selectedOptions.isEmpty {
            return "\(qText): \(entry.selectedOptions.joined(separator: ", "))"
        }
        return qText
    }
}

private extension Double {
    var clean: String { truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", self) : String(self) }
}

#Preview {
    let goal = TrackingGoal(title: "Water", description: "Drink more water", category: .health)
    let q1 = Question(text: "Glasses", responseType: .numeric)
    q1.goal = goal
    goal.questions = [q1]
    let dp = DataPoint(questionId: q1.id, goal: goal)
    dp.numericValue = 8
    goal.dataPoints = [dp]
    return GoalDetailView(goal: goal)
        .modelContainer(for: [TrackingGoal.self, Question.self, Schedule.self, DataPoint.self], inMemory: true)
}
