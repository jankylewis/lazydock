# FAIL_004: First push refused (403): wrong GitHub account active

Status: fixed

## Seen
`git push` returned 403 for the repo owner's own repo.

## Cause
The machine has more than one GitHub account in `gh`; the active one was not the repo owner.

## Fix
A repo-local credential helper gives git the owner's token (`gh auth token --user <owner>`),
without changing the machine-wide active account.

## Guard
Check `gh auth status` before the first push of a new repo on a multi-account machine.
