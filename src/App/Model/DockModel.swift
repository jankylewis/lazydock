import AppKit
import Combine
import LazyDockCore

/// Dock state: pinned items, running apps, minimized windows, settings.
/// Refreshes on every app launch/quit/switch notification and every 2 s
/// (badges and minimized windows have no notification of their own).
@MainActor
final class DockModel: ObservableObject {
    @Published private(set) var snapshot = DockSnapshot()
    @Published var vertical: Bool { didSet { defaults.set(vertical, forKey: Key.vertical) } }
    @Published var locked: Bool { didSet { defaults.set(locked, forKey: Key.locked) } }
    @Published var iconSize: Double { didSet { defaults.set(iconSize, forKey: Key.iconSize) } }
    @Published var magnify: Bool { didSet { defaults.set(magnify, forKey: Key.magnify) } }

    let defaults = UserDefaults.standard
    var pinned: PinnedList {
        didSet { defaults.set(pinned.paths, forKey: Key.pinned); refresh() }
    }
    /// Window id -> (owning process, accessibility element), rebuilt on every refresh.
    var windowRefs: [String: (pid: pid_t, element: AXUIElement)] = [:]
    var icons: [String: NSImage] = [:]
    private var observers: [NSObjectProtocol] = []
    private var timer: Timer?

    private enum Key {
        static let pinned = "pinnedItems", vertical = "vertical", locked = "locked"
        static let iconSize = "iconSize", magnify = "magnify"
    }

    init() {
        pinned = PinnedList(paths: defaults.stringArray(forKey: Key.pinned) ?? PinnedList.defaultPaths)
        vertical = defaults.object(forKey: Key.vertical) as? Bool ?? true
        locked = defaults.bool(forKey: Key.locked)
        iconSize = defaults.object(forKey: Key.iconSize) as? Double ?? 40
        magnify = defaults.object(forKey: Key.magnify) as? Bool ?? true
        let center = NSWorkspace.shared.notificationCenter
        let names = [
            NSWorkspace.willLaunchApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification, NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification,
        ]
        for name in names {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            })
        }
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        refresh()
    }

    func refresh() {
        let apps = runningApps()
        var byPath: [String: NSRunningApplication] = [:]
        for app in apps {
            let path = Self.path(of: app)
            if byPath[path] == nil { byPath[path] = app }
        }
        let badges = AXBridge.dockBadges()
        var refs: [String: (pid: pid_t, element: AXUIElement)] = [:]
        var windowsByPID: [pid_t: [WindowInfo]] = [:]
        for app in apps {
            let pid = app.processIdentifier
            windowsByPID[pid] = AXBridge.windows(pid: pid).enumerated().map { index, window in
                let id = "\(pid):\(index)"
                refs[id] = (pid, window.element)
                return WindowInfo(id: id, title: window.title, minimized: window.minimized)
            }
        }
        windowRefs = refs

        func item(_ path: String, pinned: Bool) -> DockItem {
            let app = byPath[path]
            var isDirectory: ObjCBool = false
            FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
            let isApp = path.hasSuffix(".app") || !isDirectory.boolValue
            return DockItem(
                id: path, kind: isApp ? .app : .folder, path: path,
                name: app?.localizedName ?? FileManager.default.displayName(atPath: path),
                pinned: pinned, pid: app?.processIdentifier, isActive: app?.isActive ?? false,
                isHidden: app?.isHidden ?? false, isLaunching: app.map { !$0.isFinishedLaunching } ?? false,
                badge: badges[path], windows: app.flatMap { windowsByPID[$0.processIdentifier] } ?? [])
        }

        var next = DockSnapshot()
        next.pinned = pinned.paths.compactMap { token in
            if token.hasPrefix(DockTokens.spacerPrefix) {
                return DockItem(id: token, kind: .spacer, pinned: true)
            }
            return FileManager.default.fileExists(atPath: token) ? item(token, pinned: true) : nil
        }
        var shown = Set(pinned.paths)
        next.running = apps.compactMap { app in
            let path = Self.path(of: app)
            return shown.insert(path).inserted ? item(path, pinned: false) : nil
        }
        next.minimized = apps.flatMap { app in
            (windowsByPID[app.processIdentifier] ?? []).filter(\.minimized).map { window in
                DockItem(id: "min:" + window.id, kind: .minimizedWindow, path: Self.path(of: app),
                         name: window.title.isEmpty ? (app.localizedName ?? "") : window.title,
                         pid: app.processIdentifier)
            }
        }
        next.trashFull = Trash.isFull
        if next != snapshot { snapshot = next }
    }

    /// Apps that show in a dock: regular apps with a bundle, oldest launch first, not LazyDock itself.
    private func runningApps() -> [NSRunningApplication] {
        let me = ProcessInfo.processInfo.processIdentifier
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleURL != nil && $0.processIdentifier != me }
            .sorted { ($0.launchDate ?? .distantPast) < ($1.launchDate ?? .distantPast) }
    }

    static func path(of app: NSRunningApplication) -> String {
        app.bundleURL?.standardizedFileURL.path ?? ""
    }
}
