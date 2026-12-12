import LazyDockCore
import SwiftUI

/// One dock tile: icon, running dot, badge, magnification wave, bounce while launching,
/// click / ⌘-click / ⌥-click, right-click menu, drag to reorder, drop files on it.
struct ItemTile: View {
    let item: DockItem
    /// Centre of this tile along the dock, in bar coordinates.
    let center: Double
    @ObservedObject var model: DockModel
    @ObservedObject var hover: DockHover
    /// Called when a dragged tile is let go, with the pointer in bar coordinates.
    let onDragEnd: (DockItem, CGPoint) -> Void
    @StateObject private var ui = TileState()

    private var size: Double { model.iconSize }

    /// Pointer position along the dock, if it is over the dock.
    private var pointer: Double? { hover.location.map { model.vertical ? $0.y : $0.x } }

    private var scale: Double {
        guard let pointer, item.kind != .spacer else { return 1 }
        return DockGeometry.magnification(distance: abs(pointer - center), tileSize: size, maxScale: model.maxScale)
    }

    private var shift: Double {
        guard let pointer else { return 0 }
        return DockGeometry.magnifiedShift(center: center, pointer: pointer, tileSize: size, maxScale: model.maxScale)
    }

    var body: some View {
        let vertical = model.vertical
        // A dragged tile follows the pointer only, not the magnification wave.
        let shift = ui.dragOffset == .zero ? shift : 0
        return content
            .offset(x: vertical ? 0 : shift, y: vertical ? shift : 0)
            .offset(ui.dragOffset)
            .opacity(ui.dragOffset == .zero ? 1 : 0.8)
            .zIndex(ui.dragOffset == .zero ? scale : 1000)
            .onChange(of: item.isLaunching, initial: true) { _, launching in
                if launching {
                    withAnimation(.easeInOut(duration: 0.32).repeatForever(autoreverses: true)) { ui.bouncing = true }
                } else {
                    withAnimation(.easeOut(duration: 0.15)) { ui.bouncing = false }
                }
            }
    }

    /// Click, right-click, drag and drop. Attached to the icon itself before it is scaled,
    /// so the clickable area grows and moves with the magnified icon you see.
    private func interactive<V: View>(_ view: V) -> some View {
        view
            .contentShape(Rectangle())
            .help(item.name)
            .onTapGesture { model.activate(item, modifiers: NSEvent.modifierFlags) }
            .contextMenu { ItemMenu(item: item, model: model) }
            .onDrop(of: [.fileURL], isTargeted: $ui.dropTargeted) { model.handleDrop($0, on: item) }
            .modifier(TileDrag(item: item, hover: hover, ui: ui, onDragEnd: onDragEnd))
    }

    @ViewBuilder private var content: some View {
        if item.kind == .spacer {
            let length = item.isSmallSpacer ? size / 2 : size
            interactive(Color.clear.frame(width: model.vertical ? size : length, height: model.vertical ? length : size))
        } else {
            let gap = max(1, size * 0.1)
            let row = model.vertical ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
            row {
                if model.vertical { runningDot }
                icon
                if !model.vertical { runningDot }
            }
        }
    }

    private var runningDot: some View {
        Circle()
            .fill(Color(nsColor: Self.dotColor))
            .frame(width: dotSize, height: dotSize)
            .opacity(model.showIndicators && item.isRunning && item.kind == .app ? 1 : 0)
    }

    /// Running-app dot: yellow in Light Mode, green in Dark Mode (follows the system appearance).
    private static let dotColor = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .systemGreen : .systemYellow
    }

    /// 40 % bigger than Apple's dot (5 -> 7), at the user's request.
    private var dotSize: Double { min(5.6, max(3.5, size * 0.18)) }

    /// Drawn at the magnified size and scaled down, so a magnified icon stays sharp.
    private var icon: some View {
        let big = max(size, model.largeSize)
        let lift = ui.bouncing ? size * 0.5 : 0
        let anchor: UnitPoint = model.vertical ? .leading : .bottom
        let picture = Image(nsImage: model.icon(for: item))
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: big, height: big)
            .overlay(alignment: .bottomTrailing) {
                if item.kind == .minimizedWindow {
                    Image(systemName: "macwindow")
                        .font(.system(size: big * 0.26, weight: .semibold))
                        .padding(big * 0.04)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: big * 0.08))
                }
            }
            .overlay(alignment: .topTrailing) {
                // Apple's badge: on the icon's top-right corner, sticking out a little.
                if let badge = item.badge {
                    BadgeView(text: badge, fontSize: big * 0.27).offset(x: big * 0.1, y: -big * 0.08)
                }
            }
            .brightness(ui.dropTargeted ? 0.18 : 0)
        return interactive(picture)
            .scaleEffect(scale * size / big, anchor: anchor)
            .frame(width: size, height: size, alignment: model.vertical ? .leading : .bottom)
            .offset(x: model.vertical ? lift : 0, y: model.vertical ? 0 : -lift)
    }
}

/// Per-tile UI state. An ObservableObject because the Command Line Tools SDK
/// lacks the @State macro plugin.
final class TileState: ObservableObject {
    @Published var bouncing = false
    @Published var dropTargeted = false
    /// How far the tile has been dragged from its place (zero when not dragged).
    @Published var dragOffset: CGSize = .zero
}

/// Red count bubble, as on Apple's Dock.
struct BadgeView: View {
    let text: String
    var fontSize: Double = 10

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, fontSize * 0.42)
            .padding(.vertical, fontSize * 0.08)
            .frame(minWidth: fontSize * 1.45)
            .background(Capsule().fill(Color(red: 1, green: 0.23, blue: 0.19)))
            .fixedSize()
    }
}

/// Apps, folders and spacers can be dragged to a new place in the dock, or off it.
/// A gesture inside the dock, not a system drag: nothing can land in Finder as a file.
private struct TileDrag: ViewModifier {
    let item: DockItem
    @ObservedObject var hover: DockHover
    @ObservedObject var ui: TileState
    let onDragEnd: (DockItem, CGPoint) -> Void

    func body(content: Content) -> some View {
        if item.canBeDragged {
            content.gesture(
                DragGesture(minimumDistance: 4, coordinateSpace: .named(DockView.barSpace))
                    .onChanged { value in
                        ui.dragOffset = value.translation
                        hover.location = value.location
                    }
                    .onEnded { value in
                        ui.dragOffset = .zero
                        onDragEnd(item, value.location)
                    }
            )
        } else {
            content
        }
    }
}
