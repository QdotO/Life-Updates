//
//  ViewModels.swift
//  Life Updates
//
//  Created by Quincy Obeng on 9/11/25.
//

import SwiftUI
import SwiftData
import Combine

// MARK: - Home View Model

@Observable
class HomeViewModel {
    private let modelContext: ModelContext
    
    var goals: [TrackingGoal] = []
    var isLoading = false
    var errorMessage: String?
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        loadGoals()
    }
    
    func loadGoals() {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let descriptor = FetchDescriptor<TrackingGoal>(
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            )
            goals = try modelContext.fetch(descriptor)
        } catch {
            errorMessage = "Failed to load goals: \(error.localizedDescription)"
        }
    }
    
    func deleteGoal(_ goal: TrackingGoal) {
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
        do {
            try modelContext.save()
        } catch {
            errorMessage = "Failed to update goal: \(error.localizedDescription)"
        }
    }
}

// MARK: - Create Goal View Model

enum CreationStep: Int, CaseIterable {
    case details = 0
    case questions = 1
    case schedule = 2
    case review = 3
    
    var title: String {
        switch self {
        case .details: "Goal Details"
        case .questions: "Questions"
        case .schedule: "Schedule"
        case .review: "Review"
        }
    }
    
    var progress: Double {
        Double(rawValue + 1) / Double(CreationStep.allCases.count)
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
    var frequency: Frequency = .daily
    var startDate: Date = Date()
    var times: [DateComponents] = [DateComponents(hour: 9, minute: 0)]
}

@Observable
class CreateGoalViewModel {
    private let modelContext: ModelContext
    
    // Step management
    var currentStep: CreationStep = .details
    
    // Goal details
    var title: String = ""
    var description: String = ""
    var selectedCategory: TrackingCategory = .health
    
    // Questions
    var questions: [QuestionDraft] = [QuestionDraft()]
    
    // Schedule
    var schedule: ScheduleDraft = ScheduleDraft()
    
    // State
    var isCreating = false
    var errorMessage: String?
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }
    
    var canProceed: Bool {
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
    
    func nextStep() {
        guard let nextStep = CreationStep(rawValue: currentStep.rawValue + 1) else { return }
        currentStep = nextStep
    }
    
    func previousStep() {
        guard let previousStep = CreationStep(rawValue: currentStep.rawValue - 1) else { return }
        currentStep = previousStep
    }
    
    func addQuestion() {
        questions.append(QuestionDraft())
    }
    
    func removeQuestion(at index: Int) {
        guard questions.count > 1 else { return }
        questions.remove(at: index)
    }
    
    func createGoal() async {
        isCreating = true
        defer { isCreating = false }
        
        do {
            // Create the goal
            let goal = TrackingGoal(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                description: description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "" : description,
                category: selectedCategory
            )
            
            // Create questions
            for questionDraft in questions {
                let question = Question(
                    text: questionDraft.text.trimmingCharacters(in: .whitespacesAndNewlines),
                    responseType: questionDraft.responseType
                )
                // Map additional configuration
                question.options = questionDraft.options
                // Sanitize min/max so that min < max for scale/slider
                if questionDraft.responseType == .scale || questionDraft.responseType == .slider {
                    let lower = questionDraft.minValue ?? 1
                    let proposedUpper = questionDraft.maxValue ?? (questionDraft.minValue != nil ? lower + 1 : 10)
                    let upper = proposedUpper > lower ? proposedUpper : (lower + 1)
                    question.minValue = lower
                    question.maxValue = upper
                } else {
                    question.minValue = questionDraft.minValue
                    question.maxValue = questionDraft.maxValue
                }
                question.placeholder = questionDraft.placeholder
                question.goal = goal
                goal.questions.append(question)
            }
            
            // Create schedule
            let goalSchedule = Schedule(
                startDate: self.schedule.startDate,
                frequency: self.schedule.frequency
            )
            goalSchedule.times = self.schedule.times
            goalSchedule.goal = goal
            goal.schedule = goalSchedule
            
            // Save to context
            modelContext.insert(goal)
            try modelContext.save()
            
            // Schedule notifications
            await NotificationManager.shared.scheduleNotifications(for: goal)
            
        } catch {
            errorMessage = "Failed to create goal: \(error.localizedDescription)"
        }
    }
}