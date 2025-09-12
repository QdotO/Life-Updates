//
//  LogGoalEntryIntent.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import Foundation
import AppIntents
import SwiftData

struct LogGoalEntryIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Goal Entry"
    static var description = IntentDescription("Log a value for a goal.")

    @Parameter(title: "Goal")
    var goal: GoalEntity

    @Parameter(title: "Question Text", description: "Text of the question to log for (optional). If omitted, logs for the first question.")
    var questionText: String?

    @Parameter(title: "Numeric Value", description: "Number to record (optional)")
    var numeric: Double?

    @Parameter(title: "Yes / No", description: "Boolean to record (optional)")
    var yesNo: Bool?

    @Parameter(title: "Text", description: "Text to record (optional)")
    var note: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        // Fetch the goal from SwiftData
        guard let ctx = AppEnvironment.shared.getMainContext() else {
            return .result(value: "Could not access data store")
        }
        let descriptor = FetchDescriptor<TrackingGoal>()
        let goalModel: TrackingGoal? = (try? ctx.fetch(descriptor))?.first(where: { $0.id == goal.id })
        guard let goalModel else {
            return .result(value: "Goal not found")
        }

        // Choose a question
        let targetQuestion: Question? = {
            if let qText = questionText?.trimmingCharacters(in: .whitespacesAndNewlines), !qText.isEmpty,
               let match = goalModel.questions.first(where: { $0.text.caseInsensitiveCompare(qText) == .orderedSame }) {
                return match
            }
            return goalModel.questions.first
        }()
        guard let targetQuestion else {
            return .result(value: "No questions available for this goal")
        }

        // Create a DataPoint
        let dp = DataPoint(questionId: targetQuestion.id, goal: goalModel)
        if let n = numeric { dp.numericValue = n }
        if let b = yesNo { dp.boolValue = b }
        if let t = note, !t.isEmpty { dp.textValue = t }

        // Persist
        ctx.insert(dp)
        try ctx.save()

        return .result(value: "Logged")
    }
}
