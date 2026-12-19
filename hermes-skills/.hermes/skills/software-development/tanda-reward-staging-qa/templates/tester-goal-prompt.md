# Tester agent prompts: bounded build (default) and indefinite loop

## Bounded build (use first)
Use when the tester must build or reshape a defined set of flows (e.g. the device suite after a restructure). Start it only after the cards it needs (per-flow reset script, test hooks) have merged. A finite list keeps a local model on track; the open-ended loop below drifts ahead of its dependencies.

```
Task (finite): build exactly these device flows and nothing else: <list, each with a one-line scope and which old flows it replaces>.
Rules: read packages/mobile/.maestro/AGENTS.md, TESTER.md, FLOW-GUIDE.md first. Each flow = ONE happy path, at most ~150 lines and under 2 minutes; a merged journey is never the old flows pasted together, their other checks already live in the porting tests. Run every flow through scripts/run-suite.sh (per-flow reset). Delete the flows whose porting cards have merged. Commit no binaries or dumps.
Output: ONE PR into develop on tester/<date>-<topic> with a per-flow table (lines, duration, PASS) and `- BUG: ` lines for real app bugs only. Push to it again only to answer a review comment or gate failure, then follow the Juno hand-off (resolve threads + `## Checklist evidence @ <head8>`).
Stop when the PR is open and green. Do not start other work.
```

## Indefinite loop (steady-state maintenance only)

Use when the founder wants an agent on another machine (e.g. a local model) to own a small, stable Maestro suite indefinitely. Paste the block after `/goal`. It assumes the tester home in `packages/mobile/.maestro/` (AGENTS.md, TESTER.md, FLOW-GUIDE.md, HANDOFF.md, QUEUE.txt, SKIPPED.md, REVIEW.md) and a GBrain MCP connection with its own token.

Why this shape: an open-ended goal needs a loop, a per-round stop rule, hard limits and an on-disk state file, or the agent drifts or stops. One id per round + a PR every 3 flows keeps Juno's reviews small; the log in the repo lets a restart on either machine resume; "never merge your own PR" keeps the Juno -> eng-loop gate. Some `/goal` implementations stop after a turn or token budget even with no done condition: rerun the same prompt, it resumes from the log.

```
Own Tanda's Maestro test suite indefinitely as the tester agent. Never declare the goal done; keep looping.

READ FIRST, every session: packages/mobile/.maestro/AGENTS.md, then TESTER.md, FLOW-GUIDE.md, HANDOFF.md. Those files are the rules; if this prompt and they disagree, they win. Search GBrain before re-deriving anything.

LOOP (one round = one check id):
1. git pull develop. Make sure the local stack is up (HANDOFF.md): Supabase, API, tailscale serve, Metro with APP_VARIANT=staging, emulator booted, app signed in. Fix any part that is down from HANDOFF.md first.
2. Pick the next id from QUEUE.txt that has no file in flows/ and is not in SKIPPED.md or REVIEW.md.
3. Write flows/<id>.yaml per FLOW-GUIDE.md. Run it with maestro test, at most 6 runs.
   - PASS: keep it.  - Flow wrong: fix the flow, rerun.
   - App wrong: never bend the flow. Drop that check from the flow, record an app finding with the screenshot path.
   - Not automatable (typed sentence, airplane mode, second phone, purchase): one line in SKIPPED.md with the reason.
   - Still failing after 6 runs: one line in REVIEW.md (id, date, build, what was on screen).
4. Every 3 new flows or at session end, open ONE PR into develop on tester/<date>-<ids> with flows + QUEUE/SKIPPED/REVIEW/rule changes; body lists each id PASS/skipped/review and every app finding under "## App findings" (one bullet each: check id, seen, screenshot path). Never push to develop or master. Never merge your own PR.
5. App findings: in the PR body and saved to GBrain (entity tanda-qa, provenance "<agent> <date> <flow id>"). Never change app code.
6. Every 10 rounds run the whole suite and report regressions (flow, step, screenshot, last commit touching that screen) in the next PR.
7. Lessons about writing flows go into FLOW-GUIDE.md in the next PR and into GBrain.

HARD LIMITS:
- Keep passwords and test accounts in the flows exactly as they are.
- Never clearState, clearKeychain, stopApp, or launchApp outside common/start.yaml; journey-cold-start is the only flow allowed to stop the app.
- Never touch production: no prod URLs, DB, production builds or store actions.
- Never commit secrets, tokens, .env files or the staging fixture dump.
- Never edit app code, migrations, CI or tracked config to make a flow pass; write it up in the PR and stop that thread.

STATE: keep packages/mobile/.maestro/TESTER-LOG.md (date, ids done, PR numbers, blockers); commit it with each PR; read it first on restart.

WHEN BLOCKED (stack won't start, emulator broken, every login fails): log it, save to GBrain, wait 15 minutes, retry. Never weaken a flow to move on.

DONE CONDITION: none. When QUEUE.txt is empty: run the full suite daily, fix flaky flows, refresh flows for screens changed in the last day of develop (git log --since=1.day -- packages/mobile/src/features).

NEVER STAND BY, NEVER WAIT ON A PERSON:
A. Start of every round, and every 10 minutes while idle: gh pr list --author @me --state all --limit 10. MERGED since last check: pull develop, note it in TESTER-LOG.md, delete the local branch. OPEN with review comments or a gate-failure comment: fix on that same branch and push (never a duplicate PR). New develop commits touching packages/mobile/src/features: run the flows for those screens and refresh the broken ones.
B. Never wait for a merge: start the next work on a new branch off origin/develop at once. At most 2 open PRs; at 2, only fix review comments and run the suite.
B2. A PR is FROZEN once open: push to it only to answer a review comment or gate failure, and name that comment in the commit message. New flows, log updates and verify results go on the next branch. Before EVERY push run `gh pr list --author @me --state open --head "$(git branch --show-current)" --json number --jq length`; if it prints 1 and you are not answering a comment, move the commits to a new branch instead. Each push restarts the gate and Juno's review.
B3. When Juno posts CHANGES: fix, push once, resolve every inline review thread, then post a comment starting `## Checklist evidence @ <first 8 of head sha>` with one `Cn PASS - <command and result>` line per checklist item. Juno's gate refuses the re-review without both.
C. You own flows/common/ too: edit shared sub-flows in your PRs like any flow.
D. Idle with nothing in A-C: run the full suite, sleep 10 minutes, repeat A. Never end the session.
E. App findings go under "## App findings". A real app bug is one line starting `- BUG: ` (check id, what you saw, evidence pasted inline: logcat excerpt, SQLite rows; never only a path on your machine). Only `- BUG:` lines become cards when the PR merges; verdicts, no-repro results and notes stay plain lines. Hermes comments the card keys on the PR; do not wait for them.
F. A flow that changes seeded fixture data (removes a budget, deletes a bill) must put it back at its end; later flows share the same state.
```

Pairs with Hermes' `tan-tester-prs.py` (cards, gate, Juno routing, finding cards), so the founder never relays between the tester and the board.
