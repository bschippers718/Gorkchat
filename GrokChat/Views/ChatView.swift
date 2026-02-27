import SwiftUI
import AppKit

struct ChatView: View {
    @EnvironmentObject var store: ConversationStore
    @EnvironmentObject var skinStore: SkinStore
    @Environment(\.appTheme) var theme
    let conversation: Conversation
    @State private var inputText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var streamTask: Task<Void, Never>?
    @State private var pendingImage: NSImage?
    @FocusState private var inputFocused: Bool

    @StateObject private var voice = VoiceManager.shared
    @State private var isImageMode = false

    var body: some View {
        VStack(spacing: 0) {
            MessageListView(
                conversation: conversation,
                errorMessage: $errorMessage,
                isLoading: isLoading,
                onRegenerate: regenerateLastResponse,
                onEditMessage: editMessage,
                onSuggestion: { text in sendMessage(text: text) }
            )

            Divider()

            // Context badge row
            if pendingImage != nil || isImageMode {
                HStack(spacing: 5) {
                    if isImageMode {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 10))
                        Text("Image generation — using grok-imagine-image")
                    } else {
                        Image(systemName: "eye.fill")
                            .font(.system(size: 10))
                        Text("Vision — switching to grok-2-vision-1212")
                    }
                }
                .font(.system(size: 11))
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            InputBar(
                text: $inputText,
                pendingImage: $pendingImage,
                isImageMode: $isImageMode,
                isLoading: isLoading,
                isFocused: $inputFocused,
                onSend: sendMessage,
                onStop: stopGeneration
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background {
            if skinStore.activeSkin.hasBackground {
                Color.black.opacity(max(0, 1.0 - skinStore.activeSkin.chatOpacity) * 0.5)
            } else if let chatBg = theme.chatBackground {
                chatBg
            }
        }
        .onAppear { inputFocused = true }
        .onDisappear { stopGeneration() }
    }

    // MARK: - Send

    func sendMessage(text: String? = nil, imageData: Data? = nil) {
        let text = (text ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        let imgData = imageData ?? pendingImage?.tiffRepresentation.flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }
        guard !text.isEmpty || imgData != nil, !isLoading else { return }

        inputText = ""
        pendingImage = nil
        errorMessage = nil

        if isImageMode && imgData == nil {
            // Route to image generation API
            let userMsg = Message(role: .user, content: text)
            store.addMessage(userMsg, to: conversation.id)
            let placeholder = Message(role: .assistant, content: "", isStreaming: true)
            store.addMessage(placeholder, to: conversation.id)
            runImageGeneration(prompt: text, convID: conversation.id)
            return
        }

        let userMsg = Message(role: .user, content: text, imageData: imgData)
        store.addMessage(userMsg, to: conversation.id)

        let assistantMsg = Message(role: .assistant, content: "", isStreaming: true)
        store.addMessage(assistantMsg, to: conversation.id)

        runStream(convID: conversation.id)
    }

    // MARK: - Image generation runner

    private func runImageGeneration(prompt: String, convID: UUID) {
        isLoading = true
        streamTask = Task {
            do {
                let imageData = try await GrokAPIService.shared.generateImage(prompt: prompt)
                if let idx = store.index(for: convID) {
                    store.conversations[idx].messages.removeAll { $0.isStreaming }
                    store.conversations[idx].messages.append(
                        Message(role: .assistant, content: "_Generated: \(prompt)_", imageData: imageData)
                    )
                }
                isLoading = false
            } catch {
                if let idx = store.index(for: convID) {
                    store.conversations[idx].messages.removeAll { $0.isStreaming }
                }
                errorMessage = error.localizedDescription
                isLoading = false
            }
        }
    }

    // MARK: - Regenerate

    func regenerateLastResponse() {
        guard !isLoading, let idx = store.index(for: conversation.id) else { return }

        if store.conversations[idx].messages.last?.role == .assistant {
            store.conversations[idx].messages.removeLast()
        }
        store.conversations[idx].messages.append(
            Message(role: .assistant, content: "", isStreaming: true)
        )
        runStream(convID: conversation.id)
    }

    // MARK: - Edit message

    func editMessage(_ message: Message, newContent: String) {
        guard let convIdx = store.index(for: conversation.id),
              let msgIdx = store.conversations[convIdx].messages.firstIndex(where: { $0.id == message.id })
        else { return }

        store.conversations[convIdx].messages = Array(store.conversations[convIdx].messages.prefix(msgIdx))
        sendMessage(text: newContent, imageData: message.imageData)
    }

    // MARK: - Stop

    func stopGeneration() {
        streamTask?.cancel()
        streamTask = nil
        guard isLoading else { return }
        if let idx = store.index(for: conversation.id),
           let lastIdx = store.conversations[idx].messages.indices.last,
           store.conversations[idx].messages[lastIdx].isStreaming {
            store.conversations[idx].messages[lastIdx].isStreaming = false
        }
        isLoading = false
    }

    // MARK: - Core stream runner

    private func runStream(convID: UUID) {
        isLoading = true
        streamTask = Task {
            var accumulated = ""
            do {
                guard let idx = store.index(for: convID) else { return }
                let toSend = store.conversations[idx].messages
                    .filter { !($0.isStreaming && $0.content.isEmpty) }

                let stream = try await GrokAPIService.shared.streamChat(messages: toSend)
                for try await delta in stream {
                    if Task.isCancelled { break }
                    accumulated += delta
                    store.updateLastMessage(in: convID, content: accumulated, isStreaming: true)
                }
                store.updateLastMessage(in: convID, content: accumulated, isStreaming: false)
                isLoading = false

                if voice.autoReadResponses && !accumulated.isEmpty,
                   let idx = store.index(for: convID) {
                    voice.speak(accumulated, messageID: store.conversations[idx].messages.last?.id)
                }
            } catch is CancellationError {
                store.updateLastMessage(in: convID, content: accumulated, isStreaming: false)
                isLoading = false
            } catch {
                if accumulated.isEmpty {
                    if let idx = store.index(for: convID) {
                        store.conversations[idx].messages.removeAll { $0.isStreaming }
                    }
                } else {
                    store.updateLastMessage(in: convID, content: accumulated, isStreaming: false)
                }
                errorMessage = error.localizedDescription
                isLoading = false
            }
        }
    }
}

// MARK: - Message list

struct MessageListView: View {
    @EnvironmentObject var store: ConversationStore
    let conversation: Conversation
    @Binding var errorMessage: String?
    let isLoading: Bool
    let onRegenerate: () -> Void
    let onEditMessage: (Message, String) -> Void
    let onSuggestion: (String) -> Void

    @State private var userScrolledAway = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    if conversation.messages.isEmpty {
                        WelcomeView(onSelect: onSuggestion)
                            .padding(.top, 80)
                    } else {
                        ForEach(conversation.messages) { message in
                            MessageRow(
                                message: message,
                                onEdit: { newContent in onEditMessage(message, newContent) }
                            )
                            .id(message.id)
                        }

                        if let last = conversation.messages.last,
                           last.role == .assistant,
                           !last.isStreaming,
                           !last.content.isEmpty {
                            RegenerateButton(action: onRegenerate)
                                .padding(.top, 4)
                                .padding(.bottom, 8)
                                .padding(.leading, 64)
                                .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
                        }
                    }

                    if let error = errorMessage {
                        ErrorBanner(message: error) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                errorMessage = nil
                            }
                        }
                        .padding()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.vertical, 16)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: conversation.messages.count)
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentSize.height - geometry.visibleRect.maxY > 50
            } action: { _, isScrolledAway in
                userScrolledAway = isScrolledAway
            }
            .onChange(of: conversation.messages.count) { _, _ in
                userScrolledAway = false
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: conversation.messages.last?.content) { _, _ in
                if !userScrolledAway {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
        }
    }
}

// MARK: - Regenerate button

struct RegenerateButton: View {
    let action: () -> Void
    @State private var isHovered = false
    @State private var isPressed = false

    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { isPressed = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation { isPressed = false }
            }
            action()
        }) {
            HStack(spacing: 5) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .medium))
                Text("Regenerate")
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(isHovered ? Color.accentColor : Color.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isHovered ? Color.accentColor.opacity(0.08) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(isHovered ? Color.accentColor.opacity(0.25) : Color(nsColor: .separatorColor), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.93 : 1)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Error banner

struct ErrorBanner: View {
    let message: String
    let onDismiss: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .symbolEffect(.bounce, value: message)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            Spacer()
            Button("Dismiss", action: onDismiss)
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .font(.system(size: 13, weight: .medium))
                .scaleEffect(isHovered ? 1.05 : 1)
                .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
                .onHover { isHovered = $0 }
        }
        .padding()
        .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.2), lineWidth: 1)
        )
    }
}

// MARK: - Welcome view

struct WelcomeView: View {
    let onSelect: (String) -> Void
    @State private var iconAppeared = false
    @State private var titleAppeared = false
    @State private var chipsAppeared = false

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle().fill(Color.accentColor.opacity(0.08)).frame(width: 80, height: 80)
                Circle()
                    .fill(Color.accentColor.opacity(0.05)).frame(width: 80, height: 80)
                    .scaleEffect(iconAppeared ? 1.3 : 1).opacity(iconAppeared ? 0 : 0.6)
                    .animation(.easeOut(duration: 1.4).delay(0.3), value: iconAppeared)
                Image(systemName: "sparkles")
                    .font(.system(size: 34, weight: .medium)).foregroundStyle(Color.accentColor)
                    .scaleEffect(iconAppeared ? 1 : 0.5).opacity(iconAppeared ? 1 : 0)
                    .animation(.spring(response: 0.5, dampingFraction: 0.65).delay(0.1), value: iconAppeared)
            }

            VStack(spacing: 8) {
                Text("How can Grok help?")
                    .font(.system(size: 24, weight: .semibold))
                    .opacity(titleAppeared ? 1 : 0).offset(y: titleAppeared ? 0 : 8)
                    .animation(.spring(response: 0.45, dampingFraction: 0.8).delay(0.2), value: titleAppeared)
                Text("Ask anything — Grok is here to think with you.")
                    .font(.system(size: 15)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .opacity(titleAppeared ? 1 : 0).offset(y: titleAppeared ? 0 : 6)
                    .animation(.spring(response: 0.45, dampingFraction: 0.8).delay(0.28), value: titleAppeared)
            }

            HStack(spacing: 10) {
                ForEach(Array(["Explain quantum computing", "Write a Python script", "Help me brainstorm"].enumerated()), id: \.offset) { i, label in
                    SuggestionChip(label, onSelect: onSelect)
                        .opacity(chipsAppeared ? 1 : 0).offset(y: chipsAppeared ? 0 : 10)
                        .animation(.spring(response: 0.4, dampingFraction: 0.75).delay(0.35 + Double(i) * 0.07), value: chipsAppeared)
                }
            }
        }
        .frame(maxWidth: 520).padding()
        .onAppear { iconAppeared = true; titleAppeared = true; chipsAppeared = true }
    }
}

struct SuggestionChip: View {
    let text: String
    let onSelect: (String) -> Void
    @State private var isHovered = false
    @State private var isPressed = false

    init(_ text: String, onSelect: @escaping (String) -> Void) {
        self.text = text
        self.onSelect = onSelect
    }

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 13).padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(isHovered ? Color.accentColor.opacity(0.1) : Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(isHovered ? 0.06 : 0.03), radius: isHovered ? 6 : 3, x: 0, y: 2)
            )
            .overlay(Capsule(style: .continuous)
                .strokeBorder(isHovered ? Color.accentColor.opacity(0.3) : Color(nsColor: .separatorColor), lineWidth: 0.5))
            .foregroundStyle(isHovered ? Color.accentColor : Color.secondary)
            .scaleEffect(isPressed ? 0.95 : (isHovered ? 1.02 : 1))
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isHovered)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: isPressed)
            .onHover { isHovered = $0 }
            .onTapGesture {
                withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { isPressed = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { isPressed = false }
                    onSelect(text)
                }
            }
    }
}
