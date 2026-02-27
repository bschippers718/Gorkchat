import SwiftUI

// MARK: - Theme definition

struct ThemeDefinition {
    let id: String
    let displayName: String

    // Color scheme override (nil = follows system)
    let colorScheme: ColorScheme?

    // Accent / tint
    let accentColor: Color

    // Backgrounds
    let windowBackground: Color?       // nil = system default
    let sidebarBackground: Color?
    let chatBackground: Color?
    let inputBackground: Color

    // Message bubbles
    let userBubbleColor: Color
    let userBubbleTextColor: Color
    let assistantBackground: Color?

    // Typography modifier (applied globally)
    let usesMonospacedBody: Bool
}

// MARK: - Built-in themes

extension ThemeDefinition {
    static let standard = ThemeDefinition(
        id: "standard",
        displayName: "Standard",
        colorScheme: nil,
        accentColor: .accentColor,
        windowBackground: nil,
        sidebarBackground: nil,
        chatBackground: nil,
        inputBackground: Color(nsColor: .controlBackgroundColor),
        userBubbleColor: .accentColor,
        userBubbleTextColor: .white,
        assistantBackground: nil,
        usesMonospacedBody: false
    )

    static let dark = ThemeDefinition(
        id: "dark",
        displayName: "Dark",
        colorScheme: .dark,
        accentColor: Color(red: 0.45, green: 0.55, blue: 1.0),   // soft indigo
        windowBackground: Color(red: 0.09, green: 0.09, blue: 0.11),
        sidebarBackground: Color(red: 0.07, green: 0.07, blue: 0.09),
        chatBackground: Color(red: 0.09, green: 0.09, blue: 0.11),
        inputBackground: Color(red: 0.14, green: 0.14, blue: 0.17),
        userBubbleColor: Color(red: 0.45, green: 0.55, blue: 1.0),
        userBubbleTextColor: .white,
        assistantBackground: nil,
        usesMonospacedBody: false
    )

    static let cyberpunk = ThemeDefinition(
        id: "cyberpunk",
        displayName: "CyberPunk",
        colorScheme: .dark,
        accentColor: Color(red: 0.0, green: 1.0, blue: 0.75),    // neon cyan-green
        windowBackground: Color(red: 0.04, green: 0.04, blue: 0.06),
        sidebarBackground: Color(red: 0.02, green: 0.05, blue: 0.04),
        chatBackground: Color(red: 0.04, green: 0.04, blue: 0.06),
        inputBackground: Color(red: 0.06, green: 0.10, blue: 0.08),
        userBubbleColor: Color(red: 0.0, green: 0.9, blue: 0.65),
        userBubbleTextColor: Color(red: 0.0, green: 0.05, blue: 0.04),
        assistantBackground: Color(red: 0.0, green: 0.9, blue: 0.65).opacity(0.07),
        usesMonospacedBody: true
    )

    static let all: [ThemeDefinition] = [.standard, .dark, .cyberpunk]
}

// MARK: - Observable theme manager

class AppTheme: ObservableObject {
    static let shared = AppTheme()

    @AppStorage("selectedTheme") var themeID: String = "standard" {
        didSet { objectWillChange.send() }
    }

    var current: ThemeDefinition {
        ThemeDefinition.all.first { $0.id == themeID } ?? .standard
    }
}

// MARK: - Environment key

private struct ThemeKey: EnvironmentKey {
    static let defaultValue: ThemeDefinition = .standard
}

extension EnvironmentValues {
    var appTheme: ThemeDefinition {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}
