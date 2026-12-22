# Gate operations: live switchover, seals, light-gate timing, DB jobs

## Install a changed gate/lock script without breaking running gates
1. Build the new file in `~/.hermes/cache/scratch/`, `bash -n` / `py_compile` it, and exercise it there (for tan-lock: a copy with load threshold raised, 4 dummy `run --kind light -- sleep 8` jobs, expect 3 RUN + 1 WAIT).
2. Install by `cp new .x.tmp && chmod 775 .x.tmp && mv -f .x.tmp <script>` in `~/.hermes/scripts`. A rename leaves running bash gates on the old inode; an in-place write shifts byte offsets under them.
3. `git commit` only your files (the scripts repo always has other agents' uncommitted edits), then `python3 juno-gate.py seal` immediately. eng-loop alerts on every tick between install and seal, so keep that window to one step.
4. Queue files stay format-compatible: old waiters keep running old code against the same `queue.json`.

## Convert gates already queued on the old code
Queued old-code gates will run the OLD steps when granted (bash keeps the old inode). To move them to the new path:
- Find each: `tan-lock.py status` pid -> `readlink /proc/<pid>/fd/1` (its output file), `ps -o ppid` (its wrapper), `pgrep -P <pid>` (its tan-lock waiter).
- Only convert gates still WAITING; never touch a holder.
- SIGKILL the `bash -c '... > out.md; echo exit=$? > out.done'` wrapper first so it never writes a bogus `.done`, then SIGTERM the gate bash and its waiter, delete the stale `.done`.
- Relaunch the identical command detached (`setsid nohup bash -c "cd <wt> && bash <gate> <wt> > /tmp/gate-<sha>.md 2>&1; echo exit=\$? > /tmp/gate-<sha>.done" &`) so the implementer's poll finds a fresh result in the same files.
- Check each worktree HEAD still equals the queued sha first.
- Put the kill/relaunch in a script file and run `bash file`: an inline `pkill -f`/`pgrep -f ... | xargs kill` matches the calling shell's own command line and kills the tool call. Inline alternative: loop over `pgrep -f <pattern>` and skip any pid whose `ps -o args=` contains `HERMES_RUNTIME` (the tool's own wrapper shell).

## Isolated DB job operations (eng-loop jobs dir `~/.hermes/state/eng-loop/jobs/`)
- A job = `db-<pr>-<sha8>.launch` (names its systemd unit `tanda-ci-db-ci-db-run-<id>` and the full output file), `.out`, `.rc`. eng-loop treats any `db-*.out` without `.rc` as running, and also any live process matching `tanda-ci-db-isolated.sh /`, and then starts NO other DB job.
- Stop a job: `systemctl --user stop <unit from .launch>` (the unit's trap tears down the stack and removes the `.ci-db-run.*` checkout), THEN kill the eng-loop waiter processes `bash -c ( bash .../tanda-ci-db-isolated.sh <wt> <sha> > ...launch ...; for i in $(seq 1 120) ...` by explicit pid. A surviving waiter polls up to 40 min and blocks every other DB job. Delete a leftover `.ci-db-run.*` dir only if `git worktree list` does not list it and no unit runs.
- Retry a job at the same head: move its three records aside (keep as evidence); the next tick starts a fresh one.
- Hold a PR's job at a head (it would fail on a known-broken develop test): write `db-<pr>-<sha8>.out` with a one-line `DB JOB: RED @ <sha8> (held by Hermes: <why>)` and `.rc` = 1. eng-loop alerts once and never restarts that head; a new head (develop merge) starts a fresh job.
- Ordering: eng-loop walks open PRs in ascending number and merges develop into each behind SHIPPED PR, so after every develop merge the LOWER-numbered PR grabs the single DB slot first. When a higher-numbered PR fixes the test that breaks the others, front-load it yourself: merge develop into its worktree, push, `tanda-pre-review-gate.sh`, PATCH the gate block, and hold the lower PR's current head as above; re-check after each develop merge, since every new head of the lower PR starts a job again.
- The job installs with the bun first on its `CLEAN_ENV` PATH and a shared cache `~/.cache/tanda-ci-db/bun-cache`; install retries once inside the single `install` step (the evidence check requires exactly one `install rc=` line, so never add a second step name for a retry).

## 'X changed outside Hermes since it was sealed'
- Read the alert window from eng-loop's cron outputs: `grep ALERT ~/.hermes/cron/output/4f407d07e618/<ts>.md` across the latest files; an alert in a run that started before the seal is not a new edit. Deliveries lag by many minutes and arrive in order, so several stale copies can follow a reseal: answer once, then stay silent unless a run newer than the reseal reports it.
- Compare live hashes with `state/juno-gate/integrity.json` (sha256 per file).
- Find the editor: `git log --format='%h %ad' -- <file>` + file mtime, then search sessions for text from that change: `sqlite3 ~/.hermes/state.db "select session_id,min(timestamp) from messages where content like '%<commit subject phrase>%' group by session_id"` and read `sessions.title/source` (cron sessions are `source=cron`). Profile agents keep their own `profiles/<p>/state.db`.
- Fastest author search when you have the file mtime: bound by time, not content over the whole DB (a full `content like` scan of state.db times out): `timeout 250 sqlite3 -readonly ~/.hermes/state.db "select session_id, datetime(timestamp,'unixepoch','localtime'), substr(content,1,220) from messages where timestamp between strftime('%s','<mtime-3min>') and strftime('%s','<mtime+1min>') and content like '%<file>%'"`. A `local-<hash>` session id is another Hermes chat session (the founder's other window), not an agent: read its last messages; if it resealed (`integrity.json` mtime newer than the file, `integrity()` = `[]`), the alert was its pre-seal tick, so report the change and leave its edit alone.
- Edits from Claude Code sessions are not in Hermes' state.db: grep `~/.claude/projects/*/*.jsonl` for a distinctive token of the change (a new constant name), then read the matching `tool_use` blocks (Bash `cp`/heredoc edits do not show as Edit/Write). Confirm against the file mtime before naming an author.
- Fix the cause (prompt rule for the editing agent), not just the seal.

## Reseal only reviewed content (founder rule)
- `juno-gate.py seal` re-hashes EVERY file in `SEALED`, not just yours: any unreviewed edit in another sealed file gets blessed with it. Before sealing, diff every sealed file against git HEAD and the last integrity backup; if anything you did not write (or did not get reviewed) differs, do not seal: send it for review first.
- Single-file change you made: ask `claude -p --permission-mode plan` (goal, the diff, the abuse/correctness question, APPROVE/REJECT + at most 5 findings), apply its fixes (re-ask after a REJECT), then update only that file's sha256 in `integrity.json` and confirm `integrity()` is clean.
- Review packet for multi-file or foreign edits: `~/.hermes/cache/scratch/seal-review/` with `README.txt` (each file path, what changed, who/what changed it with evidence, base commit) + one `.diff` per change (`git diff HEAD -- <files>`; separate your own same-day edit with `git diff --no-index <backup> <live>`). Ask for keep/change/revert per change, review only.
- Route it to Claude headless, resuming the authoring session as a fork so its history is untouched: `claude -r <session-uuid> --fork-session -p "<review-only prompt>" --allowedTools "Read,Grep,Glob,Write(<dir>/REVIEW.md)"` in the background with notify. Relay the verdict table and any "not provable" file to the founder; seal only on his yes.
- If you sealed by mistake: back up `integrity.json`, restore the affected entries to the sha256 of `git show HEAD:<file>` (alerts return, which is correct), and say so plainly in the next reply.

## Checking whether reviews lost their tests
Juno's sessions live in `profiles/reviewer/state.db` (titles `Review TAN-N ...`). Search messages for the error text and for `(pass)`/`(fail)` lines after the tan-lock call; `state/tan-lock/lock.log` shows `granted light/review pid ... (juno PR<n>)` per test run.

## Light gate timing
- Whole-program `tsc` per package dominates. Warm incremental (`.cache/tsc-*.tsbuildinfo` in the worktree): mobile src about 25 s + tests about 45 s, run in parallel. Cold or right after a develop merge, with 3 light gates and a heavy job on 6 cores: 90-420 s each.
- Lint on changed files only: seconds (eslint start-up about 5-30 s). Related tests: seconds to under a minute.
- Load from one heavy full-suite job alone reaches about 20 on 6 cores, so the light pool's load check (3 x cores) waits while heavy jobs run; it starts anyway after 300 s.
- Report timings honestly against the target: give quiet-box and contended numbers separately.
