//
//  DataEntryView.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import SwiftUI
import SwiftData
import Foundation

struct DataEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    let goal: TrackingGoal
    
    // Answers keyed by question ID
    @State private var numericAnswers: [UUID: String] = [:]
    @State private var sliderAnswers: [UUID: Double] = [:]
    @State private var boolAnswers: [UUID: Bool] = [:]
    @State private var textAnswers: [UUID: String] = [:]
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Log for \(goal.title)")) {
                    EmptyView()
                }
                
                ForEach(goal.questions.filter { $0.isActive }) { question in
                    Section(question.text) {
                        questionInput(for: question)
                    }
                }
            }
            .navigationTitle("Log Entry")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveEntries() }
                }
            }
        }
    }
    
    @ViewBuilder
    private func questionInput(for question: Question) -> some View {
        switch question.responseType {
        case .numeric:
            TextField("Enter a number", text: Binding(
                get: { numericAnswers[question.id] ?? "" },
                set: { numericAnswers[question.id] = $0 }
            ))
            #if os(iOS) || targetEnvironment(macCatalyst)
            .keyboardType(.decimalPad)
            #endif
        case .scale, .slider:
            let value = Binding(
                get: { sliderAnswers[question.id] ?? 5 },
                set: { sliderAnswers[question.id] = $0 }
            )
            VStack(alignment: .leading) {
                let lower = question.minValue ?? 1
                let proposedUpper = question.maxValue ?? (question.minValue != nil ? lower + 1 : 10)
                let upper = max(proposedUpper, lower + 1)
                // Clamp current value into range to avoid jumpy UI when bounds change
                let current = min(max(value.wrappedValue, lower), upper)
                Slider(value: .init(
                    get: { current },
                    set: { sliderAnswers[question.id] = min(max($0, lower), upper) }
                ), in: lower...upper, step: 1)
                Text("Value: \(Int(value.wrappedValue))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .boolean:
            Toggle("", isOn: Binding(
                get: { boolAnswers[question.id] ?? false },
                set: { boolAnswers[question.id] = $0 }
            ))
            .labelsHidden()
        case .text:
            TextField(question.placeholder ?? "Enter text", text: Binding(
                get: { textAnswers[question.id] ?? "" },
                set: { textAnswers[question.id] = $0 }
            ))
        case .multipleChoice, .time:
            Text("This response type isn't supported yet in MVP.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
    
    private func saveEntries() {
        do {
            var waterOuncesTotal: Double = 0
            for question in goal.questions where question.isActive {
                let qid = question.id
                var hasValue = false
                let dataPoint = DataPoint(questionId: qid, goal: goal)
                
                switch question.responseType {
                case .numeric:
                    if let text = numericAnswers[qid], let val = Double(text) {
                        dataPoint.numericValue = val
                        hasValue = true
                        // Heuristic: if goal or question relates to water, accumulate for HealthKit
                        let qText = question.text.lowercased()
                        let gTitle = goal.title.lowercased()
                        if (gTitle.contains("water") || qText.contains("water") || qText.contains("drink")) {
                            waterOuncesTotal += val
                        }
                    }
                case .scale, .slider:
                    if let val = sliderAnswers[qid] {
                        dataPoint.numericValue = val
                        hasValue = true
                    }
                case .boolean:
                    if let val = boolAnswers[qid] {
                        dataPoint.boolValue = val
                        hasValue = true
                    }
                case .text:
                    if let text = textAnswers[qid], !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        dataPoint.textValue = text
                        hasValue = true
                    }
                case .multipleChoice, .time:
                    break
                }
                
                if hasValue {
                    modelContext.insert(dataPoint)
                    goal.dataPoints.append(dataPoint)
                }
            }
            try modelContext.save()
            // Fire-and-forget HK write for water
            if waterOuncesTotal > 0 {
                Task { await HealthKitManager.shared.writeWater(amountInOunces: waterOuncesTotal) }
            }
            dismiss()
        } catch {
            // For MVP just dismiss; in future, surface an error
            dismiss()
        }
    }
}

#Preview {
    let goal = TrackingGoal(title: "Water", description: "", category: .health)
    let q1 = Question(text: "How many glasses?", responseType: .numeric)
    let q2 = Question(text: "Overall feeling", responseType: .scale)
    q1.goal = goal
    q2.goal = goal
    goal.questions = [q1, q2]
    return DataEntryView(goal: goal)
        .modelContainer(for: [TrackingGoal.self, Question.self, Schedule.self, DataPoint.self], inMemory: true)
}
