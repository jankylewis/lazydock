import SwiftUI

/// One dock tile: icon, running dot, badge, magnify on hover, bounce while launching,
/// click / ⌘-click / ⌥-click, right-click menu, drag to reorder, drop files on it.
struct ItemTile: View {
    let item: DockItem
    @ObservedObject var model: DockModel
    @StateObject private var ui = TileState()

    var body: some View {
        content
            .contentShape(Rectangle())
            .onHover { ui.hovering = $0 }
            .help(item.name)
            .onTapGesture { model.activate(item, modifiers: NSEvent.modifierFlags) }
            .contextMenu { ItemMenu(item: item, model: model) }
            .onDrop(of: [.fileURL, .plainText], isTargeted: $ui.dropTargeted) { model.handleDrop($0, on: item) }
            .modifier(DragSource(item: item))
            .zIndex(ui.hovering ? 1 : 0)
            .onChange(of: item.isLaunching, initial: true) { _, launching in
                if launching {
                    withAnimation(.easeInOut(duration: 0.32).repeatForever(autoreverses: true)) { ui.bouncing = true }
                } else {
                    withAnimation(.easeOut(duration: 0.15)) { ui.bouncing = false }
                }
            }
    }

    @ViewBuilder private var content: some View {
        if item.kind == .spacer {
            Color.clear.frame(width: model.iconSize, height: model.iconSize)
        } else {
            let row = model.vertical ? AnyLayout(HStackLayout(spacing: 3)) : AnyLayout(VStackLayout(spacing: 3))
            row {
                if model.vertical { runningDot }
                icon
                if !model.vertical { runningDot }
            }
        }
    }

    private var runningDot: some View {
        Circle()
            .fill(.white.opacity(0.9))
            .frame(width: 4, height: 4)
            .opacity(item.isRunning && item.kind == .app ? 1 : 0)
    }

    private var icon: some View {
        let size = model.iconSize
        let lift = ui.bouncing ? size * 0.35 : 0
        return Image(nsImage: model.icon(for: item))
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .overlay(alignment: .bottomTrailing) {
                if item.kind == .minimizedWindow {
                    Image(systemName: "macwindow")
                        .font(.system(size: size * 0.26, weight: .semibold))
                        .padding(2)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 4))
                }
            }
            .overlay(alignment: .topTrailing) {
                if let badge = item.badge { BadgeView(text: badge).offset(x: 6, y: -4) }
            }
            .brightness(ui.dropTargeted ? 0.18 : 0)
            .scaleEffect(ui.hovering && model.magnify ? 1.3 : 1, anchor: model.vertical ? .leading : .bottom)
            .offset(x: model.vertical ? lift : 0, y: model.vertical ? 0 : -lift)
            .animation(.easeOut(duration: 0.12), value: ui.hovering)
    }
}

/// Per-tile UI state (hover, bounce, drop highlight).
/// An ObservableObject because the Command Line Tools SDK lacks the @State macro plugin.
final class TileState: ObservableObject {
    @Published var hovering = false
    @Published var bouncing = false
    @Published var dropTargeted = false
}

/// Red count bubble, as on Apple's Dock.
struct BadgeView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(Color.red))
            .fixedSize()
    }
}

/// Apps, folders and spacers can be dragged to a new place in the dock.
private struct DragSource: ViewModifier {
    let item: DockItem

    func body(content: Content) -> some View {
        if item.canBeDragged {
            content.onDrag { NSItemProvider(object: (DockTokens.dragPrefix + item.id) as NSString) }
        } else {
            content
        }
    }
}
