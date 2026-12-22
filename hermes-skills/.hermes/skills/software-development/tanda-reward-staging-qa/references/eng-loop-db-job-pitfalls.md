# eng-loop / DB job / gate pitfalls (learned 22 Dec 2026)

- A Blocked TAN card may be held by juno-gate R5 (same findings repeated across rounds). Check `~/.hermes/state/juno-gate/gate.log` for the card before blaming the implementer; release with `python3 juno-gate.py rca <pr> --cause ... --change ...`, then move the card to In Progress with Juno's exact examples as failing tests.
- Never edit `tanda-ci-db-isolated.sh` while a DB job runs: bash reads the script live.
- Cancel a DB job: `systemctl --user stop tanda-ci-db-*`, kill eng-loop's `bash -c ( bash tanda-ci-db-isolated.sh ...` wrapper (it waits up to 40 min), delete `jobs/db-<pr>-<sha>.*`. A surviving wrapper makes eng-loop's pgrep busy-check block every new DB job.
- `rc=$?` after `if cmd; then ...; fi` is the if's status (0). Capture with `cmd && return 0; rc=$?`. This bug hid typegen-fresh failures, so develop's parity-catalog drifted.
- DB RED triage: `start.log` with `^ERROR:` = migration bug (PR's fault, route to Vale). `none answered after` in integration.log, or `is not ready: unhealthy` in typegen-fresh.log with no migration ERROR = infra; eng-loop reruns it (max 2 per head) and does not route it.
- FAST gate `Cannot find type definition file for 'bun'` = the card worktree lost its `node_modules` symlink to `~/projects/tanda-develop/node_modules`; `tan-pr-update.sh` now restores it.
- A single mobile-test FAST failure: rerun that file alone 3x at the head. Passes = load flake (eng-loop reruns once). Fails deterministically = check it on origin/develop; passes there = semantic clash with a recently merged PR, so route to Vale: fix code, not test.
- 'tamper' alert on a sealed script: check `integrity()`, file mtime vs `integrity.json` mtime, and state.db messages near the mtime. Another Hermes session (local-*) may have edited and re-sealed.
- Before an OTA promote: PRs whose app reads a new column (e.g. #1100 server_updated_at) need the prod migration applied BEFORE the OTA. Native files (modules/*/android|ios, plugins, app.config) on develop mean a full develop promote triggers an EAS store build.
