//
//  SettingsView.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import SwiftUI
import UserNotifications
import HealthKit

struct SettingsView: View {
    @State private var notificationsEnabled: Bool? = nil
    @State private var showingAlert = false
    @State private var alertMessage = ""
    // Local AI (Ollama)
    @State private var ollamaStatus: String = "Checking…"
    @State private var ollamaModels: [OllamaModel] = []
    @State private var desiredModel: String = "llama3.1:8b"
    @State private var isPulling = false
    @State private var pullLog: [String] = []
    @State private var testOutput: String = ""
    @State private var isCheckingOllama = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("AI (Local via Ollama)")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Run a private, on-device model using Ollama. Your prompts stay local.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        HStack {
                            Text("Server Status")
                            Spacer()
                            if isCheckingOllama {
                                ProgressView().controlSize(.small)
                            }
                            Text(ollamaStatus)
                                .foregroundStyle(ollamaStatus == "Ready" ? .green : .secondary)
                        }
                        HStack(spacing: 8) {
                            Button("Refresh Status") {
                                Task { await checkOllama() }
                            }
                            .disabled(isCheckingOllama)
                            if ollamaStatus == "Not Running" {
                                Button("Open Ollama App") { openOllamaApp() }
                                    .disabled(!canOpenOllamaApp())
                            }
                        }
                        if !ollamaModels.isEmpty {
                            Text("Installed Models: " + ollamaModels.map { $0.name }.joined(separator: ", "))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        HStack {
                            TextField("Model to use (e.g., llama3.1:8b)", text: $desiredModel)
                                .textFieldStyle(.roundedBorder)
                            Button("Pull Model") { pullSelectedModel() }
                                .disabled(isPulling || ollamaStatus != "Ready")
                        }
                        if isPulling || !pullLog.isEmpty {
                            ScrollView { Text(pullLog.joined(separator: "\n")).font(.caption).textSelection(.enabled) }
                                .frame(minHeight: 60)
                        }
                        HStack {
                            Button("Install Ollama") { openOllamaDownload() }
                            Button("Open Ollama App") { openOllamaApp() }
                                .disabled(!canOpenOllamaApp())
                        }
                        Divider()
                        VStack(alignment: .leading) {
                            Button("Run Test Generation") { Task { await runTestGeneration() } }
                                .disabled(ollamaStatus != "Ready")
                            if !testOutput.isEmpty {
                                TextEditor(text: $testOutput).font(.caption).frame(minHeight: 120)
                            }
                        }
                    }
                }
                Section(header: Text("Notifications")) {
                    HStack {
                        Text("Authorization")
                        Spacer()
                        if let enabled = notificationsEnabled {
                            Text(enabled ? "Granted" : "Denied or Not Allowed")
                                .foregroundStyle(enabled ? .green : .red)
                        } else {
                            ProgressView().controlSize(.small)
                        }
                    }
                    Button("Request Authorization") {
                        Task { await requestAuth() }
                    }
                    Button("Open Notification Settings") {
                        NotificationManager.shared.openSystemNotificationSettings()
                    }
                    Button("Send Test Notification (10s)") {
                        Task { await NotificationManager.shared.scheduleTestNotification(after: 10) }
                    }
                }
                
                Section(header: Text("HealthKit")) {
                    HStack {
                        Text("Available")
                        Spacer()
                        Text(HealthKitManager.shared.isAvailable ? "Yes" : "No")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Authorization")
                        Spacer()
                        Text(HealthKitManager.shared.isAuthorized ? "Granted" : "Not Granted")
                            .foregroundStyle(HealthKitManager.shared.isAuthorized ? .green : .red)
                    }
                    Button("Request Health Access") {
                        Task { await HealthKitManager.shared.requestAuthorization() }
                    }
                    .disabled(!HealthKitManager.shared.isAvailable)
                }
                
                Section(header: Text("About")) {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-")
                }

                Section(header: Text("Developer Tools")) {
                    NavigationLink("Open Local Chat") {
                        ChatView()
                    }
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                refreshAuthStatus()
                Task { await checkOllama() }
            }
            .alert("Notifications", isPresented: $showingAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    private func refreshAuthStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .authorized, .provisional:
                    notificationsEnabled = true
                case .denied, .notDetermined, .ephemeral:
                    fallthrough
                @unknown default:
                    notificationsEnabled = false
                }
            }
        }
    }
    
    private func requestAuth() async {
        do {
            try await NotificationManager.shared.requestAuthorization()
            alertMessage = "Notifications authorized."
            showingAlert = true
            refreshAuthStatus()
        } catch {
            alertMessage = "Authorization failed. Please enable notifications in System Settings."
            showingAlert = true
            refreshAuthStatus()
        }
    }

    // MARK: - Ollama helpers
    private func checkOllama() async {
        await MainActor.run {
            isCheckingOllama = true
            ollamaStatus = "Checking…"
        }
        defer { Task { @MainActor in isCheckingOllama = false } }
        do {
            let models = try await OllamaClient.shared.healthCheck()
            await MainActor.run {
                ollamaModels = models
                ollamaStatus = "Ready"
            }
        } catch {
            await MainActor.run {
                ollamaStatus = "Not Running"
                ollamaModels = []
            }
        }
    }

    private func pullSelectedModel() {
        pullLog.removeAll()
        isPulling = true
        Task {
            do {
                try await OllamaClient.shared.pullModel(name: desiredModel, onProgress: { line in
                    Task { @MainActor in pullLog.append(line) }
                }, onDone: { Task { @MainActor in isPulling = false } })
                await checkOllama()
            } catch {
                await MainActor.run {
                    pullLog.append("Error: \(error.localizedDescription)")
                    isPulling = false
                }
            }
        }
    }

    private func runTestGeneration() async {
        testOutput = ""
        let messages: [OllamaClient.ChatMessage] = [
            .init(role: .system, content: "You are a concise assistant."),
            .init(role: .user, content: "Write one motivational sentence for healthy habits.")
        ]
        do {
            let final = try await OllamaClient.shared.chatStream(model: desiredModel, messages: messages) { token in
                Task { @MainActor in testOutput += token }
            }
            await MainActor.run { testOutput = final }
        } catch {
            await MainActor.run { testOutput = "Error: \(error.localizedDescription)" }
        }
    }

    private func openOllamaDownload() {
        if let url = URL(string: "https://ollama.com/download") {
            #if os(macOS)
            NSWorkspace.shared.open(url)
            #else
            UIApplication.shared.open(url)
            #endif
        }
    }

    private func canOpenOllamaApp() -> Bool {
        #if os(macOS)
        return FileManager.default.fileExists(atPath: "/Applications/Ollama.app")
        #else
        return false
        #endif
    }

    private func openOllamaApp() {
        #if os(macOS)
        let url = URL(fileURLWithPath: "/Applications/Ollama.app")
        NSWorkspace.shared.open(url)
        #endif
    }
}

#Preview {
    SettingsView()
}
