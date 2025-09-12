//
//  Item.swift
//  Life Updates
//
//  Created by Quincy Obeng on 9/11/25.
//

import Foundation
import SwiftData
import SwiftUI

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}

// MARK: - Life Updates Models

@Model
class TrackingGoal {
    @Attribute(.unique) var id: UUID
    var title: String
    var goalDescription: String
    var category: TrackingCategory
    var isActive: Bool
    var createdAt: Date
    var updatedAt: Date
    var notificationIdentifiers: [String] // For managing scheduled notifications
    
    // Relationships
    @Relationship(deleteRule: .cascade, inverse: \Question.goal)
    var questions: [Question] = []
    
    @Relationship(deleteRule: .cascade, inverse: \Schedule.goal)
    var schedule: Schedule?
    
    @Relationship(deleteRule: .cascade, inverse: \DataPoint.goal)
    var dataPoints: [DataPoint] = []
    
    init(title: String, description: String, category: TrackingCategory) {
        self.id = UUID()
        self.title = title
        self.goalDescription = description
        self.category = category
        self.isActive = true
        self.createdAt = Date()
        self.updatedAt = Date()
        self.notificationIdentifiers = []
    }
    
    // Computed properties
    var latestDataPoint: DataPoint? {
        dataPoints.sorted(by: { $0.timestamp > $1.timestamp }).first
    }
    
    var completionRate: Double {
        guard !dataPoints.isEmpty else { return 0.0 }
        let completedPoints = dataPoints.filter { $0.hasValue }.count
        return Double(completedPoints) / Double(dataPoints.count)
    }
}

@Model
class Question {
    @Attribute(.unique) var id: UUID
    var text: String
    var responseType: ResponseType
    var isActive: Bool
    var options: [String] = [] // For multiple choice
    var minValue: Double? // For numeric/slider
    var maxValue: Double? // For numeric/slider
    var placeholder: String?
    
    // Relationships
    var goal: TrackingGoal?
    
    init(text: String, responseType: ResponseType) {
        self.id = UUID()
        self.text = text
        self.responseType = responseType
        self.isActive = true
    }
}

@Model
class Schedule {
    @Attribute(.unique) var id: UUID
    var startDate: Date
    var frequency: Frequency
    var times: [DateComponents] = []
    var endDate: Date?
    var timeZone: String // Store timezone identifier
    var isActive: Bool
    
    // Relationships
    var goal: TrackingGoal?
    
    init(startDate: Date = Date(), frequency: Frequency = .daily) {
        self.id = UUID()
        self.startDate = startDate
        self.frequency = frequency
        self.timeZone = TimeZone.current.identifier
        self.isActive = true
    }
    
    var timeZoneObject: TimeZone {
        TimeZone(identifier: timeZone) ?? TimeZone.current
    }
}

@Model
class DataPoint {
    @Attribute(.unique) var id: UUID
    var questionId: UUID
    var numericValue: Double?
    var textValue: String?
    var boolValue: Bool?
    var selectedOptions: [String] = []
    var timestamp: Date
    var mood: Int? // 1-5 scale for additional context
    
    // Relationships
    var goal: TrackingGoal?
    
    init(questionId: UUID, goal: TrackingGoal, timestamp: Date = Date()) {
        self.id = UUID()
        self.questionId = questionId
        self.goal = goal
        self.timestamp = timestamp
    }
    
    var hasValue: Bool {
        numericValue != nil || textValue != nil || boolValue != nil || !selectedOptions.isEmpty
    }
}

// MARK: - Enums

enum ResponseType: String, CaseIterable, Codable {
    case numeric = "numeric"
    case scale = "scale" // 1-10 rating
    case boolean = "boolean"
    case multipleChoice = "multipleChoice"
    case text = "text"
    case time = "time"
    case slider = "slider"
}

enum Frequency: String, CaseIterable, Codable {
    case once = "once"
    case daily = "daily"
    case weekly = "weekly"
    case monthly = "monthly"
    case custom = "custom"
}

enum TrackingCategory: String, CaseIterable, Codable {
    case health = "health"
    case fitness = "fitness"
    case productivity = "productivity"
    case habits = "habits"
    case mood = "mood"
    case learning = "learning"
    case social = "social"
    case finance = "finance"
    case custom = "custom"
    
    var displayName: String {
        switch self {
        case .health: return "Health"
        case .fitness: return "Fitness"
        case .productivity: return "Productivity"
        case .habits: return "Habits"
        case .mood: return "Mood"
        case .learning: return "Learning"
        case .social: return "Social"
        case .finance: return "Finance"
        case .custom: return "Custom"
        }
    }
    
    var iconName: String {
        switch self {
        case .health: return "heart.fill"
        case .fitness: return "figure.run"
        case .productivity: return "briefcase.fill"
        case .habits: return "checkmark.circle.fill"
        case .mood: return "face.smiling.fill"
        case .learning: return "book.fill"
        case .social: return "person.2.fill"
        case .finance: return "dollarsign.circle.fill"
        case .custom: return "star.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .health: return .red
        case .fitness: return .orange
        case .productivity: return .blue
        case .habits: return .green
        case .mood: return .purple
        case .learning: return .indigo
        case .social: return .pink
        case .finance: return .teal
        case .custom: return .gray
        }
    }
}

// MARK: - Notifications

extension Notification.Name {
    static let didSelectGoalFromNotification = Notification.Name("didSelectGoalFromNotification")
}
