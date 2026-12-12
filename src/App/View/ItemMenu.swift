import SwiftUI

/// Right-click menu of a tile, laid out like Apple's Dock menus.
struct ItemMenu: View {
    let item: DockItem
    let model: DockModel

    var body: some View {
        switch item.kind {
        case .app:
            appMenu
        case .folder:
            Button("Open") { model.activate(item, modifiers: []) }
            Button("Show in Finder") { model.reveal(item) }
            Divider()
            Button("Remove from Dock") { model.unpin(item) }
        case .spacer:
            Button("Remove Spacer") { model.unpin(item) }
        case .minimizedWindow:
            Button("Restore Window") { model.activate(item, modifiers: []) }
        case .trash:
            Button("Open") { Trash.open() }
            Button("Empty Trash…") { Trash.empty() }
        }
    }

    @ViewBuilder private var appMenu: some View {
        ForEach(item.windows) { window in
            Button((window.minimized ? "◆ " : "") + (window.title.isEmpty ? item.name : window.title)) {
                model.focus(windowID: window.id)
            }
        }
        if !item.windows.isEmpty { Divider() }
        Menu("Options") {
            if item.pinned {
                Button("Remove from Dock") { model.unpin(item) }
            } else {
                Button("Keep in Dock") { model.pin(item) }
            }
            Button("Show in Finder") { model.reveal(item) }
            Button((model.ownPictureApps.contains(item.path) ? "✓ " : "") + "Use App's Own Picture (No Frame)") {
                model.toggleOwnPicture(item)
            }
            if item.pinned {
                Divider()
                Button(model.vertical ? "Move Up" : "Move Left") { model.move(item, by: -1) }
                Button(model.vertical ? "Move Down" : "Move Right") { model.move(item, by: 1) }
                Button("Add Spacer After") { model.addSpacer(after: item) }
            }
        }
        Divider()
        if item.isRunning {
            Button(item.isHidden ? "Show" : "Hide") { model.toggleHide(item) }
            Button("Quit") { model.quit(item) }
            Button("Force Quit") { model.forceQuit(item) }
        } else {
            Button("Open") { model.activate(item, modifiers: []) }
        }
    }
}
