# BUG_007: After BUG_006, a "LazyDock dock tile" file appeared

Found: 2026-12-12, user screenshot   Fixed: f3d3840   Status: fixed

## Seen
A 57-byte file named after the private type ("LazyDock dock tile") appeared on the Desktop.

## Cause
Finder saves **any** data dropped on it as a file, whatever its type. Visibility `.ownProcess`
did not stop it. A system drag can never be kept inside the app.

## Fix
Tiles move with a `DragGesture` inside the dock (`ItemTile.swift` `TileDrag`, `DockView.endDrag`).
Nothing goes on a pasteboard. Letting go far from the bar removes the tile, as on Apple's Dock.
Dropping files **from** Finder onto the dock still uses the system drop (file URLs only).

## Family
Every `onDrag` / `draggable` / pasteboard write in the app: none left (the grep in LESSON_01).

## Guard
`src/Checks`: `PinnedList.drop` and `isDraggedOff` checks. Rule in LESSON_01.
