# BUG_011: Pixel-art app icons lost their frame when magnified

Found: 2026-12-12, user screenshot   Fixed: 6f688ee   Status: fixed

Correction (2026-12-12): the fix made LazyDock consistent (framed at every size), but the user's
real complaint was that these apps look different from Apple's Dock. That is BUG_012.

## Seen
At rest, apps with custom pixel-art icons showed framed icons like Apple's Dock. Magnified, the
same apps showed loose, unframed artwork, larger than the frame.

## Cause
The `NSImage` from `NSWorkspace.icon(forFile:)` is backed by the icon service and is fetched again
for each drawn size. At magnified sizes SwiftUI got the raw artwork, not the framed icon.
Readback: rendered through `cgImage(forProposedRect:)`, the icon was framed at 64 to 1024 px.

## Fix
`src/App/Model/DockActions.swift` `flattened`: each icon is rendered once, through the icon
service, into a fixed 512-pixel picture, and that picture is drawn at every size.

## Family
Other system images drawn at changing sizes: Trash icons, the minimized-window symbol, folder
icons. Folders use the same `icon(for:)` path and are flattened too.

## Guard
All file and app icons go through `icon(for:)`; never hand a live workspace icon to SwiftUI.
