# Device diagnostics on the Mac rig (release staging build)

Rules for getting evidence out of the release staging build. Each one cost a full device round when it was missed.

## Getting app-side evidence out
- `console.*` is stripped from release builds (`babel.config.js` uses `transform-remove-console` when NODE_ENV=production). Logs written with console never show up in logcat, so reject any diagnostic PR that depends on them.
- Working channel: `(globalThis as any).nativeLoggingHook?.('[TAG] ' + line, 1)` writes to logcat under the ReactNativeJS tag, and the release build keeps it. Stream it to a file on the host for the whole suite (`while true; do adb logcat -v time ReactNativeJS:V *:S >> /tmp/x.log; sleep 1; done`). A file on the device is lost on the next snapshot load.
- Hidden testID'd `<Text>` probes work through a live `uiautomator dump` only when they are mounted after (on top of) the screen stack. Maestro's saved failure hierarchy drops them, so dump while the app is still up.
- expo-file-system's File/Directory API refuses raw `file:///storage/emulated/0/Android/data/<pkg>/...` paths and fails silently. Do not use it for a file the rig is meant to pull.
- `snapshot.sh load` restores the emulator's storage, so anything a flow writes on the device survives only until the next flow.

## Snapshot hygiene
- Re-baseline in this order: restore the DB template, do a fresh omar-test sign-in on the device, confirm the session row exists in the DB, then run `reset-db.sh template` and `snapshot.sh save` back to back. A snapshot whose session is missing from the restored DB gets `refresh_token_not_found` about 40 min later and forces a sign-out, which made a whole suite run invalid.
- If flows pass alone but fail late in the suite, test against session age: run the flow alone on the same snapshot after more than 35 min.

## Fixtures and fallbacks
- Before regenerating the voice clip, read the fixture probe (`source=fixture|mic`). Two clip rewrites were wasted because the fixture never loaded in the release build and audioRecorder silently fell back to the mic.
- Never cap auth calls by returning `session:null`. Callers treat it as anonymous, so sync runs without the user (401s, empty month). That caused the TAN-380 revert.

## Pipeline stalls
- If a PR head moves after a Juno SHIP (rebase or fixup) while its TAN card sits in Ship, nobody re-dispatches Juno. eng-loop now moves the card back to In Review itself (`REQUEUED`). A DM to the reviewer is refused because reviews only run from card dispatch.
- Repeated `not merge-ready: no Juno SHIP` lines for the same PR head are not routine waiting. Check the card's stage and when Juno last reviewed. Never answer them with [SILENT] more than once.
- After any edit to `~/.hermes/scripts/eng-loop.py` (a sealed file), run `python3 ~/.hermes/scripts/juno-gate.py seal`, or eng-loop alerts on every tick.
