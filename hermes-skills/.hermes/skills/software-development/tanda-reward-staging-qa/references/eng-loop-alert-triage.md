# eng-loop alert triage (lessons, Dec 2026)

- Card Blocked / warden 'still Blocked': first check ~/.hermes/state/juno-gate/gate.log for an R5/R8 hold (repeated findings need `juno-gate.py rca <pr> --cause ... --change ...`). Don't blame the implementer before you've checked it.
- FAST gate single-test FAIL: rerun that file alone 3x in the card worktree (`bun test --max-concurrency 1 <file>`). Passes = load flake (eng-loop reruns once). Fails on PR head but passes on origin/develop = semantic clash between PRs -> card to Vale with exact Expected/Received, 'fix code, not test'. Timeout (>5000 ms) flakes -> file a test-only card.
- typecheck 'Cannot find type definition file for bun' = card worktree lost its node_modules symlink (-> ~/projects/tanda-develop/node_modules). tan-pr-update.sh now restores it.
- DB job RED: read summary.log rc per step + start.log. Migration `ERROR:` in start.log = PR fault (Postgres never starts -> fake 'no live Postgres' suites). 'none answered' with no migration ERROR / disk REFUSED = infra; eng-loop reruns twice, never routes to Vale.
- New server-side columns: need db:typegen commit + remoteOnly entries in scripts/parity-allowlist.ts.
- Never edit tanda-ci-db-isolated.sh while a DB job runs: bash reads the script live.
- Tamper alert on a sealed script you didn't edit: check state.db messages for another Hermes session (local-*) editing it before treating it as agent tamper; integrity() == [] after their seal = fine.
- Promote planning: any native file on develop (modules/*/android|ios, plugins, app.config) changes the fingerprint -> cd.yml does a full EAS build; OTA promote must cherry-pick around them.
