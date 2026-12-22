# eng-loop alert triage (DB jobs, FAST gate, Blocked cards)

Rules learned on the TAN board. Each is a rule plus the reason for it.

## FAST gate FAILED on a develop merge
- Run the failing test alone in the card worktree at the same head, 3 times (`bun test --max-concurrency 1 <file>`). If it passes every time, it's a load flake and eng-loop's auto re-run clears it. If it fails every time, run it on a fresh `origin/develop` worktree. Passing on develop means the PR clashes with a newly merged PR: send it to Vale with the exact Expected/Received, and say "fix the code, not the test".
- A test that fails once in 3 alone at about 5000 ms (bun's default timeout), usually a whole-tree source scan, will keep tripping gates under DB-job load. File a test-only card: make the scan fast plus an explicit timeout, with the assertion kept just as strong. Don't just let the re-run absorb it.
- `Cannot find type definition file for 'bun'` means the card worktree lost its `node_modules` symlink, so it's an environment fault. Card worktrees share `~/projects/tanda-develop/node_modules`. `tan-pr-update.sh` now restores the link before it gates; scan all card worktrees for the same gap when it happens.

## Isolated DB job RED
- Read `summary.log` (`<step> rc=N` lines) first, then the failing step's log.
- 29 suites fail with `requires a live Postgres ... none answered`: first check `start.log` for `ERROR:`. A migration error (for example `DROP TRIGGER ... ON` a table that an earlier migration dropped; `IF EXISTS` covers only the trigger) is the PR's fault, and it would fail prod too. With no `ERROR:`, it's infra, and eng-loop reruns it at most 2 times per head.
- `typegen-fresh` failing with `supabase_storage_tanda-ci container is not ready: unhealthy` after every migration applied is infra, not code. eng-loop classifies it as infra (no Vale handoff) and reruns it.
- `typegen-fresh` drift in `parity-catalog.generated.json` that the PR didn't cause comes from develop. Tell Vale, so fixes aren't duplicated across PRs.
- New server-only columns need `db:typegen` regenerated and the column added to `remoteOnly` in `scripts/parity-allowlist.ts`.
- A green carries over to a new head only when the diff is a develop merge with no `supabase/` or server changes. If the head moves to a commit bringing another PR's migration, the running job's result is useless: cancel it (procedure below) so the right head gets the slot.
- No DB job starts while the PR is behind develop, and none starts while eng-loop's busy check (`pgrep -f "tanda-ci-db-isolated.sh /"`) matches anything. If a PR shows "no isolated DB JOB" for ticks and nothing is running, look for a leftover `bash -c ( bash .../tanda-ci-db-isolated.sh ...` wrapper.

## Cancelling a DB job
1. `systemctl --user stop <tanda-ci-db-* unit>`: the trap tears the stack down; confirm `docker ps | grep -c tanda-ci` is 0.
2. Kill eng-loop's wrapper shell(s) by PID (`pgrep -af "tanda-ci-db-isolated.sh /"`). It waits up to 40 min for `DB JOB:`, and while it lives the busy check blocks every new job.
3. Delete `~/.hermes/state/eng-loop/jobs/db-<pr>-<sha8>.*`, so a killed run isn't read as RED.

## Script edits and tamper alerts
- Never edit `tanda-ci-db-isolated.sh` while a DB job runs, because bash reads the script while it runs. Re-seal after every edit to a sealed script (`python3 juno-gate.py seal`). Tamper alerts queued between the edit and the seal are expected; check that `integrity()` returns `[]`.
- A tamper alert you didn't cause: before suspecting an agent, find the writer. The file mtime plus `sqlite3 -readonly ~/.hermes/state.db` messages in that minute that mention the file name show whether another Hermes session (another chat of the founder's) made the edit and re-sealed it. Leave another session's edit alone unless it breaks something.
- In bash, `rc=$?` after `if cmd; then ...; fi` gives the status of the `if`, not of `cmd`. Use `cmd && return 0; rc=$?`. That bug once reported failed `typegen-fresh` as green for hours, so after such a fix, expect real drift to surface on the next PRs.

## Card Blocked or warden "still Blocked"
- Check `~/.hermes/state/juno-gate/gate.log` for an R5/R8 hold before blaming the implementer. R5 (findings repeated across rounds) waits until Hermes runs `juno-gate.py rca <pr> --cause ... --change ...`. Then move the card to In Progress, and put the reviewer's exact examples in it as failing tests to write first. Check the delta since the last round with `git log`: a develop-merge-only push is not a fix round.

## Merge summaries (what to tell the founder)
- For each merge, list its file paths (`gh pr view N --json files`) and classify it: JS-only (OTA), native (`modules/*/android|ios`, `plugins/`, `app.config.ts`, which means store build, never OTA), or prod migration / server route (Fly + `db push` at promote).
- Flag order dependencies: an app change that reads a new column (for example a sync cursor) needs its prod migration applied before the OTA. An app change that reads an existing RPC needs nothing; check `origin/master:supabase/migrations` before claiming a server dependency.
