# Mac rig: diagnosing release-build failures (lessons, Dec 2026)

## Snapshot validity
- A signed-in snapshot is only valid if its session row exists in the restored DB template. Re-baseline order: restore template -> fresh sign-in on device -> confirm session row in DB -> reset-db.sh template + snapshot.sh save back to back. A session missing from the DB looks like random sign-outs ~30 min later (refresh_token_not_found) and poisons every later flow.
- Re-save the snapshot after every install (load restores the app baked into it).

## Getting data out of a RELEASE staging build
- babel transform-remove-console strips ALL console.* in release: console logs are invisible.
- Hidden testID'd text probes: readable by `adb shell uiautomator dump` while the app is up, but Maestro's saved failure hierarchy drops them, and each flow's snapshot load resets app state.
- Device files: expo-file-system refuses raw /storage/emulated/0/... paths (silent catch); snapshot loads wipe device storage anyway.
- WORKS: `(globalThis as any).nativeLoggingHook?.('[TAG] ' + line, 1)` (logcat tag ReactNativeJS, not stripped) + stream logcat to a host file for the whole suite: `while true; do adb logcat -v time ReactNativeJS:V *:S >> /tmp/tanlock.log; sleep 1; done`.

## A request the app sends that "never reaches the server"
The API (`/tmp/api.log`) logs a request only when it COMPLETES, so a server hang and a request lost on the phone look identical. Split them in this order:
1. Direct: the app's exact body (incl. `vaults`, `accepts`, `captureId`) with a real token, curl to `127.0.0.1:3002`, and again through the app's real origin `https://<mac>.<tailnet>.ts.net:10000` (bare host without `:10000` 404s), HTTP/1.1 and HTTP/2. Fast both ways = not server, not body, not Tailscale.
2. START-logging proxy: a ~25-line Bun reverse proxy on `:3003 -> :3002` that logs START/BODY/END per request; point `tailscale serve --bg --https=10000 http://127.0.0.1:3003` at it (the `/sb` route to `:54321` stays). Run the flow alone and diff which app requests started. Supabase side: Kong log (`~/.kiri/bin/docker logs --since ... supabase_kong_tanda`, drop `bun/` user agents). Point serve back to `:3002` once the card is proven.
3. On-device network probe during the flow: `adb shell "nc -z -w2 <origin-host> 10000"` every 1 s into a host log, lined up against logcat (`MPEG4Writer` audio stop, `resolv` errors). It catches blips an idle check never shows. The probe itself keeps the network busy and can hide the bug: confirm with 2+ runs WITHOUT it before concluding.
4. Save logcat per run when repeating a flow to catch an intermittent failure (`adb logcat -c` then `adb logcat -v time > /tmp/<run>.log &` per run, kill after): the ring buffer wraps within a few runs/snapshot loads, so a failure read afterwards has no evidence left (crash buffer `-b crash` included).
5. Classify EVERY failing run from its own screenshot: two runs of the same flow can fail for unrelated reasons (lost POST vs a transcription miss like "Kofi" for "Coffee").
Known cause found this way: the emulator network blips ~3 s after recording stops; a POST sent then rides a dead pooled HTTP/2 connection (one shared connection for API `/` and `/sb`), and the in-app retry reuses it, so neither attempt leaves the phone while every request before it arrived.

## React Native gotchas found
- RN's built-in URL (no react-native-url-polyfill in Tanda) has no usable pathname/host/searchParams: any `new URL(x).pathname` check silently fails on device while bun tests pass. Parse by hand.
- Rig Supabase URL has a `/sb` base path (`/sb/auth/v1/token`): never `startsWith('/auth/v1/')`.
- ~127-135 s hangs = Linux TCP connect timeout on a dead socket; supabase-js queues all auth calls behind one lock with no timeout, so one hung /logout or /token blocks setSession/getSession.
- Never bound getSession by returning session:null for a signed-in user: callers send the anon key -> 401s/empty pulls ('numbers may be incomplete').

## Board stall to watch
- When a PR head moves after a Juno SHIP (rebase/fixup) and the TAN card sits in Ship, nothing re-dispatches Juno; eng-loop now requeues the card to In Review (REQUEUED alert). Juno refuses DM review requests: only a card run counts. Never answer repeated 'no Juno SHIP covering <head>' with silence without checking the card stage.
- Editing eng-loop.py trips the seal alert: run `python3 ~/.hermes/scripts/juno-gate.py seal` after.