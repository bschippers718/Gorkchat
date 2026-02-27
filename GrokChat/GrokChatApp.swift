import SwiftUI
import AppKit

@main
struct GrokChatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = ConversationStore()
    @StateObject private var appTheme = AppTheme.shared
    @StateObject private var skinStore = SkinStore.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(appTheme)
                .environmentObject(skinStore)
                .environment(\.appTheme, appTheme.current)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 860, height: 660)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Conversation") {
                    NotificationCenter.default.post(name: .newConversation, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Command Palette") {
                    NotificationCenter.default.post(name: .openCommandPalette, object: nil)
                }
                .keyboardShortcut("k", modifiers: .command)

                Button("Toggle Float Mode") {
                    WindowManager.shared.toggle()
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }
        }
        
        MenuBarExtra {
            MenuBarView()
                .environmentObject(store)
                .environmentObject(appTheme)
                .environmentObject(skinStore)
                .environment(\.appTheme, appTheme.current)
        } label: {
            Image(systemName: "bubble.left.and.bubble.right.fill")
        }
        .menuBarExtraStyle(.window)
    }
}

extension Notification.Name {
    static let newConversation = Notification.Name("newConversation")
    static let toggleWindow = Notification.Name("toggleWindow")
    static let openSettings = Notification.Name("openSettings")
    static let openCommandPalette = Notification.Name("openCommandPalette")
}
