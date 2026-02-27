import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    private var hotKeyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupGlobalHotKey()
        NSApp.setActivationPolicy(.regular)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            self.showMainWindow()
        }
    }

    private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let win = NSApp.windows.first(where: { $0.canBecomeMain && !$0.isKind(of: NSPanel.self) }) {
            if !win.isVisible { win.center() }
            win.makeKeyAndOrderFront(nil)
            WindowManager.shared.register(win)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in NSApp.windows {
                window.makeKeyAndOrderFront(nil)
            }
        }
        return true
    }

    private func setupGlobalHotKey() {
        // Option + Space global hotkey
        hotKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // Option (⌥) + Space
            if event.modifierFlags.contains(.option) && event.keyCode == 49 {
                self?.toggleMainWindow()
            }
        }
    }

    private func toggleMainWindow() {
        DispatchQueue.main.async {
            if let window = NSApp.windows.first(where: { $0.canBecomeMain && !$0.isKind(of: NSPanel.self) }) {
                if window.isVisible && NSApp.isActive {
                    NSApp.hide(nil)
                } else {
                    NSApp.activate(ignoringOtherApps: true)
                    window.makeKeyAndOrderFront(nil)
                }
            }
        }
    }

    deinit {
        if let monitor = hotKeyMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }
}
