import AppKit
import SwiftUI

/// The Settings window (menu bar icon > Settings…, or ⌘, while LazyDock is in front).
@MainActor
final class SettingsWindow {
    private let model: DockModel
    private let resetPosition: () -> Void
    private var window: NSWindow?

    init(model: DockModel, resetPosition: @escaping () -> Void) {
        self.model = model
        self.resetPosition = resetPosition
    }

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(model: model, resetPosition: resetPosition))
            let window = NSWindow(contentViewController: host)
            window.title = "LazyDock Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
