# eng-loop operations

Depth for the Eng-loop merge path section of SKILL.md. Rules already stated there (DB-job path filter, green carry-over, disk floor, CodeRabbit body race, proof-red revert, conflict/RED hand-off, delayed cron deliveries) are not repeated here.

## Editing a sealed script
1. `cp <file> <file>.bak-<reason>` first, so the seal can be checked against a known diff.
2. Edit by temp file + `mv` when a running bash process may be reading it (gate scripts).
3. `python3 -m py_compile` / `bash -n`, then `diff <file>.bak-<reason> <file>` shows ONLY your change.
4. `python3 ~/.hermes/scripts/juno-gate.py seal` in the same step. `seal` re-hashes every SEALED file, so an unreviewed foreign edit elsewhere gets blessed: run `integrity()` (below) before sealing and stop if it lists a file you did not touch.
5. Check: `python3 -c "import importlib.util,sys; s=importlib.util.spec_from_file_location('jg','juno-gate.py'); m=importlib.util.module_from_spec(s); sys.argv=['x']; s.loader.exec_module(m); print(m.integrity())"` -> `[]`.
6. A tamper alert that still arrives afterwards is a queued delivery if the newest file in `~/.hermes/cron/output/<eng-loop job id>/` no longer has it; answer once, then stay silent on the copies.
7. Quote a fix to the founder from a scratch diff (line count, each behaviour that changes), never from memory: his yes covers only what was described. What the review adds beyond it (sibling call sites, extra alerts, hazards in old code) goes back to him as a proposal; a reviewer's recommendation is not his approval.
8. Build and test on a scratch copy: the tests that load eng-loop.py take its path as `argv[1]`. Write the test first and run it red on the live file. Run the whole suite against the FINAL copy right before installing; a suite result older than the last edit proves nothing.
9. Review before install (`claude -p --permission-mode plan` in the scratch dir with before, after, the diff, the test and the replay data). After applying its findings, ask a second pass on the final diff so the sealed bytes are the reviewed bytes.
10. Install and seal in one script, in the same second (`cp` to a temp name, `mv -f`, `juno-gate.py seal`), after checking `integrity()` is `[]` and the live file still equals the copy you started from. The sweep+tick cron (`juno-gate-sweep.sh`) runs at about :30 of every second minute.
11. Live proof without a manual tick (`tick()` has no overlap guard): a `silent (empty output)` run in `~/.hermes/cron/output/4f407d07e618/` after the install plus a newer `state/eng-loop/finalize.json` shows the installed file ran. `eng-loop.py explain <open pr>` is the no-write smoke run.
12. A sealed file can differ from git HEAD by an older hunk that was sealed but never committed (`git status` shows `M` while `integrity()` is clean). Trace it by mtime to its session, put it in the review as a second item, and commit it separately as found (`git apply --cached <that hunk>`), so your own commit holds only your change.

## Tamper alert on a file Hermes did NOT edit
Treat it as real.
1. `stat -c '%y' <file>` for the time of the write.
2. Find the writer in each agent's session store, read-only: `sqlite3 "file:~/.hermes/profiles/<p>/state.db?mode=ro" "select id,session_id,substr(coalesce(tool_calls,content),1,400) from messages where id > (select max(id)-3000 from messages) and coalesce(tool_calls,content) like '%<file name>%' order by id desc"` (implementer and reviewer first; `~/.claude/projects/*/*.jsonl` for Claude Code sessions).
3. Review the change on its merits; keep or restore from the `.bak`, then seal (procedure above).
4. Close the route in `agent-gate-tamper-guard.py`: `GATE_FILES` must list EVERY script in juno-gate.py `SEALED` (they drift apart when a script is sealed but not guarded), and the any-route rule refuses a command that names a gate file AND contains a write primitive anywhere (`.write(`, `write_text`, `open(..,'w')`, `.replace(`, `sed -i`, `perl -i`, tee/cp/mv/rm/chmod/truncate/`ln -s`). A filename-after-`open(` regex alone misses `f='x.py'; open(f,'w')`.
5. Test the rule against the offending command (must BLOCK) and against `grep`, `sed -n`, and running the gate with `> out.md` (must allow) before sealing the guard itself.
6. Tell the founder who edited what, whether the change was kept, and what now blocks that route.

## Setting a build order the founder names
The warden starts queued cards by (`first` flag in `~/.hermes/state/aimpoint-warden.json` `queued[KEY]`, then priority high-first, then oldest `createdAt`). Card priority accepts only 0-3, so a long order cannot be encoded in priority alone: give the next card `first: True` (edit the JSON under `fcntl.flock` on `~/.hermes/state/aimpoint-warden.lock`, temp file + `os.replace`), remove stale `first` flags from the others, and spread the rest over 3/2/1 so ties fall the right way by age. Cards already held in a slot keep running; the order only decides the next start. Card comments are not readable through the API (GET `/comments` is 405): read a card's recent history in `aimpoint-warden.log`, `sessions/merge-loop.log` and the PR's review threads.

## Board hygiene the loop does not cover
- Juno follow-ups started by `tan-start-card.py` often sit in Blocked with no blocker. Read the card: a test-provable one goes to Ready or Todo (device items belong in the handoff, never a block). The warden starts a Vale-owned Ready card (no waitingOn) into a free slot (Todo + wake); before 22 Dec nothing consumed Ready and cards sat there 15-22 h.
- `tan-start-card.py` never copies a card: it assigns the original to Vale with its creator's key (copy only if that key gets 403). Old twins (Juno original in Backlog + Hermes copy) are cancelled pointing at the copy that carries the work.
- A card in Blocked whose PR has a Juno CHANGES verdict and no push since: move it to In Progress with "address Juno's findings" and list the HIGH findings in the note.
- A DB-job RED on a check the PR never touched (e.g. `db-parity` on another PR's column) is develop's fault. Put the one-line fix in ONE PR and tell the other PR's implementer not to copy it; two PRs adding the same allowlist line in different words conflict with each other on merge.

## Release-pipeline PRs (founder decision, block first)
A PR that changes `runtimeVersion`, `updates.codeSigning*`, or CD fingerprint/route logic changes what every installed user receives:
- `runtimeVersion: { policy: 'fingerprint' }` replacing a fixed version: no OTA published after it reaches any already-installed store binary until users update.
- Code signing: binaries built with the certificate reject unsigned OTAs, so the private key must exist as the `EAS_UPDATE_PRIVATE_KEY` GitHub secret (generated and stored by Hermes or the founder, never pasted in chat) before any signed binary ships.
- A newly fingerprinted platform has no CD cache entry: the first master push misses, blocks the OTA and starts a native build.
Block it with a file-level review thread (the line must be inside the diff, else HTTP 422; line 1 of a new file always works), give him hold / merge / partial options with a recommendation (ship together with the next store build), and keep the rest of the board moving.

## Selective promote
Procedure in `prod-release-selective.md` §0; runner `~/.hermes/scripts/promote-go.sh <pr>` (CircleCI wait, merge, CD watch, OTA list, Fly deploy, public checks).
