# BUG_010: Quitting LazyDock left Apple's Dock hidden

Found: 2026-12-12, user request   Fixed: 8b85e0a   Status: fixed

## Seen
After quitting LazyDock there was no dock at all: Apple's Dock stayed hidden.

## Cause
Hiding was a lasting change to Apple's settings, with no undo on quit.

## Fix
Quit, logout, shutdown and SIGTERM/SIGINT/SIGHUP give Apple's settings back
(`applicationWillTerminate` + signal sources). The next launch hides again if the user chose it.
Readback: running = auto-hide 1, delay 1000; after quit and after `pkill` = both not set.

## Family
A force quit (`kill -9`) or a crash cannot run any code: Apple's Dock stays hidden until
LazyDock starts again (launch repairs it). Documented, cannot be closed.

## Guard
Rule in LESSON_04.
