# Mac rig: diagnosing release-build failures (lessons, Dec 2026)

## Snapshot validity
- A signed-in snapshot is only valid if its session row exists in the restored DB template. Re-baseline order: restore template -> fresh sign-in on device -> confirm session row in DB -> reset-db.sh template + snapshot.sh save back to back. A session missing from the DB looks like random sign-outs ~30 min later (refresh_token_not_found) and poisons every later flow.
- Re-save the snapshot after every install (load restores the app baked into it).

## Getting data out of a RELEASE staging build
- babel transform-remove-console strips ALL console.* in release: console logs are invisible.
- Hidden testID'd text probes: readable by `adb shell uiautomator dump` while the app is up, but Maestro's saved failure hierarchy drops them, and each flow's snapshot load resets app state.
- Device files: expo-file-system refuses raw /storage/emulated/0/... paths (silent catch); snapshot loads wipe device storage anyway.
- WORKS: `(globalThis as any).nativeLoggingHook?.('[TAG] ' + line, 1)` (logcat tag ReactNativeJS, not stripped) + stream logcat to a host file for the whole suite: `while true; do adb logcat -v time ReactNativeJS:V *:S >> /tmp/tanlock.log; sleep 1; done`.

## React Native gotchas found
- RN's built-in URL (no react-native-url-polyfill in Tanda) has no usable pathname/host/searchParams: any `new URL(x).pathname` check silently fails on device while bun tests pass. Parse by hand.
- Rig Supabase URL has a `/sb` base path (`/sb/auth/v1/token`): never `startsWith('/auth/v1/')`.
- ~127-135 s hangs = Linux TCP connect timeout on a dead socket; supabase-js queues all auth calls behind one lock with no timeout, so one hung /logout or /token blocks setSession/getSession.
- Never bound getSession by returning session:null for a signed-in user: callers send the anon key -> 401s/empty pulls ('numbers may be incomplete').

## Board stall to watch
- When a PR head moves after a Juno SHIP (rebase/fixup) and the TAN card sits in Ship, nothing re-dispatches Juno; eng-loop now requeues the card to In Review (REQUEUED alert). Juno refuses DM review requests: only a card run counts. Never answer repeated 'no Juno SHIP covering <head>' with silence without checking the card stage.
- Editing eng-loop.py trips the seal alert: run `python3 ~/.hermes/scripts/juno-gate.py seal` after.