//
//  OllamaClient.swift
//  Life Updates
//
//  Provides a minimal client for interacting with a local Ollama server
//  running on http://127.0.0.1:11434.
//
//  Features:
//  - healthCheck(): detect server and list models
//  - pullModel(name:onProgress:): download a model with streaming progress
//  - chat(messages:model:stream:onToken:): simple chat with optional streaming
//
//  Notes:
//  - This client talks only to localhost and does not manage installation.
//  - Use from UI on main actor; networking occurs on background threads.
//

import Foundation

struct OllamaModel: Codable, Hashable {
    let name: String
    let size: Int64?
}

struct OllamaTagsResponse: Codable {
    let models: [OllamaModel]
}

enum OllamaError: Error, LocalizedError {
    case notRunning
    case badResponse
    case serverError(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .notRunning: return "Ollama server not running on 127.0.0.1:11434"
        case .badResponse: return "Unexpected response from Ollama"
        case .serverError(let msg): return msg
        case .cancelled: return "Operation cancelled"
        }
    }
}

final class OllamaClient {
    static let shared = OllamaClient()
    private init() {}

    private let baseURL = URL(string: "http://127.0.0.1:11434")!
    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 60
        cfg.timeoutIntervalForResource = 600
        return URLSession(configuration: cfg)
    }()

    // Health check: returns available models if server is up
    func healthCheck() async throws -> [OllamaModel] {
        let url = baseURL.appendingPathComponent("/api/tags")
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            if let http = resp as? HTTPURLResponse, http.statusCode == 404 || http.statusCode == 0 {
                throw OllamaError.notRunning
            }
            throw OllamaError.badResponse
        }
        return try JSONDecoder().decode(OllamaTagsResponse.self, from: data).models
    }

    // Pull a model by name, delivering textual progress updates.
    // The Ollama API streams NDJSON lines with keys like status, total, completed.
    func pullModel(name: String, onProgress: @escaping (String) -> Void, onDone: @escaping () -> Void) async throws {
        let url = baseURL.appendingPathComponent("/api/pull")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.addValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(["name": name])

        let (bytes, resp) = try await session.bytes(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw OllamaError.badResponse
        }
        for try await line in bytes.lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            onProgress(trimmed)
        }
        onDone()
    }

    struct ChatMessage: Codable {
        enum Role: String, Codable { case system, user, assistant }
        let role: Role
        let content: String
    }

    // Non-streaming chat
    func chat(model: String, messages: [ChatMessage]) async throws -> String {
        struct Req: Codable { let model: String; let messages: [ChatMessage]; let stream: Bool }
        struct ChoiceMsg: Codable { let role: String; let content: String }
        struct Choice: Codable { let message: ChoiceMsg }
        struct Res: Codable { let message: ChoiceMsg?; let response: String?; let choices: [Choice]? }

        let url = baseURL.appendingPathComponent("/api/chat")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.addValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(Req(model: model, messages: messages, stream: false))

        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw OllamaError.badResponse
        }
        let decoded = try JSONDecoder().decode(Res.self, from: data)
        if let msg = decoded.message?.content { return msg }
        if let text = decoded.response { return text }
        if let c = decoded.choices?.first?.message.content { return c }
        throw OllamaError.badResponse
    }

    // Streaming chat. onToken is called with partial tokens; returns final string.
    func chatStream(model: String, messages: [ChatMessage], onToken: @escaping (String) -> Void) async throws -> String {
        struct Req: Codable { let model: String; let messages: [ChatMessage]; let stream: Bool }
        // Ollama streams NDJSON objects where each line includes fields like "message": {"content": "...partial..."}, "done": Bool
        struct StreamChunk: Codable { struct Msg: Codable { let role: String?; let content: String? }
            let message: Msg?; let done: Bool?; let response: String? }

        let url = baseURL.appendingPathComponent("/api/chat")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.addValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(Req(model: model, messages: messages, stream: true))

        let (bytes, resp) = try await session.bytes(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw OllamaError.badResponse
        }
        var final = ""
        for try await line in bytes.lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let data = trimmed.data(using: .utf8) {
                if let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data) {
                    if let piece = chunk.message?.content ?? chunk.response { onToken(piece); final += piece }
                    if chunk.done == true { break }
                }
            }
        }
        return final
    }
}
