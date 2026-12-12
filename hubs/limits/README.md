# Limits: what macOS does not allow

| Id       | Limit                                                       |
|----------|-------------------------------------------------------------|
| LIMIT_01 | Apple's Dock cannot be turned off; LazyDock hides it        |
| LIMIT_02 | Mission Control always shows Apple's Dock, even when hidden |
| LIMIT_03 | Apps' own Dock extras cannot reach a third-party dock       |
| LIMIT_04 | An app's runtime Dock picture cannot be read by another app |

Next id: LIMIT_05.

## LIMIT_01: Apple's Dock cannot be turned off
The Dock process also runs Mission Control, Spaces, Launchpad and window minimizing, and macOS
restarts it within a second if it quits. Stopping it needs System Integrity Protection off and
breaks those features. LazyDock also reads badges and minimized windows from it. So LazyDock
hides it: auto-hide with a 1000-second delay, given back on quit (BUG_010).

## LIMIT_02: Mission Control always shows Apple's Dock
Seen 2026-12-12: with auto-hide on and the long delay in place, Mission Control still showed
Apple's Dock. No setting changes this. The smallest Dock size (16 pt) is the most that can be done.

## LIMIT_03: Apps' own Dock extras cannot reach a third-party dock
Apps draw these only into Apple's Dock, through private interfaces: the genie animation target
(windows still fly to the hidden Apple Dock), live icons (calendar date, progress bars), an
app's own dock menu items, the attention bounce, Assign to Desktop, Show All Windows.

## LIMIT_04: An app's runtime Dock picture cannot be read by another app
An app may replace its Dock picture while running. Only Apple's Dock receives it; other apps get
the framed file icon. LazyDock offers a per-app option to use the app's raw icon artwork (BUG_012).
Live pictures (redrawn while the app runs, for example a level that follows CPU load) cannot be
matched from the icon file either. Tried 2026-12-12: capturing Apple's hidden Dock window by its
window id returns an empty, fully transparent image, so the picture cannot be copied from there.
The only way left is for the app itself to also write its picture where LazyDock can read it:
the live picture folder (`src/App/System/PictureFolder.swift`). Readback: a test PNG for
Terminal showed within 3 s and went away when the file was removed.
