import AppKit
import SwiftUI

/// Controls the main window's float mode: always-on-top, vibrancy, opacity.
class WindowManager: ObservableObject {
    static let shared = WindowManager()

    @Published var isFloating: Bool = false {
        didSet { applyFloatMode() }
    }

    @Published var floatOpacity: Double = 0.85 {
        didSet {
            if isFloating { applyOpacity() }
        }
    }

    private weak var window: NSWindow?

    func register(_ window: NSWindow) {
        self.window = window
        configureWindow(window)
    }

    // MARK: - Float toggle

    func toggle() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
            isFloating.toggle()
        }
    }

    private func applyFloatMode() {
        guard let window else { return }

        if isFloating {
            // Always on top, slightly smaller to feel like a panel
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            applyOpacity()
        } else {
            window.level = .normal
            window.collectionBehavior = [.managed]
            window.alphaValue = 1.0
            window.backgroundColor = .windowBackgroundColor
            window.isOpaque = true
        }
    }

    private func applyOpacity() {
        guard let window, isFloating else { return }
        window.alphaValue = floatOpacity
        window.backgroundColor = .clear
        window.isOpaque = false
    }

    private func configureWindow(_ window: NSWindow) {
        // Allow transparency capability from the start
        window.hasShadow = true
    }
}
