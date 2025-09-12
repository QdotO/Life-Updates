//
//  ChatView.swift
//  Life Updates
//
//  A simple chat UI that talks to Ollama locally and stores history in SwiftData.
//

import SwiftUI
import SwiftData

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var input: String = ""
    @Published var isSending = false
    @Published var streamingText: String = ""
    @Published var errorText: String?
    @Published var modelName: String
    @Published var installedModels: [String] = []
    @Published var lastLatencyMs: Int? = nil
    @Published var lastChars: Int? = nil

    private var task: Task<Void, Never>?
    private let conversation: Conversation
    private let context: ModelContext

    init(conversation: Conversation, context: ModelContext, modelName: String) {
        self.conversation = conversation
        self.context = context
        self.modelName = modelName
    }

    deinit { task?.cancel() }

    func send() {
        guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let userText = input
        input = ""
        isSending = true
        errorText = nil
        streamingText = ""
        lastLatencyMs = nil
        lastChars = nil

        // Append user message
        let userMsg = ChatMessage(role: .user, content: userText, conversation: conversation)
        context.insert(userMsg)
        saveContext()

        // Build history for Ollama
        var msgs: [OllamaClient.ChatMessage] = conversation.messages
            .sorted(by: { $0.createdAt < $1.createdAt })
            .map { .init(role: mapRole($0.role), content: $0.content) }
        msgs.append(.init(role: .user, content: userText))

        task?.cancel()
        task = Task { [weak self] in
            guard let self else { return }
            do {
                let start = Date()
                let final = try await OllamaClient.shared.chatStream(model: modelName, messages: msgs) { token in
                    Task { @MainActor in self.streamingText += token }
                }
                await MainActor.run {
                    // Persist assistant message
                    let assistant = ChatMessage(role: .assistant, content: final, conversation: self.conversation)
                    self.context.insert(assistant)
                    self.saveContext()
                    self.lastLatencyMs = Int(Date().timeIntervalSince(start) * 1000)
                    self.lastChars = final.count
                    self.streamingText = ""
                    self.isSending = false
                }
            } catch is CancellationError {
                await MainActor.run { self.isSending = false }
            } catch {
                await MainActor.run {
                    self.errorText = error.localizedDescription
                    self.isSending = false
                }
            }
        }
    }

    func cancel() {
        task?.cancel()
        isSending = false
    }

    private func saveContext() {
        do { try context.save() } catch { /* Best-effort; could show an alert */ }
    }

    private func mapRole(_ role: ChatMessage.Role) -> OllamaClient.ChatMessage.Role {
        switch role {
        case .system: return .system
        case .user: return .user
        case .assistant: return .assistant
        }
    }
}

struct ChatView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Conversation.createdAt, order: .reverse) private var conversations: [Conversation]
    @State private var selectedConversation: Conversation?
    @State private var vm: ChatViewModel?
    @State private var desiredModel: String = "llama3.1:8b"
    @State private var showRenameSheet = false
    @State private var renameText: String = ""

    var body: some View {
        VStack(spacing: 0) {
            // Conversation picker (single default for now)
            HStack {
                Menu(selectedConversation?.title ?? "Local Chat") {
                    ForEach(conversations, id: \.id) { conv in
                        Button(conv.title) { select(conv) }
                    }
                    Divider()
                    Button("New Conversation") { createConversation() }
                    if let selectedConversation {
                        Divider()
                        Button("Rename…") { renameText = selectedConversation.title; showRenameSheet = true }
                        Button("Clear Messages", role: .destructive) { clearConversationMessages(selectedConversation) }
                        Button("Delete Conversation", role: .destructive) { deleteConversation(selectedConversation) }
                    }
                }
                Spacer()
                if let vm {
                    Menu(vm.modelName) {
                        if vm.installedModels.isEmpty {
                            Text("No models found").foregroundStyle(.secondary)
                        } else {
                            ForEach(vm.installedModels, id: \.self) { name in
                                Button(name) { vm.modelName = name; desiredModel = name }
                            }
                        }
                    }
                    .menuStyle(.borderlessButton)
                }
                TextField("Model", text: $desiredModel)
                    .onChange(of: desiredModel) { _, new in vm?.modelName = new }
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 220)
                Button("Health Check") { Task { await healthCheck() } }
            }
            .padding(8)
            .background(Color.gray.opacity(0.07))

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if let convo = selectedConversation {
                            ForEach(convo.messages.sorted(by: { $0.createdAt < $1.createdAt }), id: \.id) { m in
                                ChatBubble(message: m)
                                    .id(m.id)
                            }
                        }
                        if let vm, !vm.streamingText.isEmpty {
                            ChatBubblePlaceholder(role: .assistant, text: vm.streamingText)
                        }
                    }
                    .padding(12)
                }
            }

            Divider()

            HStack(alignment: .bottom, spacing: 8) {
                if let vm {
                    TextEditor(text: Binding(get: { vm.input }, set: { vm.input = $0 }))
                        .frame(minHeight: 44, maxHeight: 120)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.3)))
                    Button(vm.isSending ? "Cancel" : "Send") {
                        if vm.isSending { vm.cancel() } else { vm.send() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(vm.isSending)
                }
            }
            .padding(12)
            if let vm, vm.lastLatencyMs != nil || vm.lastChars != nil {
                HStack(spacing: 16) {
                    if let ms = vm.lastLatencyMs { Label("\(ms) ms", systemImage: "clock") }
                    if let chars = vm.lastChars { Label("\(chars) chars", systemImage: "character.book.closed") }
                    Spacer()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
        }
        .navigationTitle("Local Chat")
        .onAppear { bootstrap(); Task { await refreshInstalledModels() } }
        .alert("Error", isPresented: Binding(get: { vm?.errorText != nil }, set: { _ in vm?.errorText = nil })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(vm?.errorText ?? "")
        }
        .sheet(isPresented: $showRenameSheet) {
            NavigationStack {
                Form {
                    TextField("Title", text: $renameText)
                }
                .navigationTitle("Rename Conversation")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showRenameSheet = false } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { applyRename() } }
                }
            }
            .frame(minWidth: 320, minHeight: 160)
        }
    }

    private func bootstrap() {
        if let existing = conversations.first {
            select(existing)
        } else {
            createConversation()
        }
    }

    private func select(_ conv: Conversation) {
        selectedConversation = conv
        vm = ChatViewModel(conversation: conv, context: modelContext, modelName: desiredModel)
    }

    private func createConversation() {
        let conv = Conversation(title: "Local Chat \(DateFormatter.localizedString(from: .now, dateStyle: .short, timeStyle: .short))")
        modelContext.insert(conv)
        try? modelContext.save()
        select(conv)
    }

    private func healthCheck() async {
        do { _ = try await OllamaClient.shared.healthCheck(); await refreshInstalledModels() } catch { vm?.errorText = error.localizedDescription }
    }

    private func refreshInstalledModels() async {
        do {
            let models = try await OllamaClient.shared.healthCheck()
            let names = models.map { $0.name }.sorted()
            await MainActor.run { vm?.installedModels = names }
        } catch {
            await MainActor.run { vm?.installedModels = [] }
        }
    }

    private func applyRename() {
        guard let selectedConversation, !renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showRenameSheet = false; return
        }
        selectedConversation.title = renameText
        try? modelContext.save()
        showRenameSheet = false
    }

    private func clearConversationMessages(_ conv: Conversation) {
        for m in conv.messages { modelContext.delete(m) }
        try? modelContext.save()
    }

    private func deleteConversation(_ conv: Conversation) {
        modelContext.delete(conv)
        try? modelContext.save()
        if conversations.first != nil { selectedConversation = conversations.first } else { selectedConversation = nil; vm = nil }
    }
}

private struct ChatBubble: View {
    let message: ChatMessage
    var body: some View {
        HStack(alignment: .top) {
            if message.role == .assistant { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 6) {
                Text(label(for: message.role)).font(.caption).foregroundStyle(.secondary)
                Text(message.content).textSelection(.enabled)
            }
            .padding(10)
            .background(message.role == .user ? Color.blue.opacity(0.1) : Color.gray.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            if message.role == .user { Spacer(minLength: 40) }
        }
    }
    private func label(for role: ChatMessage.Role) -> String {
        switch role { case .user: return "You"; case .assistant: return "Assistant"; case .system: return "System" }
    }
}

private struct ChatBubblePlaceholder: View {
    let role: ChatMessage.Role
    let text: String
    var body: some View {
        HStack(alignment: .top) {
            Spacer(minLength: 40)
            VStack(alignment: .leading, spacing: 6) {
                Text("Assistant").font(.caption).foregroundStyle(.secondary)
                Text(text).textSelection(.enabled)
            }
            .padding(10)
            .background(Color.gray.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}

#Preview {
    NavigationStack { ChatView() }
        .modelContainer(for: [Conversation.self, ChatMessage.self])
}
