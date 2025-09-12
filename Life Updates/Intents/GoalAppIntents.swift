//
//  GoalAppIntents.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import Foundation
import AppIntents
import SwiftData

// MARK: - AppEntity bridging TrackingGoal

struct GoalEntity: AppEntity, Identifiable, Hashable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Goal"
    static var defaultQuery = GoalEntityQuery()

    // Identifier
    let id: UUID

    // Display
    var title: String
    var subtitle: String?

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: LocalizedStringResource(stringLiteral: title), subtitle: subtitle.map { LocalizedStringResource(stringLiteral: $0) })
    }
}

// MARK: - Query for GoalEntity

struct GoalEntityQuery: EntityQuery {
    nonisolated init() {}
    typealias Entity = GoalEntity

    func entities(for identifiers: [UUID]) async throws -> [GoalEntity] {
        let set = Set(identifiers)
        return await MainActor.run {
            guard let ctx = AppEnvironment.shared.getMainContext() else { return [] }
            let descriptor = FetchDescriptor<TrackingGoal>()
            let goals = (try? ctx.fetch(descriptor)) ?? []
            return goals
                .filter { set.contains($0.id) }
                .map { GoalEntity(id: $0.id, title: $0.title, subtitle: $0.goalDescription.isEmpty ? nil : $0.goalDescription) }
        }
    }

    func suggestedEntities() async throws -> [GoalEntity] {
        return await MainActor.run {
            guard let ctx = AppEnvironment.shared.getMainContext() else { return [] }
            let descriptor = FetchDescriptor<TrackingGoal>()
            let goals = (try? ctx.fetch(descriptor)) ?? []
            return goals
                .sorted { ($0.isActive ? 0 : 1, $0.title) < ($1.isActive ? 0 : 1, $1.title) }
                .prefix(8)
                .map { GoalEntity(id: $0.id, title: $0.title, subtitle: $0.goalDescription.isEmpty ? nil : $0.goalDescription) }
        }
    }

    func entities(matching string: String) async throws -> [GoalEntity] {
        let lower = string.lowercased()
        return await MainActor.run {
            guard let ctx = AppEnvironment.shared.getMainContext() else { return [] }
            let descriptor = FetchDescriptor<TrackingGoal>()
            let goals = (try? ctx.fetch(descriptor)) ?? []
            return goals
                .filter { $0.title.lowercased().contains(lower) || $0.goalDescription.lowercased().contains(lower) }
                .map { GoalEntity(id: $0.id, title: $0.title, subtitle: $0.goalDescription.isEmpty ? nil : $0.goalDescription) }
        }
    }
}
