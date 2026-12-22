# eng-loop alert triage: pitfalls

- **Card Blocked plus a warden "still Blocked" alert:** grep `~/.hermes/state/juno-gate/gate.log` for the card or PR first. An R5 hold (repeat findings) means Hermes owes `python3 juno-gate.py rca <pr> --cause ... --change ...` before Juno can re-review. Don't blame the implementer before checking this.
- **FAST gate fails with `Cannot find type definition file for 'bun'`:** the card worktree has lost its `node_modules` symlink to `~/projects/tanda-develop/node_modules`. `tan-pr-update.sh` now restores it. Scan every worktree under `~/.herdr/worktrees/tanda/` for missing links.
- **A single test fails in a large gate run:** rerun it alone 3 times at the same head with `bun test --max-concurrency 1 <file>`.
  - Passes every time: load flake. The eng-loop re-run clears it.
  - Fails every time: run it on an `origin/develop` worktree. If develop passes, the PR clashes with a recent merge. Route that to Vale with the exact assertion, and tell Vale to fix the code, not the test.
  - A 5 s timeout is a flaky test. File a test-only card.
- **DB job RED with 29 suites reporting "no live Postgres":** read `start.log` for `ERROR:`. A broken migration leaves Postgres down. That's a real code fault, not infra.
- **`typegen-fresh` RED with a stale `parity-catalog.generated.json`:** the drift comes from develop, not the PR. Before the 22 Dec `rc=$?` fix, earlier greens masked it.
- **Never edit `tanda-ci-db-isolated.sh` while a DB job is running.** Bash reads scripts as it executes them, so the edit can corrupt the live job.
- **A tamper alert on a sealed script you didn't edit:** another Hermes session (`local-*` in `state.db`) may have edited and re-sealed it. Query `state.db` messages in that time window and check `integrity()` before treating it as a real tamper.
- **`tan-card.py new "<title>" <file>`:** the description file must contain `Seen:`, `Build:`, `Steps:`, `Expected:`, `Evidence:`, `Suspect:` and `Device path:`, plus a `device:` line under "Done when".
- **Native files** (`modules/*/android|ios`, plugins, `app.config`) on develop change the fingerprint, so a full-develop promote becomes an EAS store build. Use an OTA cherry-pick or a store promote, as the user chooses.
