# LESSON_01: A move inside the app never uses a system drag

A system drag (`onDrag`, `draggable`, `NSDraggingSession`) puts data on a pasteboard that every
app can read. Finder saves any data dropped on it as a file: text became a `.inetloc`, a private
type became a data file. No type or visibility setting kept it inside the app.

**Rule:** a move that should stay inside LazyDock is a gesture (`DragGesture`), not a drag.
Use the system drag only for things meant to leave the app.

**Check:** `grep -rnE '\.onDrag[ ({]|\.draggable\(|beginDraggingSession' src` finds nothing.
