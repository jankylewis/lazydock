import AppKit
import UniformTypeIdentifiers

/// Constants shared with non-isolated drag-and-drop callbacks.
enum DockTokens {
    static let spacerPrefix = "spacer:"
    /// Half-width spacer (Apple's "small-spacer-tile"); also starts with `spacerPrefix`.
    static let smallSpacerPrefix = "spacer:small:"
    static let dragPrefix = "lazydock-item:"
    /// Private drag type, declared in Info.plist. Finder and other apps do not accept it,
    /// so dropping a dragged tile outside the dock saves no file (plain text became a .inetloc).
    static let dragType = UTType(exportedAs: "io.github.jankylewis.lazydock.item", conformingTo: .data)
}

enum DockItemKind: Equatable {
    case app, folder, spacer, minimizedWindow, trash
}

/// One window of a running app, as listed in the app's right-click menu.
struct WindowInfo: Identifiable, Equatable {
    let id: String
    let title: String
    let minimized: Bool
}

/// One tile in the dock. `id` is the bundle/folder path for apps and folders,
/// the spacer token for spacers, and a window key for minimized windows.
struct DockItem: Identifiable, Equatable {
    let id: String
    let kind: DockItemKind
    var path = ""
    var name = ""
    var pinned = false
    var pid: pid_t?
    var isActive = false
    var isHidden = false
    var isLaunching = false
    var badge: String?
    var windows: [WindowInfo] = []

    var url: URL { URL(fileURLWithPath: path) }
    var isRunning: Bool { pid != nil }
    var isSmallSpacer: Bool { id.hasPrefix(DockTokens.smallSpacerPrefix) }
    var canBeDragged: Bool { kind == .app || kind == .folder || kind == .spacer }

    static let trash = DockItem(id: "trash", kind: .trash, name: "Trash")
}

/// Everything the dock shows, in native order:
/// pinned | running (not pinned) | separator | minimized windows | Trash.
struct DockSnapshot: Equatable {
    var pinned: [DockItem] = []
    var running: [DockItem] = []
    var minimized: [DockItem] = []
    var trashFull = false
}
