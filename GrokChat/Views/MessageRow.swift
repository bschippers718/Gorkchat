import SwiftUI
import AppKit

struct MessageRow: View {
    let message: Message
    let onEdit: (String) -> Void
    @State private var isHovered = false
    @State private var copied = false
    @State private var appeared = false
    @State private var isEditing = false
    @State private var editText = ""

    var isUser: Bool { message.role == .user }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if isUser { Spacer(minLength: 60) }

            if !isUser {
                GrokAvatar()
                    .padding(.top, 2)
                    .opacity(appeared ? 1 : 0)
                    .scaleEffect(appeared ? 1 : 0.7)
            }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 6) {
                if !isUser {
                    Text("Grok")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .opacity(appeared ? 1 : 0)
                }

                if isEditing {
                    EditBubble(text: $editText) {
                        isEditing = false
                        if !editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            onEdit(editText)
                        }
                    } onCancel: {
                        isEditing = false
                    }
                } else if message.content.isEmpty && message.isStreaming {
                    TypingIndicator()
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
                        .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: isUser ? .bottomTrailing : .bottomLeading)))
                } else {
                    MessageBubble(message: message, isUser: isUser)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 8)
                }

                // Action bar on hover
                if isHovered && !message.isStreaming && !message.content.isEmpty && !isEditing {
                    HStack(spacing: 4) {
                        CopyButton(content: message.content, copied: $copied)
                        if !isUser {
                            SpeakButton(message: message)
                        }
                        if isUser {
                            EditButton {
                                editText = message.content
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    isEditing = true
                                }
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: isUser ? .topTrailing : .topLeading)))
                }
            }

            if isUser {
                UserAvatar()
                    .padding(.top, 2)
                    .opacity(appeared ? 1 : 0)
                    .scaleEffect(appeared ? 1 : 0.7)
            }

            if !isUser { Spacer(minLength: 60) }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
        .onHover { hovered in
            withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) { isHovered = hovered }
        }
        .onAppear {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.75).delay(0.05)) { appeared = true }
        }
    }
}

// MARK: - Edit bubble

struct EditBubble: View {
    @Binding var text: String
    let onSubmit: () -> Void
    let onCancel: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            TextEditor(text: $text)
                .font(.system(size: 14))
                .focused($focused)
                .scrollContentBackground(.hidden)
                .padding(10)
                .frame(minHeight: 60, maxHeight: 200)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.accentColor.opacity(0.4), lineWidth: 1.5)
                )

            HStack(spacing: 8) {
                Button("Cancel") { onCancel() }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)

                Button("Send") { onSubmit() }
                    .buttonStyle(.borderedProminent)
                    .font(.system(size: 12, weight: .medium))
                    .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .frame(minWidth: 260)
        .onAppear { focused = true }
    }
}

// MARK: - Message bubble

struct MessageBubble: View {
    let message: Message
    let isUser: Bool
    @Environment(\.appTheme) var theme

    private func userAttributedString(_ text: String, color: NSColor, mono: Bool) -> NSAttributedString {
        let font = mono
            ? NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
            : NSFont.systemFont(ofSize: 14)
        return NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color
        ])
    }

    private var isGeneratedImage: Bool {
        !isUser && message.imageData != nil && message.content.hasPrefix("_Generated:")
    }

    var body: some View {
        VStack(alignment: isUser ? .trailing : .leading, spacing: 8) {
            if isGeneratedImage {
                GeneratedImageBubble(message: message)
            } else {
                // User-attached image preview
                if let imgData = message.imageData, let nsImage = NSImage(data: imgData) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 260, maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                if isUser {
                    if !message.content.isEmpty {
                        SelectableText(
                            attributedString: userAttributedString(
                                message.content,
                                color: NSColor(theme.userBubbleTextColor),
                                mono: theme.usesMonospacedBody
                            )
                        )
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(theme.userBubbleColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        MarkdownView(text: message.content)
                            .padding(.horizontal, 2)
                            .padding(theme.assistantBackground != nil ? 10 : 0)
                            .background {
                                if let bg = theme.assistantBackground {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(bg)
                                }
                            }
                        if message.isStreaming && !message.content.isEmpty {
                            StreamingCursor().padding(.top, 2)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Generated image bubble

struct GeneratedImageBubble: View {
    let message: Message
    @State private var isHovered = false
    @State private var appeared = false

    private var prompt: String {
        let raw = message.content
        guard raw.hasPrefix("_Generated: ") else { return "" }
        return String(raw.dropFirst("_Generated: ".count).dropLast())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let imgData = message.imageData, let nsImage = NSImage(data: imgData) {
                ZStack(alignment: .bottomTrailing) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 420, maxHeight: 420)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5)
                        )
                        .shadow(color: .black.opacity(0.12), radius: 12, x: 0, y: 4)
                        .scaleEffect(appeared ? 1 : 0.92)
                        .opacity(appeared ? 1 : 0)
                        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: appeared)

                    // Save button on hover
                    if isHovered {
                        Button {
                            saveImage(nsImage)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.down.circle.fill")
                                    .font(.system(size: 13))
                                Text("Save")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(10)
                        .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .bottomTrailing)))
                    }
                }
                .onHover { hovered in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) { isHovered = hovered }
                }
            }

            if !prompt.isEmpty {
                Text(prompt)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .italic()
            }
        }
        .onAppear { appeared = true }
    }

    private func saveImage(_ image: NSImage) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "grok-generated.png"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            if let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: url)
            }
        }
    }
}

// MARK: - Avatars

struct GrokAvatar: View {
    @State private var pulse = false
    var body: some View {
        ZStack {
            Circle().fill(Color.accentColor.opacity(0.12)).frame(width: 32, height: 32)
            Circle().fill(Color.accentColor.opacity(0.06)).frame(width: 32, height: 32)
                .scaleEffect(pulse ? 1.25 : 1).opacity(pulse ? 0 : 0.6)
            Image(systemName: "sparkles")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.accentColor)
        }
        .onAppear { withAnimation(.easeOut(duration: 1.2)) { pulse = true } }
    }
}

struct UserAvatar: View {
    var body: some View {
        ZStack {
            Circle().fill(Color.primary.opacity(0.08)).frame(width: 32, height: 32)
            Image(systemName: "person.fill").font(.system(size: 14)).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Action buttons

struct CopyButton: View {
    let content: String
    @Binding var copied: Bool
    @State private var isPressed = false

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { isPressed = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { isPressed = false }
            }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(content, forType: .string)
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { copied = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation { copied = false }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 11, weight: .medium))
                    .contentTransition(.symbolEffect(.replace.downUp.byLayer))
                Text(copied ? "Copied" : "Copy").font(.system(size: 11))
            }
            .foregroundStyle(copied ? Color.green : Color.secondary)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(.fill.tertiary, in: Capsule())
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.93 : 1)
    }
}

struct EditButton: View {
    let onTap: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                Image(systemName: "pencil").font(.system(size: 11, weight: .medium))
                Text("Edit").font(.system(size: 11))
            }
            .foregroundStyle(isHovered ? Color.accentColor : Color.secondary)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(.fill.tertiary, in: Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

struct SpeakButton: View {
    let message: Message
    @StateObject private var voice = VoiceManager.shared
    @State private var isHovered = false

    var isActive: Bool { voice.isSpeaking && voice.speakingMessageID == message.id }

    var body: some View {
        Button {
            voice.toggleSpeaking(message.content, messageID: message.id)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isActive ? "stop.circle" : "play.circle")
                    .font(.system(size: 11, weight: .medium))
                    .contentTransition(.symbolEffect(.replace.downUp))
                Text(isActive ? "Stop" : "Read")
                    .font(.system(size: 11))
            }
            .foregroundStyle(isActive ? Color.accentColor : (isHovered ? Color.accentColor : Color.secondary))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(isActive ? Color.accentColor.opacity(0.1) : Color.primary.opacity(0.05), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(isActive ? Color.accentColor.opacity(0.3) : .clear, lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isActive)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Streaming cursor

struct StreamingCursor: View {
    @State private var visible = true
    let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    var body: some View {
        RoundedRectangle(cornerRadius: 1).fill(Color.accentColor)
            .frame(width: 2, height: 15)
            .opacity(visible ? 1 : 0)
            .animation(.easeInOut(duration: 0.15), value: visible)
            .onReceive(timer) { _ in visible.toggle() }
    }
}

// MARK: - Typing indicator

struct TypingIndicator: View {
    @State private var phase: Int = 0
    let timer = Timer.publish(every: 0.38, on: .main, in: .common).autoconnect()
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { i in
                Circle().fill(Color.secondary).frame(width: 7, height: 7)
                    .scaleEffect(phase == i ? 1.2 : 0.85)
                    .opacity(phase == i ? 1.0 : 0.35)
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: phase)
            }
        }
        .onReceive(timer) { _ in phase = (phase + 1) % 3 }
    }
}
