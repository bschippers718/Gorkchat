import SwiftUI
import AppKit

// MARK: - Background style

enum ScaleMode: String, Codable, CaseIterable {
    case fill, fit, tile, center
    var label: String {
        switch self {
        case .fill:   return "Fill"
        case .fit:    return "Fit"
        case .tile:   return "Tile"
        case .center: return "Center"
        }
    }
}

enum BackgroundStyle: Codable, Equatable {
    case none
    case color(hex: String)
    case gradient(startHex: String, endHex: String, angle: Double)
    case image(bookmarkData: Data, scaleMode: ScaleMode)

    static func == (lhs: BackgroundStyle, rhs: BackgroundStyle) -> Bool {
        switch (lhs, rhs) {
        case (.none, .none): return true
        case (.color(let a), .color(let b)): return a == b
        case (.gradient(let a1, let a2, let a3), .gradient(let b1, let b2, let b3)):
            return a1 == b1 && a2 == b2 && a3 == b3
        case (.image(let a, let am), .image(let b, let bm)):
            return a == b && am == bm
        default: return false
        }
    }
}

// MARK: - App skin

struct AppSkin: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var themeID: String
    var background: BackgroundStyle
    var blurIntensity: Double   // 0 = clear glass, 1 = fully frosted
    var chatOpacity: Double     // 0 = transparent messages, 1 = fully opaque

    var hasBackground: Bool {
        if case .none = background { return false }
        return true
    }

    static let `default` = AppSkin(
        name: "Default",
        themeID: "standard",
        background: .none,
        blurIntensity: 0.5,
        chatOpacity: 1.0
    )
}

// MARK: - Gradient presets

struct GradientPreset: Identifiable {
    let id = UUID()
    let name: String
    let startHex: String
    let endHex: String
    let angle: Double
}

extension GradientPreset {
    static let all: [GradientPreset] = [
        GradientPreset(name: "Sunset",   startHex: "#FF6B6B", endHex: "#FFE66D", angle: 135),
        GradientPreset(name: "Ocean",    startHex: "#0575E6", endHex: "#021B79", angle: 160),
        GradientPreset(name: "Aurora",   startHex: "#00C9A7", endHex: "#845EC2", angle: 120),
        GradientPreset(name: "Midnight", startHex: "#0F2027", endHex: "#2C5364", angle: 180),
        GradientPreset(name: "Rose",     startHex: "#F953C6", endHex: "#B91D73", angle: 145),
        GradientPreset(name: "Forest",   startHex: "#134E5E", endHex: "#71B280", angle: 150),
        GradientPreset(name: "Peach",    startHex: "#FFAFBD", endHex: "#FFC3A0", angle: 135),
        GradientPreset(name: "Cosmic",   startHex: "#2C3E50", endHex: "#9B59B6", angle: 160),
    ]
}

// MARK: - SkinStore

@MainActor
class SkinStore: ObservableObject {
    static let shared = SkinStore()

    @Published var activeSkin: AppSkin = .default {
        didSet { save() }
    }
    @Published var savedSkins: [AppSkin] = [] {
        didSet { saveSkins() }
    }

    private let activeKey = "activeSkin"
    private let skinsKey  = "savedSkins"

    init() {
        load()
    }

    // MARK: - Resolve background image from security-scoped bookmark

    func resolvedImage() -> NSImage? {
        guard case .image(let bookmark, _) = activeSkin.background else { return nil }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmark,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else { return nil }
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }
        return NSImage(contentsOf: url)
    }

    // MARK: - Save current as named skin

    func saveCurrentAs(name: String) {
        var skin = activeSkin
        skin.id = UUID()
        skin.name = name
        savedSkins.removeAll { $0.name == name }
        savedSkins.append(skin)
    }

    func deleteSkin(_ skin: AppSkin) {
        savedSkins.removeAll { $0.id == skin.id }
    }

    func applySkin(_ skin: AppSkin) {
        activeSkin = skin
    }

    // MARK: - Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(activeSkin) {
            UserDefaults.standard.set(data, forKey: activeKey)
        }
    }

    private func saveSkins() {
        if let data = try? JSONEncoder().encode(savedSkins) {
            UserDefaults.standard.set(data, forKey: skinsKey)
        }
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: activeKey),
           let skin = try? JSONDecoder().decode(AppSkin.self, from: data) {
            activeSkin = skin
        }
        if let data = UserDefaults.standard.data(forKey: skinsKey),
           let skins = try? JSONDecoder().decode([AppSkin].self, from: data) {
            savedSkins = skins
        }
    }
}

// MARK: - Color hex helpers

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8)  & 0xFF) / 255
        let b = Double(int & 0xFF)          / 255
        self.init(red: r, green: g, blue: b)
    }

    var hexString: String {
        let nsColor = NSColor(self).usingColorSpace(.sRGB) ?? .black
        let r = Int(nsColor.redComponent   * 255)
        let g = Int(nsColor.greenComponent * 255)
        let b = Int(nsColor.blueComponent  * 255)
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
