import Foundation
import SwiftUI

@MainActor
class ConversationStore: ObservableObject {
    @Published var conversations: [Conversation] = []
    @Published var activeConversationID: UUID?
    @Published var isLoading: Bool = false

    private let saveURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("GrokChat", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("conversations.json")
    }()

    var activeConversation: Conversation? {
        conversations.first { $0.id == activeConversationID }
    }

    init() {
        load()
        if conversations.isEmpty {
            newConversation()
        } else {
            activeConversationID = conversations.first?.id
        }

        NotificationCenter.default.addObserver(forName: .newConversation, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.newConversation() }
        }
    }

    /// Returns the array index for a conversation by ID, or `nil`.
    func index(for id: UUID) -> Int? {
        conversations.firstIndex { $0.id == id }
    }

    func newConversation() {
        let conv = Conversation()
        conversations.insert(conv, at: 0)
        activeConversationID = conv.id
        save()
    }

    func selectConversation(_ id: UUID) {
        activeConversationID = id
    }

    func deleteConversation(_ id: UUID) {
        conversations.removeAll { $0.id == id }
        if activeConversationID == id {
            activeConversationID = conversations.first?.id
        }
        if conversations.isEmpty { newConversation() }
        save()
    }

    func addMessage(_ message: Message, to conversationID: UUID) {
        guard let idx = index(for: conversationID) else { return }
        conversations[idx].messages.append(message)
        conversations[idx].updatedAt = Date()
        if conversations[idx].title == "New conversation",
           message.role == .user,
           !message.content.isEmpty {
            conversations[idx].title = String(message.content.prefix(40))
        }
        let conv = conversations.remove(at: idx)
        conversations.insert(conv, at: 0)
        save()
    }

    func updateLastMessage(in conversationID: UUID, content: String, isStreaming: Bool) {
        guard let convIdx = index(for: conversationID),
              let msgIdx = conversations[convIdx].messages.indices.last else { return }
        conversations[convIdx].messages[msgIdx].content = content
        conversations[convIdx].messages[msgIdx].isStreaming = isStreaming
        if !isStreaming { save() }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(conversations)
            try data.write(to: saveURL, options: .atomic)
        } catch {
            print("Save error: \(error)")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: saveURL),
              let decoded = try? JSONDecoder().decode([Conversation].self, from: data) else { return }
        conversations = decoded
    }
}
