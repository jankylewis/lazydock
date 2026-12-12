# LazyDock

A macOS dock you can put **anywhere**: drag it to any spot, on any display,
vertical or horizontal. Everything else aims to work like Apple's Dock.

## Install

```zsh
./src/scripts/build_app.sh --install   # checks, build, sign, copy to /Applications, launch
```

Needs macOS 14+ on Apple silicon and the Swift toolchain (Command Line Tools are enough).
On first launch LazyDock copies your macOS Dock: same apps, spacers, size, magnification and
orientation. macOS then asks for **Accessibility**: allow it for badges, minimized windows and
window lists. The build signs with your first local code-signing identity when there is one, so
the permission survives rebuilds; with ad-hoc signing (`LAZYDOCK_SIGN_IDENTITY=-`) it resets each build.

## Moving it

- Drag any empty part of the dock background (a small bar shows at the top while the pointer is on the dock).
- Drag onto **another display**: it stays there, and each display remembers its own spot.
- Dropped near an edge, it snaps to it. It can never be left off-screen; if a display is
  unplugged, it moves to the main display.
- Drag any **corner** out or in to resize, like a window; the opposite corner stays put.
- **Settings…** (menu bar icon, or right-click the dock background): icon size, magnification on/off
  and magnified size (up to 256 pt), vertical / horizontal, lock, indicators, hide/show macOS Dock,
  copy layout from macOS Dock, open at login.

## Parity with Apple's Dock

| Feature | LazyDock |
|---|---|
| Pinned apps, running apps with dots, separator, Trash | yes |
| Click to open/switch, ⌘-click Show in Finder, ⌥-click switch and hide | yes |
| Bounce while an app launches | yes |
| Right-click: window list, Options (Keep in Dock, Show in Finder), Hide/Show, Quit, Force Quit | yes |
| Drag to reorder; drop an app or folder on the dock to pin it | yes |
| Drop files on an app (open with), on a folder (move/copy), on the Trash (trash) | yes |
| Spacers | yes |
| Minimized windows section (⌘M puts a window there), click to restore | yes, the same list as Apple's Dock; app icon instead of a live thumbnail |
| Trash: open, empty (with confirmation), full/empty icon | yes; full icon needs Full Disk Access |
| Badges (unread counts) | yes, read from Apple's Dock via Accessibility |
| Magnification wave (neighbours grow and move apart), icon sizes, tooltips | yes |
| Glass background, spacers, Apple's item order | yes (Liquid Glass on macOS 26+) |
| On every Space and over full-screen apps | yes |
| Folder stacks (fan / grid / list) | not yet: click opens the folder in Finder |
| Drag an icon off the dock to remove it | yes (no puff-of-smoke animation) |
| Recent applications section, auto-hide | not yet |
| Genie animation into LazyDock (it still flies to Apple's hidden Dock), live icons (Calendar date, progress bars), app's own dock menu items, attention bounce, Assign to Desktop, Show All Windows | **not possible**: apps draw these only into Apple's Dock through private APIs |

Apple's Dock keeps running in the background (hidden by *Hide macOS Dock*): it still owns
Mission Control, Spaces, Launchpad and the badges LazyDock reads. *Show macOS Dock* restores
your previous setting exactly.

## Live Dock pictures from other apps

macOS gives an app's runtime Dock picture only to Apple's Dock. An app can also save it as
`~/Library/Application Support/LazyDock/Pictures/<bundle id>.png` (write to a temporary name,
then rename). LazyDock checks every second, shows it while the app runs, and goes back to the
normal icon when the app quits or the file is removed. LazyDock creates the folder at launch,
so an app can write only when the folder exists.

## Layout

```
src/Core     pure logic (geometry, pinned list), no AppKit
src/Checks   check runner for Core: swift run LazyDockChecks
src/App      Main (app + menu), Model, Panel (window + placement), System (Accessibility, Dock), View
src/scripts  build_app.sh
hubs/        every bug, failure, lesson and macOS limit, by family (see hubs/README.md)
```
