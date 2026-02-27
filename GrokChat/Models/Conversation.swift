import Foundation

struct Conversation: Identifiable, Codable {
    let id: UUID
    var title: String
    var messages: [Message]
    let createdAt: Date
    var updatedAt: Date

    init(id: UUID = UUID(), title: String = "New conversation", messages: [Message] = [], createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.messages = messages
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }

    var lastMessage: Message? { messages.last }

    var preview: String {
        messages.last(where: { $0.role == .assistant || $0.role == .user })?.content
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix(80)
            .description ?? "No messages yet"
    }
}
