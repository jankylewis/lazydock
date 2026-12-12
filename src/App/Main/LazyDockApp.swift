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
    private var settings: SettingsWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = DockModel()
        let statusMenu = StatusMenu(model: model)
        let controller = PanelController(model: model) { [weak statusMenu] in statusMenu?.makeMenu() ?? NSMenu() }
        statusMenu.controller = controller
        let settings = SettingsWindow(model: model) { [weak controller] in controller?.resetPosition() }
        statusMenu.openSettings = { [weak settings] in settings?.show() }
        self.settings = settings
        self.model = model
        self.statusMenu = statusMenu
        self.controller = controller
        controller.show()
        SystemDock.launch()
        PictureFolder.create()
        stopOnSignals()
        // Badges and window lists come from Accessibility; ask once, the dock works without it.
        if !AXBridge.isTrusted { AXBridge.requestTrust() }
    }

    /// Quit, log out and shut down: give Apple's Dock its own settings back.
    func applicationWillTerminate(_ notification: Notification) {
        SystemDock.quit()
    }

    /// `kill` / `pkill` (and the installer) send SIGTERM; quit cleanly so the Dock is put back.
    private var signalSources: [DispatchSourceSignal] = []

    private func stopOnSignals() {
        for code in [SIGTERM, SIGINT, SIGHUP] {
            signal(code, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: code, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            signalSources.append(source)
        }
    }
}
