import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: ConversationStore
    @EnvironmentObject var appTheme: AppTheme
    @EnvironmentObject var skinStore: SkinStore
    @Environment(\.appTheme) var theme
    @StateObject private var windowManager = WindowManager.shared
    @AppStorage("grokAPIKey") private var apiKey = ""
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var showSettings = false
    @State private var showOnboarding = false
    @State private var showCommandPalette = false
    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 300)
        } detail: {
            if let conv = store.activeConversation {
                ChatView(conversation: conv)
                    .id(conv.id)
            } else {
                EmptyStateView()
            }
        }
        .navigationSplitViewStyle(.balanced)
        .background {
            AppBackground()
                .ignoresSafeArea()
            if windowManager.isFloating {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { store.newConversation() } label: {
                    Image(systemName: "square.and.pencil")
                }
                .help("New Conversation (⌘N)")
            }
            ToolbarItem(placement: .primaryAction) {
                Button { showSettings = true } label: {
                    Image(systemName: "gear")
                }
                .help("Settings (⌘,)")
            }
            ToolbarItem(placement: .primaryAction) {
                FloatToggleButton()
            }
            // Opacity slider — only visible when floating, sits right after the float button
            if windowManager.isFloating {
                ToolbarItem(placement: .primaryAction) {
                    FloatOpacityControl()
                        .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .trailing)))
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(appTheme)
                .environmentObject(skinStore)
                .environment(\.appTheme, appTheme.current)
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView()
                .environmentObject(appTheme)
                .environmentObject(skinStore)
                .environment(\.appTheme, appTheme.current)
        }
        .overlay {
            if showCommandPalette {
                Color.black.opacity(0.25)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            showCommandPalette = false
                        }
                    }
                    .transition(.opacity)

                VStack {
                    CommandPalette(isShowing: $showCommandPalette)
                        .padding(.top, 80)
                    Spacer()
                }
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.95, anchor: .top).combined(with: .opacity),
                    removal: .scale(scale: 0.95, anchor: .top).combined(with: .opacity)
                ))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: showCommandPalette)
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: windowManager.isFloating)
        .frame(minWidth: 700, minHeight: 500)
        .tint(theme.accentColor)
        .preferredColorScheme(theme.colorScheme)
        .background(theme.windowBackground ?? Color.clear)
        .animation(.easeInOut(duration: 0.3), value: appTheme.themeID)
        .onAppear {
            if apiKey.isEmpty && !hasCompletedOnboarding {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showOnboarding = true }
            }
            // Auto-collapse sidebar when floating
            if windowManager.isFloating {
                columnVisibility = .detailOnly
            }
        }
        .onChange(of: windowManager.isFloating) { _, floating in
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                columnVisibility = floating ? .detailOnly : .automatic
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openSettings)) { _ in
            showSettings = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .openCommandPalette)) { _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                showCommandPalette = true
            }
        }
    }
}

// MARK: - Float toggle button

struct FloatToggleButton: View {
    @ObservedObject private var windowManager = WindowManager.shared
    @State private var isHovered = false

    var body: some View {
        Button {
            windowManager.toggle()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(windowManager.isFloating
                          ? Color.accentColor.opacity(0.15)
                          : Color.clear)
                    .frame(width: 28, height: 22)

                Image(systemName: windowManager.isFloating ? "square.stack.fill" : "square.stack")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(windowManager.isFloating ? Color.accentColor : Color.primary.opacity(0.6))
                    .symbolEffect(.bounce, value: windowManager.isFloating)
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isHovered ? 1.08 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isHovered)
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: windowManager.isFloating)
        .onHover { isHovered = $0 }
        .help(windowManager.isFloating ? "Exit float mode" : "Float mode — always on top, blends into background")
    }
}

// MARK: - Float opacity control (inline toolbar item)

struct FloatOpacityControl: View {
    @ObservedObject private var windowManager = WindowManager.shared

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "sun.min")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            Slider(value: $windowManager.floatOpacity, in: 0.25...1.0)
                .frame(width: 80)
                .tint(Color.accentColor)

            Image(systemName: "sun.max")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .help("Adjust float-mode opacity")
    }
}
