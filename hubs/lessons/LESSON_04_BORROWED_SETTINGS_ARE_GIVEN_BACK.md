# LESSON_04: Change another app's settings only while running; save its values once

LazyDock hides Apple's Dock by writing `com.apple.dock` settings. That is borrowing the user's
settings, and it must be given back.

**Rules:**
- Save the other app's values (including "not set") once, before the first change; never again
  while the change is in place (BUG_009).
- Give them back on every exit LazyDock can see: quit, logout, shutdown, SIGTERM (BUG_010).
- On launch, repair what a crash left behind.
- Keep the user's choice ("hide") separate from the current state ("hidden now").
