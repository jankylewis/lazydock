import AppKit

/// Hides or restores Apple's Dock. Apple's Dock keeps running either way:
/// it still owns Mission Control, Launchpad, Spaces and app badges.
/// Hiding = auto-hide with a very long delay, so it never slides in.
///
/// Apple's Dock is changed only while LazyDock runs: quitting LazyDock puts every
/// changed setting back, and the next launch hides it again if the user asked for that.
@MainActor
enum SystemDock {
    /// The user's choice ("Hide macOS Dock"), kept across launches.
    private static let wantsHiddenKey = "systemDockWantsHidden"
    /// Apple's Dock is changed right now (also true after a crash, until the next launch).
    private static let hiddenKey = "systemDockHiddenByLazyDock"
    /// Apple's own values before LazyDock changed them (nil = the key was not set).
    private static let previousAutohideKey = "systemDockPreviousAutohide"
    private static let previousDelayKey = "systemDockPreviousAutohideDelay"

    static var isHiddenByUs: Bool { UserDefaults.standard.bool(forKey: hiddenKey) }

    /// Menu and Settings: hide now and remember the choice.
    static func hide() {
        UserDefaults.standard.set(true, forKey: wantsHiddenKey)
        apply()
    }

    /// Menu and Settings: show now and forget the choice.
    static func restore() {
        UserDefaults.standard.set(false, forKey: wantsHiddenKey)
        putBack()
    }

    /// At launch: a crash left Apple's Dock changed, or the user wants it hidden.
    static func launch() {
        if UserDefaults.standard.bool(forKey: wantsHiddenKey) { apply() } else { putBack() }
    }

    /// At quit: give Apple's Dock back its own settings; the choice is kept for next launch.
    static func quit() { putBack() }

    private static func apply() {
        guard !isHiddenByUs else { return }
        let dock = UserDefaults(suiteName: "com.apple.dock")
        // Save Apple's values once, before the first change, so a second hide cannot
        // overwrite them with LazyDock's own values.
        UserDefaults.standard.set(dock?.object(forKey: "autohide"), forKey: previousAutohideKey)
        UserDefaults.standard.set(dock?.object(forKey: "autohide-delay"), forKey: previousDelayKey)
        UserDefaults.standard.set(true, forKey: hiddenKey)
        run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide", "-bool", "true"])
        run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide-delay", "-float", "1000"])
        run("/usr/bin/killall", ["Dock"])
    }

    private static func putBack() {
        guard isHiddenByUs else { return }
        let defaults = UserDefaults.standard
        if let autohide = defaults.object(forKey: previousAutohideKey) as? Bool {
            run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide", "-bool", autohide ? "true" : "false"])
        } else {
            run("/usr/bin/defaults", ["delete", "com.apple.dock", "autohide"])
        }
        if let delay = defaults.object(forKey: previousDelayKey) as? Double {
            run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide-delay", "-float", String(delay)])
        } else {
            run("/usr/bin/defaults", ["delete", "com.apple.dock", "autohide-delay"])
        }
        defaults.set(false, forKey: hiddenKey)
        run("/usr/bin/killall", ["Dock"])
    }

    private static func run(_ tool: String, _ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            NSLog("LazyDock: \(tool) \(arguments.joined(separator: " ")) failed: \(error.localizedDescription)")
        }
    }
}
