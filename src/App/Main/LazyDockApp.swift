import AppKit

@main
enum LazyDockMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        // No Dock icon and no app menu of its own: LazyDock is the dock.
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: DockModel?
    private var statusMenu: StatusMenu?
    private var controller: PanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = DockModel()
        let statusMenu = StatusMenu(model: model)
        let controller = PanelController(model: model) { [weak statusMenu] in statusMenu?.makeMenu() ?? NSMenu() }
        statusMenu.controller = controller
        self.model = model
        self.statusMenu = statusMenu
        self.controller = controller
        controller.show()
        // Badges and window lists come from Accessibility; ask once, the dock works without it.
        if !AXBridge.isTrusted { AXBridge.requestTrust() }
    }
}
