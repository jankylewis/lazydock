import AppKit

/// Hides or restores Apple's Dock. Apple's Dock keeps running either way:
/// it still owns Mission Control, Launchpad, Spaces and app badges.
/// Hiding = auto-hide with a very long delay, so it never slides in.
@MainActor
enum SystemDock {
    private static let hiddenKey = "systemDockHiddenByLazyDock"
    private static let previousAutohideKey = "systemDockPreviousAutohide"

    static var isHiddenByUs: Bool { UserDefaults.standard.bool(forKey: hiddenKey) }

    static func hide() {
        let previous = UserDefaults(suiteName: "com.apple.dock")?.bool(forKey: "autohide") ?? false
        UserDefaults.standard.set(previous, forKey: previousAutohideKey)
        run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide", "-bool", "true"])
        run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide-delay", "-float", "1000"])
        UserDefaults.standard.set(true, forKey: hiddenKey)
        run("/usr/bin/killall", ["Dock"])
    }

    /// Puts Apple's Dock back exactly as it was before `hide()`.
    static func restore() {
        let previous = UserDefaults.standard.bool(forKey: previousAutohideKey)
        run("/usr/bin/defaults", ["delete", "com.apple.dock", "autohide-delay"])
        run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide", "-bool", previous ? "true" : "false"])
        UserDefaults.standard.set(false, forKey: hiddenKey)
        run("/usr/bin/killall", ["Dock"])
    }

    private static func run(_ tool: String, _ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            NSLog("LazyDock: \(tool) \(arguments.joined(separator: " ")) failed: \(error.localizedDescription)")
        }
    }
}
