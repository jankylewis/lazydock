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
        guard let window else { return }
        // LazyDock is a background (menu bar) app, so a plain activate() request can be
        // declined and the window would open behind other apps. Force it to the front,
        // on the display the pointer is on.
        moveToPointerScreen(window)
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func moveToPointerScreen(_ window: NSWindow) {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }),
              window.screen != screen || !window.isVisible
        else { return }
        let area = screen.visibleFrame
        let size = window.frame.size
        window.setFrameOrigin(NSPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2))
    }
}
