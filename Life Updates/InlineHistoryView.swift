//
//  InlineHistoryView.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import SwiftUI

struct InlineHistoryView: View {
    let goal: TrackingGoal
    var limit: Int = 5
    var onSeeAll: (() -> Void)? = nil

    private var entries: [DataPoint] {
        goal.dataPoints.sorted(by: { $0.timestamp > $1.timestamp }).prefix(limit).map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Recent Entries", systemImage: "clock")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                if let onSeeAll {
                    Button("See all") { onSeeAll() }
                        .font(.caption)
                }
            }
            ForEach(entries) { entry in
                HStack(alignment: .firstTextBaseline) {
                    Text(summary(for: entry))
                        .font(.callout)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer()
                    Text(entry.timestamp.formatted(date: .omitted, time: .shortened))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            if goal.dataPoints.isEmpty {
                Text("No entries yet")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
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
    let goal = TrackingGoal(title: "Water", description: "", category: .health)
    let q1 = Question(text: "Glasses", responseType: .numeric)
    q1.goal = goal
    goal.questions = [q1]
    let dp = DataPoint(questionId: q1.id, goal: goal)
    dp.numericValue = 8
    goal.dataPoints = [dp]
    return InlineHistoryView(goal: goal)
        .modelContainer(for: [TrackingGoal.self, Question.self, Schedule.self, DataPoint.self], inMemory: true)
}
