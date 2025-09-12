//
//  HistoryView.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import SwiftUI
import SwiftData

struct HistoryView: View {
    let goal: TrackingGoal
    
    var sortedEntries: [DataPoint] {
        goal.dataPoints.sorted(by: { $0.timestamp > $1.timestamp })
    }
    
    var body: some View {
        NavigationStack {
            List(sortedEntries) { entry in
                VStack(alignment: .leading, spacing: 6) {
                    Text(summary(for: entry))
                        .font(.body)
                    Text(entry.timestamp.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack {
                        Text("History").font(.headline)
                        Text(goal.title).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
    
    private func summary(for entry: DataPoint) -> String {
        // Find question text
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
    let goal = TrackingGoal(title: "Water", description: "", category: .health)
    let q1 = Question(text: "Glasses", responseType: .numeric)
    q1.goal = goal
    goal.questions = [q1]
    let dp = DataPoint(questionId: q1.id, goal: goal)
    dp.numericValue = 8
    goal.dataPoints = [dp]
    return HistoryView(goal: goal)
        .modelContainer(for: [TrackingGoal.self, Question.self, Schedule.self, DataPoint.self], inMemory: true)
}
