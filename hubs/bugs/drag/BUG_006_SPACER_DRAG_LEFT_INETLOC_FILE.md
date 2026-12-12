# BUG_006: A dragged spacer left a .inetloc file on the Desktop

Found: 2026-12-11, user screenshot   Fixed: f47a268 (incomplete, see BUG_007)   Status: fixed

## Seen
A file `spacer-<id>.inetloc` appeared on the Desktop. It held one line: `lazydock-item:spacer:<id>`.

## Cause
Tiles were moved with a system drag (`onDrag`) that put that text on the drag pasteboard. Letting
go over the Desktop let Finder accept it; it read the text as a URL and saved a web link file.

## Fix
First fix: a private drag type, declared by the app. It was not enough: see BUG_007.

## Family
Anything LazyDock puts on a pasteboard can land in another app.

## Guard
Replaced by the BUG_007 fix.
