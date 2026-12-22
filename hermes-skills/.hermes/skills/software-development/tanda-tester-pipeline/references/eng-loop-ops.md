# eng-loop operations: stalls, DB jobs, gate scripts

Use when eng-loop cron lines repeat without progress, a DB job is refused/RED, or a sealed gate script needs a change.

## Reading cron alerts
- eng-loop deliveries queue while a turn is open and arrive minutes late. Before acting on an ALERT, read the newest run file in `~/.hermes/cron/output/4f407d07e618/` (run time in the name): if the newest run lacks the alert, it is stale, stay silent.
- Routine lines ("behind develop", "gate block is stale", "no Juno SHIP" on a fresh head) need no reply. Reply only for merges, new PRs (classify: native / server / migration / JS-only), real alerts, or a line repeating >15 min on the same head (check the card stage).

## Sealed gate scripts
- After ANY edit to a sealed script (`SEALED` list in `juno-gate.py`), run `python3 -m py_compile <file>` then `python3 juno-gate.py seal` in the same command, or the next ticks raise "changed outside Hermes". Verify with `integrity()` returning `[]`.
- A new gate script goes into BOTH `SEALED` (juno-gate.py) and `GATE_FILES` (agent-gate-tamper-guard.py), then seal.
- A real tamper alert (you did not edit it): find the writer in the agent profile DBs (`sqlite3 file:<profile>/state.db?mode=ro` on `messages` mentioning the script name) before resealing. Review the change; keep it only if correct, then seal. The guard refuses any command that names a gate file AND uses a write primitive (`.write(`, `open(..,'w')`, `.replace(`, `sed -i`, `perl -i`, `tee`, `cp`, `mv`, `rm`, `chmod`, `truncate`): agents ask Hermes for gate changes.
- `tanda-proof-red.py` reverts the PR's non-test files during its run; it must turn SIGTERM/SIGHUP into `sys.exit` so its `finally` restores them. A worktree left with source files reverted to the merge base and new files deleted = an interrupted proof-red: confirm each file equals the merge base, then `git checkout HEAD -- .`.

## PR body gate block
- CodeRabbit rewrites the PR body about 1 s after a push from a copy read before our PATCH, silently restoring the old gate block. `tan-pr-body.py` must write, wait ~25 s, re-read, and rewrite (bounded tries). A "gate block is stale" line that persists after a reported PASS: check the body's edit history (GraphQL `userContentEdits`) for the overwriter.

## Isolated DB jobs
- Disk: the job installs deps and starts a Supabase stack (~7.5 GB) and checks an 8 GiB floor between steps, so start needs ~16 GB free. Safe to clear: `uv cache clean`, `~/.npm/_cacache`, `~/.npm/_npx/<hash>` dirs not used by a running process, `~/.cache/tanda-ci/bun-install-cache`, `~/.bun/install/cache`, `/tmp/metro-cache`, unused non-Supabase Docker images. NEVER touch the dangling volumes `supabase_db_tanda` / `supabase_storage_tanda` (dev data the job fingerprints). Deleting project checkouts needs the founder's OK.
- After a REFUSED (disk) result, move `db-<pr>-<sha8>.*` from `~/.hermes/state/eng-loop/jobs/` aside; eng-loop restarts the job next tick.
- A GREEN must be posted as the PR comment `## Isolated DB job @ <sha8>` even if the PR moved behind develop meanwhile; eng-loop posts every finished GREEN each tick (`post_finished_db_greens`).
- Carry-over: a GREEN at an earlier head counts for the current head when the diff between them touches no `supabase/`, `*.sql`, `packages/server|shared/`, `scripts/`, deps, or mobile `database/migrations|schema`. Otherwise a fresh job runs (~30-40 min, serial).
- Local SQLite schema changes (`packages/mobile/src/services/database/migrations/`, `schema.ts`) and parity scripts also trigger the DB job, because `db:parity` compares SQLite with Postgres; a device-only column needs a `localOnly` entry in `scripts/parity-allowlist.ts`, a server-only one `remoteOnly`.
- A RED that comes from develop itself (another merged PR broke parity): fix it in ONE open PR, and tell the other PRs' cards not to add a duplicate (identical-intent edits conflict later).

## Migration versions
- Agents reuse round placeholder versions (`…100000`, `…120000`). The pre-review gate step `migration-version` (`tanda-migration-version-check.py`) fails a new supabase migration whose version is on develop or in another open PR; eng-loop also refuses the merge. On a collision, put a blocking review THREAD (not a comment: comments don't block eng-loop) on the newer PR asking for `date -u +%Y%m%d%H%M%S`, and resolve it once renamed.

## Card hygiene
- eng-loop hands develop-merge CONFLICTS and real DB-job REDs back to the implementer card automatically. If a card still sits at Ship/Blocked with no worker: conflict -> In Progress with the files; pushed after CHANGES -> In Review; Blocked only for a device item -> Ready/In Progress (device rule).
