import SwiftUI

/// The dock bar: grip | pinned | running | separator | minimized windows | Trash.
/// Vertical or horizontal; the whole bar resizes to its content.
struct DockView: View {
    @ObservedObject var model: DockModel
    let settingsMenu: () -> NSMenu

    private var cornerRadius: Double { max(12, model.iconSize * 0.35) }

    var body: some View {
        let stack = model.vertical ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        stack {
            if !model.locked {
                DragArea(showsGrip: true, vertical: model.vertical, canDrag: true, menu: settingsMenu)
                    .frame(width: model.vertical ? model.iconSize : 14, height: model.vertical ? 14 : model.iconSize)
                    .help("Drag to move the dock")
            }
            ForEach(model.snapshot.pinned) { ItemTile(item: $0, model: model) }
            ForEach(model.snapshot.running) { ItemTile(item: $0, model: model) }
            SeparatorLine(vertical: model.vertical, length: model.iconSize * 0.8)
            ForEach(model.snapshot.minimized) { ItemTile(item: $0, model: model) }
            ItemTile(item: .trash, model: model)
        }
        .padding(8)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(.ultraThinMaterial)
                DragArea(showsGrip: false, vertical: model.vertical, canDrag: !model.locked, menu: settingsMenu)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(.white.opacity(0.2)))
        .onDrop(of: [.fileURL, .plainText], isTargeted: nil) { model.handleDrop($0, on: nil) }
        // Clear room on the open side, so magnified and bouncing icons are not cut off.
        .padding(model.vertical ? .trailing : .top, model.iconSize * 0.45)
        .fixedSize()
    }
}

/// The thin line between apps and minimized windows / Trash.
struct SeparatorLine: View {
    let vertical: Bool
    let length: Double

    var body: some View {
        Rectangle()
            .fill(.white.opacity(0.35))
            .frame(width: vertical ? length : 1, height: vertical ? 1 : length)
            .padding(vertical ? .vertical : .horizontal, 6)
    }
}
