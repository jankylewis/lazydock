import AppKit
import ServiceManagement

/// The dock's settings menu: in the menu bar, and on right-click of the dock background.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let model: DockModel
    weak var controller: PanelController?
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    private static let sizes: [(String, Double)] = [("Small", 32), ("Medium", 40), ("Large", 52), ("Extra Large", 64)]

    init(model: DockModel) {
        self.model = model
        super.init()
        statusItem.button?.image = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "LazyDock")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        fill(menu)
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        fill(menu)
        return menu
    }

    private func fill(_ menu: NSMenu) {
        let model = model
        menu.addItem(ActionItem("Vertical", on: model.vertical) { model.vertical = true })
        menu.addItem(ActionItem("Horizontal", on: !model.vertical) { model.vertical = false })
        menu.addItem(.separator())
        menu.addItem(ActionItem("Lock Position", on: model.locked) { model.locked.toggle() })
        menu.addItem(ActionItem("Reset Position on This Display") { [weak self] in self?.controller?.resetPosition() })
        let sizes = NSMenu()
        for (title, value) in Self.sizes {
            sizes.addItem(ActionItem(title, on: model.iconSize == value) { model.iconSize = value })
        }
        let sizeItem = NSMenuItem(title: "Icon Size", action: nil, keyEquivalent: "")
        sizeItem.submenu = sizes
        menu.addItem(sizeItem)
        menu.addItem(ActionItem("Magnification", on: model.magnify) { model.magnify.toggle() })
        menu.addItem(ActionItem("Add Spacer") { model.addSpacer(after: nil) })
        menu.addItem(.separator())
        if SystemDock.isHiddenByUs {
            menu.addItem(ActionItem("Show macOS Dock") { SystemDock.restore() })
        } else {
            menu.addItem(ActionItem("Hide macOS Dock") { SystemDock.hide() })
        }
        if !AXBridge.isTrusted {
            menu.addItem(ActionItem("Allow Badges and Window Lists…") { AXBridge.requestTrust() })
        }
        menu.addItem(ActionItem("Open at Login", on: SMAppService.mainApp.status == .enabled) { Self.toggleLogin() })
        menu.addItem(.separator())
        menu.addItem(ActionItem("Quit LazyDock") { NSApp.terminate(nil) })
    }

    private static func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("LazyDock: open at login change failed: \(error.localizedDescription)")
        }
    }
}

/// Menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, on: Bool? = nil, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
        if let on { state = on ? .on : .off }
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("ActionItem is built in code only") }

    @objc private func run() { handler() }
}
