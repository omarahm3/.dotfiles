# Aimpoint board fetch: completeness, snapshots, diagnosis

## API facts (read in `~/apps/aimpoint/src/app/api/v1/tasks/route.ts`)
- `GET /api/v1/tasks` sorts `updatedAt` desc and clamps `limit` to 1..200 (default 50). No offset, no cursor, no total count. Archived cards are excluded unless `archived=true`.
- `status=` with `project=` accepts the status id (safest: Todo and Ready share stage `unstarted`) or name. `GET /api/v1/statuses?project=TAN` gives `{id, name, stage}` in board order; stages `done`/`cancelled` are closed.
- MCP `list_tasks` has the same 200 cap.

## The client (`~/.hermes/scripts/aimpoint_card.py`)
- `board(project, closed_days=None)` -> `[(status, cards)]`; status carries `total` and `full` (total is a floor, 200+). One call per status. Raises `Incomplete` when an open status returns a full page, when a closed window may be cut short, or when a card appears in two statuses on 3 fetches running (it moved mid-fetch; retried first).
- `tasks(project)` = flat list of the same. `tan-status` and `aimpoint-warden` use it.
- Completeness proof without a totals endpoint: every open status returned fewer than 200 rows, every row has the queried statusId and no archivedAt, no key in two statuses. Cross-check: open + Done + Cancelled totals equal a whole-project fetch while the project is under 200.
- Still capped (by design, recent sessions only): `key_for()` maps a run's task id through `?limit=200`.

## Board file for another agent
- `tan-board [--days 7] [-o FILE]` (symlink in `~/.local/bin`), also `tdx board` for Tandaest (Mac, reaches the VPS only via `vps ...`). `-o` writes temp + `os.replace`; failure prints `tan-board: FAILED, nothing written` and exits 1.
- Mac-side writer (not reachable from the VPS): `vps tdx board > data/aimpoint.md.tmp && mv data/aimpoint.md.tmp data/aimpoint.md`. Documented in the Tandaest package `~/temp/maestro/openclaw/workspace/AGENTS.md`; the Mac picks up package edits only on the next `install.sh`.

## Diagnosing "my board file is missing cards"
1. Find the writer before patching: `grep -rl aimpoint.md` in `~/.hermes/scripts`, `~/temp/maestro`, the rig dir; `find / -xdev -name aimpoint.md`. If it is not on the VPS it runs on the Mac.
2. Stale or truncated? Compare the file's card count with the highest card number and creation time of the missing cards. Missing cards numbered above the file's count, or created after it was written, mean the snapshot is old, not cut; cards whose status changed minutes ago mean a stale or racing snapshot. Fix the cap anyway if the project is near 200.
3. Prove it live: `tan-board` and `tan-status` must show the same per-status counts at the same minute.

## Committing in `~/.hermes/scripts` with other work in progress
The repo usually has other workstreams' uncommitted edits. Commit only your hunk: `git diff -U0 FILE` -> keep your hunk -> `git apply --cached --unidiff-zero hunk.patch`, then `git add` your own new files and commit. Never `git add` a file someone else is editing, never stash. Check `SEALED` in `juno-gate.py` first; reseal only if you touched a sealed file.
