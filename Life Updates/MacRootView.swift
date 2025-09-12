//
//  MacRootView.swift
//  Life Updates
//
//  A modern sidebar-based navigation for Mac Catalyst.
//

import SwiftUI
import SwiftData

enum MacDestination: Hashable, Identifiable {
    case home
    case chat
    case trends
    case settings

    var id: String { String(describing: self) }
    var label: String {
        switch self {
        case .home: return "Home"
        case .chat: return "Chat"
        case .trends: return "Trends"
        case .settings: return "Settings"
        }
    }
    var systemImage: String {
        switch self {
        case .home: return "house"
        case .chat: return "bubble.left.and.bubble.right"
        case .trends: return "chart.line.uptrend.xyaxis"
        case .settings: return "gearshape"
        }
    }
}

struct MacRootView: View {
    @State private var selection: MacDestination? = .home

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Life Updates") {
                    NavigationLink(value: MacDestination.home) {
                        Label("Home", systemImage: MacDestination.home.systemImage)
                    }
                    NavigationLink(value: MacDestination.chat) {
                        Label("Chat", systemImage: MacDestination.chat.systemImage)
                    }
                }
                Section("Insights") {
                    NavigationLink(value: MacDestination.trends) {
                        Label("Trends", systemImage: MacDestination.trends.systemImage)
                    }
                }
                Section("App") {
                    NavigationLink(value: MacDestination.settings) {
                        Label("Settings", systemImage: MacDestination.settings.systemImage)
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("Life Updates")
        } detail: {
            switch selection ?? .home {
            case .home:
                ContentView()
                    .navigationTitle("Home")
            case .chat:
                NavigationStack { ChatView() }
                    .navigationTitle("Chat")
            case .trends:
                NavigationStack { TrendsHubView() }
                    .navigationTitle("Trends")
            case .settings:
                NavigationStack { SettingsView() }
                    .navigationTitle("Settings")
            }
        }
    }
}

#if DEBUG
#Preview {
    MacRootView()
}
#endif

// MARK: - Trends Hub

private struct TrendsHubView: View {
    @Query(sort: \TrackingGoal.createdAt, order: .reverse)
    private var goals: [TrackingGoal]

    var body: some View {
        Group {
            if goals.isEmpty {
                ContentUnavailableView(
                    "No Goals",
                    systemImage: "chart.xyaxis.line",
                    description: Text("Create a goal first from Home to view trends.")
                )
            } else {
                List(goals) { goal in
                    NavigationLink(value: goal.id) {
                        HStack {
                            Image(systemName: goal.category.iconName)
                                .foregroundStyle(goal.category.color)
                            VStack(alignment: .leading) {
                                Text(goal.title)
                                    .font(.headline)
                                Text("\(goal.dataPoints.count) entries • \(goal.questions.count) questions")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                                .font(.footnote)
                        }
                    }
                    .navigationDestination(for: UUID.self) { id in
                        if let goal = goals.first(where: { $0.id == id }) {
                            TrendsView(goal: goal)
                        } else {
                            ContentUnavailableView("Goal not found", systemImage: "exclamationmark.triangle")
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .navigationTitle("Trends")
        .padding(.vertical)
    }
}

