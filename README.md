# LazyDock

A macOS dock you can put **anywhere**: drag it to any spot, on any display,
vertical or horizontal. Everything else aims to work like Apple's Dock.

## Install

```zsh
./src/scripts/build_app.sh --install   # checks, build, sign (ad-hoc), copy to /Applications, launch
```

Needs macOS 14+ on Apple silicon and the Swift toolchain (Command Line Tools are enough).
On first launch macOS asks for **Accessibility**: allow it for badges and window lists.
Ad-hoc signing changes on every rebuild, so after a rebuild macOS may ask again.

## Moving it

- Drag the **grip** at the top (left when horizontal), or any empty part of the dock background.
- Drag onto **another display**: it stays there, and each display remembers its own spot.
- Dropped near an edge, it snaps to it. It can never be left off-screen; if a display is
  unplugged, it moves to the main display.
- Menu bar icon or right-click the dock background: **Vertical / Horizontal**, Lock Position,
  Reset Position, Icon Size, Magnification, Add Spacer, Hide macOS Dock, Open at Login.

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
| Minimized windows section, click to restore | yes, app icon instead of a live thumbnail |
| Trash: open, empty (with confirmation), full/empty icon | yes; full icon needs Full Disk Access |
| Badges (unread counts) | yes, read from Apple's Dock via Accessibility |
| Magnification, icon sizes, tooltips | yes; magnification is per icon, no neighbour wave |
| On every Space and over full-screen apps | yes |
| Folder stacks (fan / grid / list) | not yet: click opens the folder in Finder |
| Drag an icon off the dock to remove it | not yet: use Options > Remove from Dock |
| Recent applications section, auto-hide | not yet |
| Live icons (Calendar date, progress bars), app's own dock menu items, attention bounce, Assign to Desktop, Show All Windows | **not possible**: apps draw these only into Apple's Dock through private APIs |

Apple's Dock keeps running in the background (hidden by *Hide macOS Dock*): it still owns
Mission Control, Spaces, Launchpad and the badges LazyDock reads. *Show macOS Dock* restores
your previous setting exactly.

## Layout

```
src/Core     pure logic (geometry, pinned list), no AppKit
src/Checks   check runner for Core: swift run LazyDockChecks
src/App      Main (app + menu), Model, Panel (window + placement), System (Accessibility, Dock), View
src/scripts  build_app.sh
```
