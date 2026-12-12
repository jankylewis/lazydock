# BUG_012: Apps with their own Dock picture looked different from Apple's Dock

Found: 2026-12-12, user screenshots   Fixed: see the commit that adds this file   Status: fixed (per app)

## Seen
Some apps with pixel-art icons show unframed pixel art in Apple's Dock. LazyDock showed them as a
framed icon (after BUG_011), and earlier as unframed art only while magnified.

## Cause
These apps set their own Dock picture while running (`NSApp.applicationIconImage`). Apple's Dock
draws that picture as-is. macOS gives other apps only the framed file icon: readback,
`NSRunningApplication.icon` of such an app = the framed icon, not its runtime picture.
No public interface tells whether an app sets its own picture, or what it is (LIMIT_04).

## Fix
Right-click an app > Options > "Use App's Own Picture (No Frame)". For marked apps,
`DockActions.ownPicture` reads the artwork straight from the app's icon file
(`CFBundleIconFile`), which skips the frame macOS adds. Saved per app (`ownPictureApps`).
Readback: with three such apps marked, the capture showed all three unframed, others unchanged.

## Family
Any app whose Dock look is drawn at runtime: custom pictures, badges drawn into the icon,
progress bars. Only the static artwork can be matched; live drawing cannot (LIMIT_03).

## Guard
The option is per app and off by default, so ordinary apps keep Apple's framed icon.

## Live pictures (2026-12-12)
One app draws a live picture (a level that follows CPU load) that is not in its icon file, so
the per-app option could not match it. Fixed with the live picture folder (`PictureFolder.swift`,
LIMIT_04): the app also saves each redraw as `<bundle id>.png`. Readback: after the app was
changed to write the file, LazyDock showed the live picture; the user confirmed it.
