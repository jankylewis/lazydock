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
        let image = NSWorkspace.shared.icon(forFile: item.path)
        icons[item.path] = image
        return image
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
    func reorder(_ draggedID: String, before target: DockItem?) {
        guard draggedID != target?.id else { return }
        var list = pinned
        if let target, list.contains(target.id) {
            list.place(draggedID, before: target.id)
        } else {
            list.pin(draggedID)
        }
        pinned = list
    }

    // MARK: Drops

    /// Files on an app open with it, on the Trash are trashed, on a folder go into it,
    /// anywhere else are pinned. A dragged tile is reordered.
    func handleDrop(_ providers: [NSItemProvider], on target: DockItem?) -> Bool {
        if DropLoader.fileURLs(providers, completion: { [weak self] urls in self?.dropFiles(urls, on: target) }) {
            return true
        }
        return DropLoader.dockItemID(providers) { [weak self] id in self?.reorder(id, before: target) }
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
