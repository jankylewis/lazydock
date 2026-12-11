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

    /// Badge text (e.g. "1396") per app bundle path, read from the system Dock,
    /// which keeps running (hidden) and still receives every app's badge.
    static func dockBadges() -> [String: String] {
        guard isTrusted,
              let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
        else { return [:] }
        let root = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(root, timeout)
        var badges: [String: String] = [:]
        let lists: [AXUIElement] = attribute(root, kAXChildrenAttribute) ?? []
        for list in lists {
            let items: [AXUIElement] = attribute(list, kAXChildrenAttribute) ?? []
            for item in items {
                guard let label: String = attribute(item, "AXStatusLabel"), !label.isEmpty,
                      let url: URL = attribute(item, kAXURLAttribute)
                else { continue }
                badges[url.standardizedFileURL.path] = label
            }
        }
        return badges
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
