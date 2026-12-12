import AppKit
import LazyDockCore

/// What clicks, menus and drops do — kept as close to Apple's Dock as macOS allows.
extension DockModel {
    func icon(for item: DockItem) -> NSImage {
        if item.kind == .trash { return Trash.icon(full: snapshot.trashFull) }
        if item.path.isEmpty {
            return NSImage(systemSymbolName: "macwindow", accessibilityDescription: item.name) ?? NSImage()
        }
        if let cached = icons[item.path] { return cached }
        // A live picture the app saved for LazyDock comes first, then the user's own-picture choice.
        let live = pictureStamps[item.path] != nil ? PictureFolder.picture(forApp: item.path) : nil
        let own = live ?? (ownPictureApps.contains(item.path) ? Self.ownPicture(of: item.path) : nil)
        let image = Self.flattened(own ?? NSWorkspace.shared.icon(forFile: item.path))
        icons[item.path] = image
        return image
    }

    /// An app that sets its own Dock picture while it runs (`applicationIconImage`) shows it
    /// unframed in Apple's Dock. macOS gives other apps only the framed file icon, so for apps the
    /// user marks, LazyDock reads the artwork straight from the app's icon file instead.
    private static func ownPicture(of path: String) -> NSImage? {
        guard let name = Bundle(path: path)?.object(forInfoDictionaryKey: "CFBundleIconFile") as? String else { return nil }
        let file = name.hasSuffix(".icns") ? name : name + ".icns"
        return NSImage(contentsOf: URL(fileURLWithPath: path).appendingPathComponent("Contents/Resources/\(file)"))
    }

    func toggleOwnPicture(_ item: DockItem) {
        if ownPictureApps.contains(item.path) { ownPictureApps.remove(item.path) } else { ownPictureApps.insert(item.path) }
    }

    /// The icon as Apple's Dock shows it, as one fixed 512-pixel picture.
    /// Drawn straight into SwiftUI, an app icon is fetched again at each size: magnified,
    /// some apps then came out as their raw, unframed artwork instead of the framed icon.
    private static func flattened(_ icon: NSImage) -> NSImage {
        let pixels = 512
        var rect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
        guard let picture = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return icon }
        return NSImage(cgImage: picture, size: NSSize(width: pixels / 2, height: pixels / 2))
    }

    func runningApp(_ item: DockItem) -> NSRunningApplication? {
        item.pid.flatMap { NSRunningApplication(processIdentifier: $0) }
    }

    /// Click: open/switch. ⌘-click: show in Finder. ⌥-click: switch and hide the app you left.
    func activate(_ item: DockItem, modifiers: NSEvent.ModifierFlags) {
        switch item.kind {
        case .spacer:
            return
        case .trash:
            Trash.open()
        case .minimizedWindow:
            if let tile = minimizedRefs[item.id] { AXBridge.press(tile) }
        case .folder:
            if modifiers.contains(.command) { reveal(item) } else { NSWorkspace.shared.open(item.url) }
        case .app:
            if modifiers.contains(.command) { reveal(item); return }
            let previous = NSWorkspace.shared.frontmostApplication
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: item.url, configuration: config) { _, error in
                if let error { NSLog("LazyDock: could not open \(item.path): \(error.localizedDescription)") }
            }
            if modifiers.contains(.option), let previous, previous.processIdentifier != item.pid {
                previous.hide()
            }
        }
        refresh()
    }

    func focus(windowID: String) {
        guard let ref = windowRefs[windowID] else { return }
        AXBridge.focus(ref.element, pid: ref.pid)
        refresh()
    }

    func reveal(_ item: DockItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func toggleHide(_ item: DockItem) {
        guard let app = runningApp(item) else { return }
        if app.isHidden { app.unhide() } else { app.hide() }
    }

    func quit(_ item: DockItem) { runningApp(item)?.terminate() }

    func forceQuit(_ item: DockItem) { runningApp(item)?.forceTerminate() }

    // MARK: Pinning and order

    func pin(_ item: DockItem) { pinned.pin(item.id) }

    func unpin(_ item: DockItem) { pinned.unpin(item.id) }

    func move(_ item: DockItem, by offset: Int) { pinned.move(item.id, by: offset) }

    func addSpacer(after item: DockItem?) {
        pinned.insert(DockTokens.spacerPrefix + UUID().uuidString, after: item?.id)
    }

    /// A tile dragged onto another tile lands before it (and gets pinned).
    /// Dropped on an unpinned tile or the dock background, it is pinned at the end.
    /// A tile dragged inside the dock and let go before `target` (nil = past the last tile).
    func dropTile(_ item: DockItem, before target: DockItem?) {
        // A running app moved among running apps stays unpinned; into the pinned part, it is kept.
        guard item.pinned || target?.pinned == true else { return }
        var list = pinned
        list.drop(item.id, before: target?.id)
        pinned = list
    }

    /// A tile let go away from the dock is removed, as on Apple's Dock.
    /// A running app stays in the dock as a running app; Finder cannot be removed.
    func dragOff(_ item: DockItem) {
        guard item.pinned, !PinnedList.defaultPaths.contains(item.id) else { return }
        unpin(item)
    }

    // MARK: Drops

    /// Files on an app open with it, on the Trash are trashed, on a folder go into it,
    /// anywhere else are pinned. (Tiles are moved by `dropTile`, never by a system drag.)
    func handleDrop(_ providers: [NSItemProvider], on target: DockItem?) -> Bool {
        DropLoader.fileURLs(providers) { [weak self] urls in self?.dropFiles(urls, on: target) }
    }

    private func dropFiles(_ urls: [URL], on target: DockItem?) {
        guard !urls.isEmpty else { return }
        switch target?.kind {
        case .app:
            guard let target else { return }
            NSWorkspace.shared.open(urls, withApplicationAt: target.url, configuration: NSWorkspace.OpenConfiguration())
        case .trash:
            Trash.moveToTrash(urls)
            refresh()
        case .folder:
            guard let target else { return }
            FolderDrop.put(urls, into: target.url)
        case .spacer, .minimizedWindow, .none:
            var list = pinned
            for url in urls { list.pin(url.standardizedFileURL.path) }
            pinned = list
        }
    }
}
