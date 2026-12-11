import AppKit

/// The Trash tile: icon, open, drop-to-trash, empty.
@MainActor
enum Trash {
    static let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
    private static let iconFolder = "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/"

    /// macOS may refuse to list ~/.Trash without Full Disk Access; then it reads as empty.
    static var isFull: Bool {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return names.contains { $0 != ".DS_Store" }
    }

    static func icon(full: Bool) -> NSImage {
        let file = iconFolder + (full ? "FullTrashIcon.icns" : "TrashIcon.icns")
        return NSImage(contentsOfFile: file)
            ?? NSImage(systemSymbolName: full ? "trash.fill" : "trash", accessibilityDescription: "Trash")
            ?? NSImage()
    }

    static func open() { NSWorkspace.shared.open(url) }

    static func moveToTrash(_ urls: [URL]) {
        for item in urls {
            do {
                try FileManager.default.trashItem(at: item, resultingItemURL: nil)
            } catch {
                NSLog("LazyDock: could not move \(item.path) to Trash: \(error.localizedDescription)")
            }
        }
    }

    /// Same confirmation as Finder, then Finder empties the Trash.
    static func empty() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Are you sure you want to permanently erase the items in the Trash?"
        alert.informativeText = "You can't undo this action."
        alert.addButton(withTitle: "Empty Trash")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        var error: NSDictionary?
        NSAppleScript(source: "tell application \"Finder\" to empty trash")?.executeAndReturnError(&error)
        if let error { NSLog("LazyDock: empty Trash failed: \(error)") }
    }
}

/// Files dropped on a folder tile: move on the same disk, copy across disks (like Finder).
@MainActor
enum FolderDrop {
    static func put(_ urls: [URL], into folder: URL) {
        let manager = FileManager.default
        for source in urls {
            let destination = folder.appendingPathComponent(source.lastPathComponent)
            do {
                if sameVolume(source, folder) {
                    try manager.moveItem(at: source, to: destination)
                } else {
                    try manager.copyItem(at: source, to: destination)
                }
            } catch {
                NSLog("LazyDock: could not put \(source.path) into \(folder.path): \(error.localizedDescription)")
            }
        }
    }

    private static func sameVolume(_ a: URL, _ b: URL) -> Bool {
        let key: Set<URLResourceKey> = [.volumeIdentifierKey]
        guard let left = try? a.resourceValues(forKeys: key).volumeIdentifier as? NSObject,
              let right = try? b.resourceValues(forKeys: key).volumeIdentifier as? NSObject
        else { return false }
        return left.isEqual(right)
    }
}

/// Reads dropped file URLs or a dragged dock tile from drag-and-drop providers.
enum DropLoader {
    static func fileURLs(_ providers: [NSItemProvider], completion: @escaping @MainActor ([URL]) -> Void) -> Bool {
        let files = providers.filter { $0.hasItemConformingToTypeIdentifier("public.file-url") }
        guard !files.isEmpty else { return false }
        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []
        for provider in files {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url { lock.lock(); urls.append(url); lock.unlock() }
                group.leave()
            }
        }
        group.notify(queue: .main) { MainActor.assumeIsolated { completion(urls) } }
        return true
    }

    static func dockItemID(_ providers: [NSItemProvider], completion: @escaping @MainActor (String) -> Void) -> Bool {
        let type = DockTokens.dragType.identifier
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(type) }) else { return false }
        _ = provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
            guard let data, let text = String(data: data, encoding: .utf8),
                  text.hasPrefix(DockTokens.dragPrefix) else { return }
            let id = String(text.dropFirst(DockTokens.dragPrefix.count))
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(id) } }
        }
        return true
    }
}
