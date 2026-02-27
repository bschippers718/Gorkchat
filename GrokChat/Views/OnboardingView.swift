import SwiftUI

struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("grokAPIKey") private var apiKey = ""
    @AppStorage("hasCompletedOnboarding") private var hasCompleted = false
    @State private var inputKey = ""
    @State private var showKey = false
    @State private var testStatus: TestStatus = .idle
    @State private var step = 0

    enum TestStatus { case idle, testing, success, failure(String) }

    var body: some View {
        VStack(spacing: 0) {
            // Hero
            VStack(spacing: 16) {
                ZStack {
                    Circle().fill(Color.accentColor.opacity(0.1)).frame(width: 80, height: 80)
                    Image(systemName: "sparkles")
                        .font(.system(size: 36, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                }
                .padding(.top, 32)

                Text("Welcome to GrokChat")
                    .font(.system(size: 22, weight: .bold))
                Text("Add your xAI API key to get started.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)

            Divider().padding(.top, 24)

            // Steps
            VStack(alignment: .leading, spacing: 20) {
                StepRow(number: "1", title: "Get your API key") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Sign in at console.x.ai, create a team, then go to API Keys.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        Button {
                            NSWorkspace.shared.open(URL(string: "https://console.x.ai")!)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.up.right.square")
                                Text("Open console.x.ai")
                            }
                            .font(.system(size: 13, weight: .medium))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                    }
                }

                StepRow(number: "2", title: "Paste your key below") {
                    HStack {
                        Group {
                            if showKey {
                                TextField("xai-...", text: $inputKey)
                            } else {
                                SecureField("xai-...", text: $inputKey)
                            }
                        }
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, design: .monospaced))

                        Button { showKey.toggle() } label: {
                            Image(systemName: showKey ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5)
                    )
                }

                StepRow(number: "3", title: "Test and connect") {
                    HStack(spacing: 10) {
                        Button {
                            testAndSave()
                        } label: {
                            HStack(spacing: 6) {
                                if case .testing = testStatus {
                                    ProgressView().scaleEffect(0.7).frame(width: 14, height: 14)
                                } else {
                                    Image(systemName: "bolt.fill")
                                }
                                Text("Test Connection")
                            }
                            .font(.system(size: 13, weight: .medium))
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(inputKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        statusView
                    }
                }
            }
            .padding(24)

            Divider()

            // Footer
            HStack {
                Button("Skip for now") {
                    hasCompleted = true
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .font(.system(size: 13))

                Spacer()

                if case .success = testStatus {
                    Button("Start chatting →") {
                        hasCompleted = true
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .font(.system(size: 13, weight: .semibold))
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(width: 460)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: testStatus == .idle)
    }

    @ViewBuilder
    var statusView: some View {
        switch testStatus {
        case .idle: EmptyView()
        case .testing: EmptyView()
        case .success:
            Label("Connected!", systemImage: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.green)
                .transition(.scale.combined(with: .opacity))
        case .failure(let msg):
            Label(msg, systemImage: "xmark.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.red)
                .lineLimit(2)
                .transition(.opacity)
        }
    }

    private func testAndSave() {
        let key = inputKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        testStatus = .testing
        UserDefaults.standard.set(key, forKey: "grokAPIKey")
        Task {
            do {
                let stream = try await GrokAPIService.shared.streamChat(
                    messages: [Message(role: .user, content: "Say \"ok\" only")]
                )
                var got = false
                for try await _ in stream { got = true; break }
                await MainActor.run {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                        testStatus = got ? .success : .failure("No response received")
                        if got { apiKey = key }
                    }
                }
            } catch {
                await MainActor.run {
                    withAnimation { testStatus = .failure(error.localizedDescription) }
                }
            }
        }
    }
}

struct StepRow<Content: View>: View {
    let number: String
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.12))
                    .frame(width: 26, height: 26)
                Text(number)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.accentColor)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                content
            }
        }
    }
}

extension OnboardingView.TestStatus: Equatable {
    static func == (lhs: OnboardingView.TestStatus, rhs: OnboardingView.TestStatus) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.testing, .testing), (.success, .success): return true
        case (.failure(let a), .failure(let b)): return a == b
        default: return false
        }
    }
}
