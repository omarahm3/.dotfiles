# Isolated DB job / eng-loop pitfalls

- Before blaming Vale for a Blocked card, grep ~/.hermes/state/juno-gate/gate.log for an R5/R8 hold: R5 (repeat findings) needs `juno-gate.py rca <pr> --cause ... --change ...` from Hermes before Juno re-reviews.
- Classify a DB RED before routing it. Infra (rerun, never to Vale): `REFUSED: free space`, `none answered after 60s` in integration.log, `container is not ready: unhealthy` in typegen-fresh.log. NOT infra: any `^ERROR:` in start.log (a broken migration also leaves Postgres down, e.g. DROP TRIGGER ... ON a dropped table).
- `rc=$?` after `if cmd; then ...; fi` reads the if's status (0). Use `cmd && return 0; rc=$?`. This bug masked typegen-fresh failures and let a stale parity-catalog.generated.json reach develop.
- Never edit tanda-ci-db-isolated.sh while a job runs: bash reads the script live.
- To cancel a DB job: `systemctl --user stop tanda-ci-db-*`, kill eng-loop's `bash -c ( bash tanda-ci-db-isolated.sh ...` wrapper (it waits up to 40 min and keeps eng-loop's pgrep busy-check true), then delete jobs/db-<pr>-<sha>.*.
- A FAST-gate failure: rerun the failing test alone 3x at the same head. Passes = load flake (eng-loop retries). Fails every time = check origin/develop; if develop passes, it's a semantic clash between PRs -> card back to the implementer, fix code not test.
- Card worktrees share ~/projects/tanda-develop/node_modules via symlink; a missing link gives `Cannot find type definition file for 'bun'` (tan-pr-update.sh now restores it).
- A tamper alert on a sealed script may come from another Hermes session (check state.db messages around the file mtime) — verify `integrity()` before acting.
- Promote order: when the app reads a new column (e.g. server_updated_at pull cursor), apply prod migrations BEFORE the OTA.
