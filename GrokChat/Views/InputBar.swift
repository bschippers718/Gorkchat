import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct InputBar: View {
    @Binding var text: String
    @Binding var pendingImage: NSImage?
    @Binding var isImageMode: Bool
    let isLoading: Bool
    var isFocused: FocusState<Bool>.Binding
    let onSend: (String?, Data?) -> Void
    let onStop: () -> Void

    @Environment(\.appTheme) var theme
    @StateObject private var voice = VoiceManager.shared
    @State private var isFocusedLocal = false
    @State private var isDroppingImage = false

    var canSend: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || pendingImage != nil }
    var placeholder: String { isImageMode ? "Describe an image to generate..." : "Message Grok..." }

    var body: some View {
        VStack(spacing: 8) {
            // Image preview strip
            if let img = pendingImage {
                ImagePreviewStrip(image: img) { pendingImage = nil }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(alignment: .bottom, spacing: 8) {
                // Image attach button (hidden in image-gen mode since no upload needed)
                if !isImageMode {
                    Button {
                        pickImage()
                    } label: {
                        Image(systemName: "photo.on.rectangle")
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                            .frame(width: 32, height: 32)
                            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Attach image (or drag & drop)")
                }

                // Image generation toggle (wand button)
                ImageModeButton(isActive: $isImageMode)

                // Mic button
                MicButton(text: $text)

                // Text input
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .foregroundStyle(.tertiary)
                            .font(.system(size: 14))
                            .padding(.leading, 4)
                            .padding(.top, 1)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                            .animation(.easeInOut(duration: 0.2), value: isImageMode)
                    }
                    GrowingTextEditor(
                        text: $text,
                        onFocusChange: { focused in
                            withAnimation(.easeInOut(duration: 0.2)) { isFocusedLocal = focused }
                        },
                        onSubmit: {
                            if !isLoading { onSend(nil, nil) }
                        }
                    )
                    .focused(isFocused)
                    .frame(minHeight: 22, maxHeight: 160)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    isDroppingImage
                        ? Color.accentColor.opacity(0.08)
                        : theme.inputBackground,
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            isDroppingImage
                                ? Color.accentColor.opacity(0.6)
                                : (isFocusedLocal ? Color.accentColor.opacity(0.5) : Color(nsColor: .separatorColor)),
                            lineWidth: isDroppingImage ? 2 : (isFocusedLocal ? 1.5 : 0.5)
                        )
                )
                .shadow(color: isFocusedLocal ? Color.accentColor.opacity(0.08) : .clear, radius: 6)
                .animation(.easeInOut(duration: 0.2), value: isFocusedLocal)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDroppingImage)
                .onDrop(of: [.image, .png, .jpeg, .fileURL], isTargeted: $isDroppingImage) { providers in
                    handleDrop(providers)
                }

                SendButton(isLoading: isLoading, canSend: canSend, onTap: {
                    if isLoading { onStop() } else { onSend(nil, nil) }
                })
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: pendingImage != nil)
        // Mirror live transcription into the text field
        .onChange(of: voice.transcribedText) { _, newValue in
            if voice.isListening && !newValue.isEmpty {
                text = newValue
            }
        }
    }

    private func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .png, .jpeg, .gif, .webP]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.begin { response in
            if response == .OK, let url = panel.url,
               let img = NSImage(contentsOf: url) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    pendingImage = img
                }
            }
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    if let data = data, let img = NSImage(data: data) {
                        DispatchQueue.main.async {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                pendingImage = img
                            }
                        }
                    }
                }
                return true
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
                    if let data = item as? Data,
                       let url = URL(dataRepresentation: data, relativeTo: nil),
                       let img = NSImage(contentsOf: url) {
                        DispatchQueue.main.async {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                pendingImage = img
                            }
                        }
                    }
                }
                return true
            }
        }
        return false
    }
}

// MARK: - Image preview strip

struct ImagePreviewStrip: View {
    let image: NSImage
    let onRemove: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack {
            // Use overlay instead of ZStack so the button isn't clipped
            Image(nsImage: image)
                .resizable().scaledToFill()
                .frame(width: 68, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
                .overlay(alignment: .topTrailing) {
                    Button(action: onRemove) {
                        ZStack {
                            Circle()
                                .fill(Color.black.opacity(0.55))
                                .frame(width: 20, height: 20)
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .buttonStyle(.plain)
                    .offset(x: 8, y: -8)
                    // Expand hit area so it's easy to tap
                    .contentShape(Rectangle().size(CGSize(width: 36, height: 36)).offset(x: -4, y: 4))
                }
                .scaleEffect(isHovered ? 1.03 : 1)
                .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
                .onHover { isHovered = $0 }

            Spacer()
        }
        .padding(.leading, 44)
        .padding(.top, 4)
    }
}

// MARK: - Send button

private struct SendButton: View {
    let isLoading: Bool
    let canSend: Bool
    let onTap: () -> Void
    @State private var isPressed = false
    @State private var isHovered = false
    @State private var appeared = false

    var isEnabled: Bool { isLoading || canSend }

    var body: some View {
        Button(action: {
            guard isEnabled else { return }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.55)) { isPressed = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { isPressed = false }
            }
            onTap()
        }) {
            ZStack {
                Circle()
                    .fill(isEnabled
                          ? (isHovered ? Color.accentColor.opacity(0.88) : Color.accentColor)
                          : Color(nsColor: .controlColor))
                    .frame(width: 36, height: 36)
                    .shadow(color: isEnabled ? Color.accentColor.opacity(isHovered ? 0.45 : 0.25) : .clear,
                            radius: isHovered ? 10 : 5, x: 0, y: isHovered ? 3 : 1)

                Image(systemName: isLoading ? "stop.fill" : "arrow.up")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(isEnabled ? .white : Color.secondary.opacity(0.5))
                    .contentTransition(.symbolEffect(.replace.downUp))
                    .rotationEffect(.degrees(appeared ? 0 : -180))
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.86 : (isHovered && isEnabled ? 1.08 : 1))
        .animation(.spring(response: 0.28, dampingFraction: 0.6), value: isPressed)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isHovered)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: isEnabled)
        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: isLoading)
        .onHover { isHovered = $0 }
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.65).delay(0.15)) { appeared = true }
        }
    }
}

// MARK: - Growing text editor

struct GrowingTextEditor: NSViewRepresentable {
    @Binding var text: String
    let onFocusChange: (Bool) -> Void
    let onSubmit: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.font = .systemFont(ofSize: 14)
        textView.backgroundColor = .clear
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 0, height: 0)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let textView = scrollView.documentView as! NSTextView
        guard textView.string != text else { return }
        // Replace via textStorage so it works even when the view is first responder
        let selectedRange = textView.selectedRange()
        textView.textStorage?.beginEditing()
        textView.textStorage?.replaceCharacters(
            in: NSRange(location: 0, length: textView.string.utf16.count),
            with: NSAttributedString(string: text, attributes: [
                .font: NSFont.systemFont(ofSize: 14),
                .foregroundColor: NSColor.labelColor
            ])
        )
        textView.textStorage?.endEditing()
        // Restore cursor to end (natural after dictation)
        let newLen = (text as NSString).length
        textView.setSelectedRange(NSRange(location: min(selectedRange.location, newLen), length: 0))
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: GrowingTextEditor
        weak var textView: NSTextView?
        init(_ parent: GrowingTextEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
        }
        func textDidBeginEditing(_ notification: Notification) { parent.onFocusChange(true) }
        func textDidEndEditing(_ notification: Notification) { parent.onFocusChange(false) }
        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                if !NSEvent.modifierFlags.contains(.shift) { parent.onSubmit(); return true }
            }
            return false
        }
    }
}

// MARK: - Image mode (generate) button

struct ImageModeButton: View {
    @Binding var isActive: Bool
    @State private var isHovered = false
    @State private var isPressed = false

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                isPressed = true
                isActive.toggle()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.65)) { isPressed = false }
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isActive
                          ? Color.purple.opacity(0.15)
                          : (isHovered ? Color.primary.opacity(0.07) : Color.primary.opacity(0.06)))
                    .frame(width: 32, height: 32)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(isActive ? Color.purple.opacity(0.5) : .clear, lineWidth: 1)
                    )

                Image(systemName: "wand.and.stars")
                    .font(.system(size: 14))
                    .foregroundStyle(isActive ? Color.purple : (isHovered ? Color.primary : Color.secondary))
                    .symbolEffect(.bounce, value: isActive)
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.88 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isActive)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
        .onHover { isHovered = $0 }
        .help(isActive ? "Image generation ON — tap to switch back to chat" : "Generate an image with Grok Imagine")
    }
}

// MARK: - Mic button

struct MicButton: View {
    @Binding var text: String
    @StateObject private var voice = VoiceManager.shared
    @State private var isHovered = false
    @State private var isPressed = false

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { isPressed = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.65)) { isPressed = false }
            }
            voice.startListening()
        } label: {
            ZStack {
                // Background
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(voice.isListening
                          ? Color.red.opacity(0.12)
                          : (isHovered ? Color.primary.opacity(0.07) : Color.primary.opacity(0.06)))
                    .frame(width: 32, height: 32)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(voice.isListening ? Color.red.opacity(0.4) : .clear, lineWidth: 1)
                    )

                if voice.isListening {
                    WaveformView(level: voice.audioLevel)
                        .frame(width: 20, height: 14)
                } else {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(isHovered ? Color.primary : Color.secondary)
                }
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.88 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: voice.isListening)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
        .onHover { isHovered = $0 }
        .help(voice.isListening ? "Tap to stop recording" : "Speak your message (tap to record)")
    }
}

// MARK: - Waveform animation

struct WaveformView: View {
    let level: Float
    private let barCount = 5

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(0..<barCount, id: \.self) { i in
                WaveBar(level: level, index: i, total: barCount)
            }
        }
    }
}

struct WaveBar: View {
    let level: Float
    let index: Int
    let total: Int
    @State private var phase: Double = 0
    let timer = Timer.publish(every: 0.08, on: .main, in: .common).autoconnect()

    var body: some View {
        let center = Double(total - 1) / 2
        let distance = abs(Double(index) - center) / center
        let base = 0.25 + (1.0 - distance) * 0.5
        let animated = base + Double(level) * 0.8 * sin(phase + Double(index) * 0.9)
        let height = max(3, min(14, animated * 14))

        RoundedRectangle(cornerRadius: 2)
            .fill(Color.red.opacity(0.75))
            .frame(width: 3, height: height)
            .animation(.easeInOut(duration: 0.08), value: height)
            .onReceive(timer) { _ in
                phase += 0.35
            }
    }
}
