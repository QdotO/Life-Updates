//
//  TrendsView.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import SwiftUI
import SwiftData
import Charts

struct TrendsView: View {
    let goal: TrackingGoal
    
    @State private var selectedQuestionId: UUID?
    @State private var range: RangeOption = .last7
    
    enum RangeOption: String, CaseIterable, Identifiable {
        case last7 = "7D"
        case last30 = "30D"
        case all = "All"
        var id: String { rawValue }
        
        var days: Int? {
            switch self {
            case .last7: return 7
            case .last30: return 30
            case .all: return nil
            }
        }
    }
    
    var numericQuestions: [Question] {
        goal.questions.filter { q in
            switch q.responseType {
            case .numeric, .scale, .slider: return true
            default: return false
            }
        }
    }
    
    var filteredPoints: [(Date, Double)] {
        guard let qid = selectedQuestionId else { return [] }
        let fromDate: Date? = {
            guard let d = range.days else { return nil }
            return Calendar.current.date(byAdding: .day, value: -d, to: Date())
        }()
        return goal.dataPoints
            .filter { $0.questionId == qid && $0.numericValue != nil && (fromDate == nil || $0.timestamp >= fromDate!) }
            .sorted(by: { $0.timestamp < $1.timestamp })
            .map { ($0.timestamp, $0.numericValue ?? 0) }
    }
    
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if numericQuestions.isEmpty {
                    ContentUnavailableView("No numeric questions", systemImage: "chart.xyaxis.line", description: Text("Add a numeric/scale question to see trends."))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    // Controls
                    HStack {
                        Picker("Question", selection: Binding(
                            get: { selectedQuestionId ?? numericQuestions.first!.id },
                            set: { selectedQuestionId = $0 }
                        )) {
                            ForEach(numericQuestions) { q in
                                Text(q.text).tag(q.id as UUID?)
                            }
                        }
                        .pickerStyle(.menu)
                        
                        Spacer()
                        
                        Picker("Range", selection: $range) {
                            ForEach(RangeOption.allCases) { r in
                                Text(r.rawValue).tag(r)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 220)
                    }
                    
                    if filteredPoints.isEmpty {
                        ContentUnavailableView("No data yet", systemImage: "chart.line.uptrend.xyaxis", description: Text("Create some entries to view your trend."))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        Chart {
                            ForEach(filteredPoints, id: \.0) { (date, value) in
                                LineMark(
                                    x: .value("Date", date),
                                    y: .value("Value", value)
                                )
                                PointMark(
                                    x: .value("Date", date),
                                    y: .value("Value", value)
                                )
                            }
                        }
                        .chartYAxisLabel("Value")
                        .frame(height: 260)
                        .padding(.vertical)
                        
                        // Simple stats + streak + moving average
                        let values = filteredPoints.map { $0.1 }
                        let avg = values.reduce(0, +) / Double(values.count)
                        let streakDays = currentStreak(from: filteredPoints.map { $0.0 })
                        let movingAvg = simpleMovingAverage(values: values, window: 5)
                        HStack(spacing: 24) {
                            LabeledContent("Entries") { Text("\(values.count)") }
                            LabeledContent("Average") { Text(String(format: "%.2f", avg)) }
                            if let min = values.min(), let max = values.max() {
                                LabeledContent("Min/Max") { Text("\(min.clean) / \(max.clean)") }
                            }
                            LabeledContent("Streak") { Text("\(streakDays)d") }
                            if let lastMA = movingAvg.last { LabeledContent("MA(5)") { Text(String(format: "%.2f", lastMA)) } }
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
            .padding()
            .navigationTitle("Trends")
            .onAppear {
                if selectedQuestionId == nil { selectedQuestionId = numericQuestions.first?.id }
            }
        }
    }
}

private extension Double {
    var clean: String { truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", self) : String(self) }
}

private func currentStreak(from dates: [Date]) -> Int {
    let cal = Calendar.current
    let uniqueDays = Set(dates.map { cal.startOfDay(for: $0) })
    var streak = 0
    var day = cal.startOfDay(for: Date())
    while uniqueDays.contains(day) {
        streak += 1
        day = cal.date(byAdding: .day, value: -1, to: day) ?? day
    }
    return streak
}

private func simpleMovingAverage(values: [Double], window: Int) -> [Double] {
    guard window > 1, values.count >= window else { return [] }
    var result: [Double] = []
    var sum = values.prefix(window).reduce(0, +)
    result.append(sum / Double(window))
    for i in window..<values.count {
        sum += values[i]
        sum -= values[i - window]
        result.append(sum / Double(window))
    }
    return result
}

#Preview {
    let goal = TrackingGoal(title: "Water", description: "", category: .health)
    let q1 = Question(text: "Glasses", responseType: .numeric)
    q1.goal = goal
    goal.questions = [q1]
    let dp1 = DataPoint(questionId: q1.id, goal: goal, timestamp: Date().addingTimeInterval(-3600*24*3))
    dp1.numericValue = 5
    let dp2 = DataPoint(questionId: q1.id, goal: goal, timestamp: Date().addingTimeInterval(-3600*24*1))
    dp2.numericValue = 8
    goal.dataPoints = [dp1, dp2]
    return TrendsView(goal: goal)
        .modelContainer(for: [TrackingGoal.self, Question.self, Schedule.self, DataPoint.self], inMemory: true)
}
