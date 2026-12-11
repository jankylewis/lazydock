import AppKit
import ApplicationServices

/// Accessibility reads: badges from the system Dock, and app windows.
/// Everything here needs the Accessibility permission; without it, every
/// call returns empty and the dock still works (no badges, no window lists).
@MainActor
enum AXBridge {
    struct Window {
        let element: AXUIElement
        let title: String
        let minimized: Bool
    }

    /// One tile of the system Dock as Accessibility sees it.
    struct DockTile {
        let element: AXUIElement
        let title: String
        let subrole: String
        let url: URL?
        let badge: String?
    }

    static let minimizedSubrole = "AXMinimizedWindowDockItem"

    /// Short timeout so a hung app can never freeze the dock.
    private static let timeout: Float = 0.25

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    private static func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }

    /// Every tile of the system Dock, which keeps running (hidden) and still receives
    /// every app's badge and every minimized window. Badges and minimized windows come from here.
    static func systemDockTiles() -> [DockTile] {
        guard isTrusted,
              let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
        else { return [] }
        let root = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(root, timeout)
        var tiles: [DockTile] = []
        let lists: [AXUIElement] = attribute(root, kAXChildrenAttribute) ?? []
        for list in lists {
            let items: [AXUIElement] = attribute(list, kAXChildrenAttribute) ?? []
            for item in items {
                tiles.append(DockTile(element: item,
                                      title: attribute(item, kAXTitleAttribute) ?? "",
                                      subrole: attribute(item, kAXSubroleAttribute) ?? "",
                                      url: attribute(item, kAXURLAttribute),
                                      badge: attribute(item, "AXStatusLabel")))
            }
        }
        return tiles
    }

    /// Click a system Dock tile (restores a minimized window exactly as Apple's Dock does).
    static func press(_ element: AXUIElement) {
        AXUIElementPerformAction(element, kAXPressAction as CFString)
    }

    /// Standard windows of an app, minimized or not.
    static func windows(pid: pid_t) -> [Window] {
        guard isTrusted else { return [] }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        let elements: [AXUIElement] = attribute(app, kAXWindowsAttribute) ?? []
        return elements.compactMap { element in
            let subrole: String? = attribute(element, kAXSubroleAttribute)
            guard subrole == kAXStandardWindowSubrole else { return nil }
            return Window(element: element,
                          title: attribute(element, kAXTitleAttribute) ?? "",
                          minimized: attribute(element, kAXMinimizedAttribute) ?? false)
        }
    }

    /// Un-minimize if needed, raise the window and bring its app forward.
    static func focus(_ element: AXUIElement, pid: pid_t) {
        AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        NSRunningApplication(processIdentifier: pid)?.activate()
    }
}
