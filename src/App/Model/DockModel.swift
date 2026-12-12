import AppKit
import Combine
import LazyDockCore

/// Dock state: pinned items, running apps, minimized windows, settings.
/// Refreshes on every app launch/quit/switch notification and every second
/// (badges and minimized windows have no notification of their own).
@MainActor
final class DockModel: ObservableObject {
    @Published private(set) var snapshot = DockSnapshot()
    @Published var vertical: Bool { didSet { defaults.set(vertical, forKey: Key.vertical) } }
    @Published var locked: Bool { didSet { defaults.set(locked, forKey: Key.locked) } }
    @Published var iconSize: Double { didSet { defaults.set(iconSize, forKey: Key.iconSize) } }
    @Published var magnify: Bool { didSet { defaults.set(magnify, forKey: Key.magnify) } }
    /// Size of the icon under the pointer while magnifying (Apple's "largesize").
    @Published var largeSize: Double { didSet { defaults.set(largeSize, forKey: Key.largeSize) } }
    @Published var showIndicators: Bool { didSet { defaults.set(showIndicators, forKey: Key.showIndicators) } }
    /// Apps shown with their own unframed picture (see `DockActions.icon(for:)`).
    @Published var ownPictureApps: Set<String> {
        didSet { defaults.set(Array(ownPictureApps).sorted(), forKey: Key.ownPictureApps); icons = [:] }
    }

    static let maxLargeSize: Double = 256

    let defaults = UserDefaults.standard
    var pinned: PinnedList {
        didSet { defaults.set(pinned.paths, forKey: Key.pinned); refresh() }
    }
    /// Window id -> (owning process, accessibility element), rebuilt on every refresh.
    var windowRefs: [String: (pid: pid_t, element: AXUIElement)] = [:]
    /// Minimized-window tile id -> the matching tile of Apple's Dock.
    var minimizedRefs: [String: AXUIElement] = [:]
    var icons: [String: NSImage] = [:]
    /// App path -> date of its live picture in `PictureFolder` (only while the app runs).
    var pictureStamps: [String: Date] = [:]
    /// Bumped when a live picture changes, so the dock redraws though the snapshot did not.
    @Published private(set) var pictureVersion = 0
    /// Which corner stays fixed when the dock changes size (the opposite one while corner-resizing).
    var resizeAnchor: DockCorner = .topLeft
    private var observers: [NSObjectProtocol] = []
    private var timer: Timer?

    private enum Key {
        static let pinned = "pinnedItems", vertical = "vertical", locked = "locked"
        static let iconSize = "iconSize", magnify = "magnify", largeSize = "largeSize"
        static let showIndicators = "showIndicators", imported = "importedNativeDockLayout"
        static let ownPictureApps = "ownPictureApps"
    }

    /// Scale of the icon right under the pointer.
    var maxScale: Double { magnify ? max(1, largeSize / iconSize) : 1 }

    /// See-through room on the open side of the bar, for magnified and bouncing icons.
    var outerRoom: Double { max(iconSize * 0.45, magnify ? largeSize - iconSize + 6 : 0) }

    /// See-through room at both ends of the bar, so the magnification wave never cuts icons off:
    /// the farthest an icon is pushed, plus half the extra height of the biggest icon.
    var axisRoom: Double {
        guard magnify, maxScale > 1 else { return 0 }
        let farthest = DockGeometry.magnifiedShift(center: .greatestFiniteMagnitude / 4, pointer: 0,
                                                   tileSize: iconSize, maxScale: maxScale)
        return farthest + (largeSize - iconSize) / 2 + 4
    }

    /// Room around the bar inside the window, in screen terms (y up).
    var barInsets: NSEdgeInsets {
        vertical
            ? NSEdgeInsets(top: axisRoom, left: 0, bottom: axisRoom, right: outerRoom)
            : NSEdgeInsets(top: outerRoom, left: axisRoom, bottom: 0, right: axisRoom)
    }

    init() {
        pinned = PinnedList(paths: defaults.stringArray(forKey: Key.pinned) ?? PinnedList.defaultPaths)
        vertical = defaults.object(forKey: Key.vertical) as? Bool ?? true
        locked = defaults.bool(forKey: Key.locked)
        iconSize = DockGeometry.clampedIconSize(defaults.object(forKey: Key.iconSize) as? Double ?? 40)
        magnify = defaults.object(forKey: Key.magnify) as? Bool ?? true
        largeSize = defaults.object(forKey: Key.largeSize) as? Double ?? 64
        showIndicators = defaults.object(forKey: Key.showIndicators) as? Bool ?? true
        ownPictureApps = Set(defaults.stringArray(forKey: Key.ownPictureApps) ?? [])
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
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        if !defaults.bool(forKey: Key.imported) { importNativeLayout() }
        refresh()
    }

    /// Start from Apple's Dock: same items and spacers, size, magnification, orientation, dots.
    func importNativeLayout() {
        let native = NativeDockLayout.read()
        pinned = PinnedList(paths: native.pinned)
        if let value = native.tileSize { iconSize = DockGeometry.clampedIconSize(value) }
        if let value = native.largeSize { largeSize = min(max(value, 16), Self.maxLargeSize) }
        if let value = native.magnify { magnify = value }
        if let value = native.vertical { vertical = value }
        if let value = native.showIndicators { showIndicators = value }
        defaults.set(true, forKey: Key.imported)
    }

    func refresh() {
        let apps = runningApps()
        var byPath: [String: NSRunningApplication] = [:]
        for app in apps where byPath[Self.path(of: app)] == nil { byPath[Self.path(of: app)] = app }
        let tiles = AXBridge.systemDockTiles()
        var badges: [String: String] = [:]
        for tile in tiles {
            if let url = tile.url, let badge = tile.badge, !badge.isEmpty { badges[url.standardizedFileURL.path] = badge }
        }
        var refs: [String: (pid: pid_t, element: AXUIElement)] = [:]
        var windowsByPID: [pid_t: [WindowInfo]] = [:]
        var minimizedOwner: [String: String] = [:]
        for app in apps {
            let pid = app.processIdentifier
            windowsByPID[pid] = AXBridge.windows(pid: pid).enumerated().map { index, window in
                let id = "\(pid):\(index)"
                refs[id] = (pid, window.element)
                if window.minimized { minimizedOwner[window.title] = Self.path(of: app) }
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
            if token.hasPrefix(DockTokens.spacerPrefix) { return DockItem(id: token, kind: .spacer, pinned: true) }
            return FileManager.default.fileExists(atPath: token) ? item(token, pinned: true) : nil
        }
        var shown = Set(pinned.paths)
        next.running = apps.compactMap { app in
            let path = Self.path(of: app)
            return shown.insert(path).inserted ? item(path, pinned: false) : nil
        }
        // Minimized windows: exactly the ones Apple's Dock holds (⌘M puts a window there).
        var minimized: [String: AXUIElement] = [:]
        next.minimized = tiles.filter { $0.subrole == AXBridge.minimizedSubrole }.enumerated().map { index, tile in
            let id = "min:\(index):\(tile.title)"
            minimized[id] = tile.element
            return DockItem(id: id, kind: .minimizedWindow, path: minimizedOwner[tile.title] ?? "", name: tile.title)
        }
        minimizedRefs = minimized
        next.trashFull = Trash.isFull
        if next != snapshot { snapshot = next }
        refreshPictures(next)
    }

    /// Notices new, changed or removed live pictures of running apps (see `PictureFolder`).
    private func refreshPictures(_ snapshot: DockSnapshot) {
        var changed = false
        for item in snapshot.pinned + snapshot.running where item.kind == .app {
            let stamp = item.isRunning ? PictureFolder.stamp(forApp: item.path) : nil
            guard stamp != pictureStamps[item.path] else { continue }
            pictureStamps[item.path] = stamp
            icons[item.path] = nil
            changed = true
        }
        if changed { pictureVersion += 1 }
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
