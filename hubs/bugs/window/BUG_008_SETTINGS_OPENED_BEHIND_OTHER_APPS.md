# BUG_008: Settings opened behind other apps' windows

Found: 2026-12-12, user report   Fixed: 8b85e0a   Status: fixed

## Seen
Choosing Settings… opened the window, but behind other apps; the user had to hunt for it.

## Cause
LazyDock is a menu bar app (`.accessory`). On recent macOS a plain `NSApp.activate()` is a request
that the system may decline, so the window ordered front only inside LazyDock's own layer.

## Fix
`src/App/Main/SettingsWindow.swift`: `activate(ignoringOtherApps:)`, `makeKeyAndOrderFront`, then
`orderFrontRegardless()`; the window also moves to the display under the pointer.

## Family
Every window LazyDock opens: Settings, the Empty Trash alert. The alert is modal and comes to the
front by itself; Settings was the only one affected.

## Guard
Any new window goes through the same show path (activate + orderFrontRegardless).
