import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appTheme: AppTheme
    @EnvironmentObject var skinStore: SkinStore
    @AppStorage("grokAPIKey") private var apiKey = ""
    @AppStorage("grokModel") private var selectedModel = "grok-4-1-fast-non-reasoning"
    @State private var showKey = false
    @State private var testStatus: TestStatus = .idle
    @State private var selectedTab: SettingsTab = .general

    enum TestStatus { case idle, testing, success, failure(String) }
    enum SettingsTab: String, CaseIterable {
        case general, appearance, voice
        var label: String {
            switch self {
            case .general:    return "General"
            case .appearance: return "Appearance"
            case .voice:      return "Voice"
            }
        }
        var icon: String {
            switch self {
            case .general:    return "gear"
            case .appearance: return "paintpalette"
            case .voice:      return "waveform"
            }
        }
    }

    let models: [(id: String, label: String, group: String)] = [
        // Grok 4 family
        ("grok-4-1-fast-reasoning",     "grok-4-1-fast-reasoning — 2M ctx · reasoning",     "Grok 4"),
        ("grok-4-1-fast-non-reasoning", "grok-4-1-fast-non-reasoning — 2M ctx · fast",      "Grok 4"),
        ("grok-4-fast-reasoning",       "grok-4-fast-reasoning — 2M ctx · reasoning",       "Grok 4"),
        ("grok-4-fast-non-reasoning",   "grok-4-fast-non-reasoning — 2M ctx · fast",        "Grok 4"),
        ("grok-4-0709",                 "grok-4-0709 — 256k ctx · highest quality",         "Grok 4"),
        ("grok-code-fast-1",            "grok-code-fast-1 — 256k ctx · coding",             "Grok 4"),
        // Grok 3 family
        ("grok-3",                      "grok-3 — 131k ctx · most capable",                 "Grok 3"),
        ("grok-3-mini",                 "grok-3-mini — 131k ctx · fast reasoning",          "Grok 3"),
        // Vision
        ("grok-2-vision-1212",          "grok-2-vision-1212 — auto-selected for images",    "Vision"),
    ]

    var voiceRateLabel: String {
        let r = VoiceManager.shared.voiceRate
        if r < 0.42 { return "Slow" }
        if r < 0.56 { return "Normal" }
        return "Fast"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Settings")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(20)

            // Tab bar
            HStack(spacing: 0) {
                ForEach(SettingsTab.allCases, id: \.self) { tab in
                    SettingsTabButton(
                        tab: tab,
                        isSelected: selectedTab == tab
                    ) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            selectedTab = tab
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 4)

            Divider()

            // Tab content
            Group {
                switch selectedTab {
                case .general:    generalTab
                case .appearance: AppearanceView().environmentObject(skinStore)
                case .voice:      voiceTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 440, height: 580)
        .background(.background)
    }

    // MARK: - General tab

    private var generalTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // API Key
                VStack(alignment: .leading, spacing: 10) {
                    Label("xAI API Key", systemImage: "key.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack {
                        Group {
                            if showKey {
                                TextField("xai-...", text: $apiKey)
                            } else {
                                SecureField("xai-...", text: $apiKey)
                            }
                        }
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, design: .monospaced))

                        Button {
                            showKey.toggle()
                        } label: {
                            Image(systemName: showKey ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 8))

                    HStack(spacing: 8) {
                        Button("Test Connection") { testConnection() }
                            .disabled(apiKey.isEmpty)

                        switch testStatus {
                        case .idle: EmptyView()
                        case .testing:
                            ProgressView().scaleEffect(0.7)
                            Text("Testing...").font(.system(size: 12)).foregroundStyle(.secondary)
                        case .success:
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            Text("Connected!").font(.system(size: 12)).foregroundStyle(.green)
                        case .failure(let msg):
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                            Text(msg).font(.system(size: 12)).foregroundStyle(.red).lineLimit(1)
                        }
                    }

                    Link("Get your API key at console.x.ai", destination: URL(string: "https://console.x.ai")!)
                        .font(.system(size: 12))
                }

                Divider()

                // Model
                VStack(alignment: .leading, spacing: 10) {
                    Label("Model", systemImage: "cpu")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    Picker("", selection: $selectedModel) {
                        ForEach(["Grok 4", "Grok 3", "Vision"], id: \.self) { group in
                            let groupModels = models.filter { $0.group == group }
                            Section(group) {
                                ForEach(groupModels, id: \.id) { model in
                                    Text(model.label).tag(model.id)
                                }
                            }
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text("Vision model is auto-selected when you attach an image.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Divider()

                // Theme
                VStack(alignment: .leading, spacing: 12) {
                    Label("Theme", systemImage: "circle.lefthalf.filled")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        ForEach(ThemeDefinition.all, id: \.id) { t in
                            ThemeCard(theme: t, isSelected: appTheme.themeID == t.id) {
                                withAnimation(.easeInOut(duration: 0.3)) { appTheme.themeID = t.id }
                            }
                        }
                    }
                }

                Divider()

                // About
                VStack(alignment: .leading, spacing: 6) {
                    Label("About", systemImage: "info.circle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("GrokChat — An unofficial macOS client for xAI's Grok.")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                    Text("Global hotkey: ⌥ Space to show/hide")
                        .font(.system(size: 12)).foregroundStyle(.tertiary)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Voice tab

    private var voiceTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Toggle("Auto-read Grok responses aloud", isOn: Binding(
                    get: { VoiceManager.shared.autoReadResponses },
                    set: { VoiceManager.shared.autoReadResponses = $0 }
                ))
                .font(.system(size: 13))

                HStack {
                    Text("Speed").font(.system(size: 12)).foregroundStyle(.secondary).frame(width: 44, alignment: .leading)
                    Slider(value: Binding(
                        get: { VoiceManager.shared.voiceRate },
                        set: { VoiceManager.shared.voiceRate = $0 }
                    ), in: 0.3...0.7)
                    .tint(Color.accentColor)
                    Text(voiceRateLabel).font(.system(size: 11)).foregroundStyle(.tertiary).frame(width: 36)
                }

                HStack {
                    Text("Pitch").font(.system(size: 12)).foregroundStyle(.secondary).frame(width: 44, alignment: .leading)
                    Slider(value: Binding(
                        get: { VoiceManager.shared.voicePitch },
                        set: { VoiceManager.shared.voicePitch = $0 }
                    ), in: 0.75...1.5)
                    .tint(Color.accentColor)
                }

                Button("Test Voice") {
                    VoiceManager.shared.speak("Hey there, I'm Grok. How can I help you today?")
                }
                .font(.system(size: 12))
            }
            .padding(20)
        }
    }

    private func testConnection() {
        testStatus = .testing
        Task {
            do {
                UserDefaults.standard.set(apiKey, forKey: "grokAPIKey")
                let stream = try await GrokAPIService.shared.streamChat(
                    messages: [Message(role: .user, content: "Say \"ok\" only")]
                )
                var got = false
                for try await _ in stream { got = true; break }
                await MainActor.run {
                    testStatus = got ? .success : .failure("No response")
                }
            } catch {
                await MainActor.run {
                    testStatus = .failure(error.localizedDescription)
                }
            }
        }
    }
}

// MARK: - Settings tab button

private struct SettingsTabButton: View {
    let tab: SettingsView.SettingsTab
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: tab.icon)
                    .font(.system(size: 18))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                Text(tab.label)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.1) : (isHovered ? Color.primary.opacity(0.04) : .clear))
            )
            .overlay(alignment: .bottom) {
                if isSelected {
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: 24, height: 2.5)
                        .offset(y: 4)
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Theme card

private struct ThemeCard: View {
    let theme: ThemeDefinition
    let isSelected: Bool
    let onTap: () -> Void
    @State private var isHovered = false

    var cardBg: Color {
        switch theme.id {
        case "dark":      return Color(red: 0.09, green: 0.09, blue: 0.11)
        case "cyberpunk": return Color(red: 0.04, green: 0.04, blue: 0.06)
        default:          return Color(nsColor: .controlBackgroundColor)
        }
    }

    var bubbleColor: Color {
        theme.userBubbleColor
    }

    var textColor: Color {
        switch theme.id {
        case "dark", "cyberpunk": return .white
        default: return Color(nsColor: .labelColor)
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            // Mini preview
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(cardBg)
                    .frame(height: 64)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                isSelected ? theme.accentColor : Color(nsColor: .separatorColor),
                                lineWidth: isSelected ? 2 : 0.5
                            )
                    )

                VStack(spacing: 5) {
                    // Simulated assistant bubble
                    HStack {
                        RoundedRectangle(cornerRadius: 4).fill(theme.accentColor.opacity(0.25))
                            .frame(width: 44, height: 7)
                        Spacer()
                    }
                    // Simulated user bubble
                    HStack {
                        Spacer()
                        RoundedRectangle(cornerRadius: 4).fill(bubbleColor)
                            .frame(width: 32, height: 7)
                    }
                }
                .padding(.horizontal, 10)

                if isSelected {
                    VStack {
                        HStack {
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(theme.accentColor)
                                .padding(4)
                        }
                        Spacer()
                    }
                }
            }
            .frame(maxWidth: .infinity)

            Text(theme.displayName)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? theme.accentColor : Color.secondary)
        }
        .scaleEffect(isHovered ? 1.03 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isHovered)
        .onHover { isHovered = $0 }
        .onTapGesture { onTap() }
    }
}
