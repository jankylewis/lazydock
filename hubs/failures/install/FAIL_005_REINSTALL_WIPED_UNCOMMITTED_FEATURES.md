# FAIL_005: Reinstalling a companion app wiped features that were never committed

Status: fixed 2026-12-12 (menu bar duck confirmed by the user)

## Seen
2026-12-12. To make another of the user's apps write its live picture for LazyDock (BUG_012),
that app was rebuilt from its main branch and installed over the running copy. Right after, the
user saw its menu bar item (a duck with a CPU level) was gone; its graphs were gone too.

## Cause
The installed build had been made from a worktree holding uncommitted work: a menu bar item and
history graphs. That worktree was later deleted, so the work existed only inside the installed
app. The install script deletes the old app before copying the new one, with no backup, and no
system snapshot existed. Building "from main" silently dropped everything main did not have.

## Fix
Every Write/Edit/command of the two earlier sessions was replayed from their saved records on a
fresh branch from main, inside a sandbox that blocked writes outside the new worktree, with
screen, Dock and defaults tools replaced by no-ops. The result matched the recorded file sizes
line for line. The LazyDock change went on top (two small conflicts, both sides kept). The old
app was backed up with `ditto` first, then the new build installed; the user confirmed the duck.
Each restored part is now its own commit, so it can no longer live only inside an app.

## Guard
Before replacing any installed app:
1. Compare it with what will replace it: the build commit it records, and its visible features
   (menu bar item, windows, Dock picture). An installed build newer than any commit = stop.
2. Keep a copy of the old app (`ditto Old.app Old.app.bak`) until the user confirms the new one.
3. Ask before replacing an app the user uses every day; a rebuild is not a small change.
4. Never leave work only uncommitted in a worktree that may be deleted: commit it on a branch.
5. A replay of recorded steps must run in a sandbox: some steps wait for a window forever, and
   others write system settings.
