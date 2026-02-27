import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var store: ConversationStore
    @EnvironmentObject var appTheme: AppTheme
    @EnvironmentObject var skinStore: SkinStore
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color.accentColor)
                Text("GrokChat")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            Button {
                NSApp.activate(ignoringOtherApps: true)
                if let window = NSApp.windows.first(where: { $0.canBecomeMain && !$0.isKind(of: NSPanel.self) }) {
                    window.makeKeyAndOrderFront(nil)
                }
            } label: {
                Label("Open GrokChat", systemImage: "arrow.up.left.and.arrow.down.right")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Button {
                NSApp.activate(ignoringOtherApps: true)
                store.newConversation()
                if let window = NSApp.windows.first(where: { $0.canBecomeMain && !$0.isKind(of: NSPanel.self) }) {
                    window.makeKeyAndOrderFront(nil)
                }
            } label: {
                Label("New Conversation", systemImage: "square.and.pencil")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Divider()
                .padding(.vertical, 4)

            Button {
                showSettings = true
                NSApp.activate(ignoringOtherApps: true)
            } label: {
                Label("Settings...", systemImage: "gear")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Button {
                NSApp.terminate(nil)
            } label: {
                Label("Quit GrokChat", systemImage: "power")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .padding(.vertical, 6)
        .frame(width: 220)
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(appTheme)
                .environmentObject(skinStore)
        }
    }
}
