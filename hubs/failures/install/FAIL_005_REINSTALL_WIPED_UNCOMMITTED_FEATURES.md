# FAIL_005: Reinstalling a companion app wiped features that were never committed

Status: open (features being rebuilt from session records)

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
Rebuild the lost files from the earlier sessions' exact edits, on the same branch as the
LazyDock change, then reinstall. (In progress; this entry is updated when done.)

## Guard
Before replacing any installed app:
1. Compare it with what will replace it: the build commit it records, and its visible features
   (menu bar item, windows, Dock picture). An installed build newer than any commit = stop.
2. Keep a copy of the old app (`ditto Old.app Old.app.bak`) until the user confirms the new one.
3. Ask before replacing an app the user uses every day; a rebuild is not a small change.
