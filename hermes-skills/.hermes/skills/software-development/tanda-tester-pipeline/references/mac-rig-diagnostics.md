# Mac rig: diagnosing release-build failures

## Snapshot validity
- A signed-in snapshot is only valid if its session row exists in the restored DB template. Re-baseline order: restore template -> fresh sign-in on device -> confirm session row in DB -> reset-db.sh template + snapshot.sh save back to back. A session missing from the DB looks like random sign-outs ~30 min later (refresh_token_not_found) and poisons every later flow.
- Re-save the snapshot after every install (load restores the app baked into it).

## Getting data out of a RELEASE staging build
- babel transform-remove-console strips console.log/info/debug in release (error and warn are kept): ordinary logs are invisible.
- Hidden testID'd text probes: readable by `adb shell uiautomator dump` while the app is up, but Maestro's saved failure hierarchy drops them, and each flow's snapshot load resets app state.
- Device files: expo-file-system refuses raw /storage/emulated/0/... paths (silent catch); snapshot loads wipe device storage anyway.
- WORKS: `(globalThis as any).nativeLoggingHook?.('[TAG] ' + line, 1)` (logcat tag ReactNativeJS, not stripped) + stream logcat to a host file for the whole suite: `while true; do adb logcat -v time ReactNativeJS:V *:S >> /tmp/tanlock.log; sleep 1; done`.

## A request the app sends that "never reaches the server"
The API (`/tmp/api.log`) logs a request only when it COMPLETES, so a server hang and a request lost on the phone look identical. Split them in this order:
0. FIRST, did the app even start it? Stream full logcat for the failing run (reconnect loop, `adb logcat -c` before) and look for (a) the JS attempt line of the request (a dev/staging `nativeLoggingHook('[TANNET] js attempt=N start ...')` in the client; ask for one if missing) and (b) `E/unknown:MountItemDispatcher ... RetryableMountingLayerException: Unable to find viewState for tag N` near the user action. No attempt line + a mount error + a plain white screenshot = a Fabric render crash killed the surface before the send; it is an app bug, not the network (section "Fabric mount crash" below). Skip steps 1-3 in that case: they only ever measure the network and burned a night of wrong theories (pooled HTTP/2, ping intervals, cellular linger, mobile data) on exactly this.
1. Direct: the app's exact body (incl. `vaults`, `accepts`, `captureId`) with a real token, curl to `127.0.0.1:3002`, and again through the app's real origin `https://<mac>.<tailnet>.ts.net:10000` (bare host without `:10000` 404s), HTTP/1.1 and HTTP/2. Fast both ways = not server, not body, not Tailscale.
2. START-logging proxy: a ~25-line Bun reverse proxy on `:3003 -> :3002` that logs START/BODY/END per request; point `tailscale serve --bg --https=10000 http://127.0.0.1:3003` at it (the `/sb` route to `:54321` stays). Run the flow alone and diff which app requests started. Supabase side: Kong log (`~/.kiri/bin/docker logs --since ... supabase_kong_tanda`, drop `bun/` user agents). Point serve back to `:3002` once the card is proven.
3. On-device network probe during the flow: `adb shell "nc -z -w2 <origin-host> 10000"` every 1 s into a host log, lined up against logcat (`MPEG4Writer` audio stop, `resolv` errors). It catches blips an idle check never shows. The probe itself keeps the network busy and can hide the bug: confirm with 2+ runs WITHOUT it before concluding.
4. Save logcat per run when repeating a flow to catch an intermittent failure (`adb logcat -c` then `adb logcat -v time > /tmp/<run>.log &` per run, kill after): the ring buffer wraps within a few runs/snapshot loads, so a failure read afterwards has no evidence left (crash buffer `-b crash` included).
5. Classify EVERY failing run from its own screenshot: two runs of the same flow can fail for unrelated reasons (lost POST vs a transcription miss like "Kofi" for "Coffee" vs a `429` from the API's per-IP voice limit after many re-runs through the proxy).
Correlations seen at the send moment (connect blips ~3 s after recording stops, `handleLingerComplete for [100 CELLULAR]`) did NOT survive testing as causes; the voice case turned out to be the Fabric mount crash. Prove causation by changing one thing and re-running 5+ times before carding a network fix.

## "Can't load" message while the phone is online
1. Count the matching requests and their statuses in the staging API log for that window (`~/.pm2/logs/tanda-api-staging-out.log`, JSON lines with `timestamp`, `path`, `status_code`). All 200 means only that the requests which arrived were served; one lost on the way leaves no line.
2. Line the failure time up with logcat: `Suspecting data stall`, the tcp fail rate, slow network probes, and other app requests that hung in the same minute. Call the test network the likely cause only when they coincide, and say "likely".
3. Read the hook behind the message: which dependencies make it read again? A read that runs once and sets `failed` stays failed while `isOnline` stays true, so a short stall becomes a lasting error. That is an app gap even when the test network caused the stall, because a weak real connection does the same.
4. List every read that can raise the same message and card them together, with a test where the read fails once, `isOnline` never changes, and the data shows without a remount.

## Faults that come from the test driver
- Open the app the way a person does (tap the icon or a notification) before carding a launch fault: `am start` can leave a spinner that normal opening never shows. Repeat a launch fault from the icon at least 10 times before you call it real.
- Read the typed text back from the field before pressing send: scripted input right after a cold start can lose its last characters ("14" saved as "1"), which looks like a wrong amount or a doubled record. Redo that run, and card the lost characters separately as seen with scripted input only.

## Fabric mount crash (blank white screen, JS goes quiet)
1. Find the dump: `grep -n 'dispatchMountItems: caught exception' <run.log>`; the lines after it list every `mountItem` of the failing batch, ending at `next mountItem triggered exception!`.
2. The failing op names the parent: e.g. `CREATE [5822] RCTView` + `INSERT [5822]->[3048] @16` = a new child added to parent 3048, which native already deleted.
3. Identify the component from the SIBLINGS' `UPDATE LAYOUT [id]->[parent]: x y w h` lines: identical widths at a regular x step with varying heights = a live bar list (waveform/level meter); then grep the code for the render that maps a growing array into that container. Tags repeat identically across runs restored from the same snapshot, so two failures with the same parent tag are the same view.
4. Usual code causes: (a) a list keyed by index that grows per high-frequency event (metering, progress) and so CREATE+INSERTs views while the container can unmount on a phase change; render a fixed number of children and change only their props, and drop events after stop begins; (b) Reanimated `useAnimatedStyle`/`useAnimatedProps` hooks living in a PARENT and styling a child that unmounts mid-animation (move the hook into the component that owns the view); (c) `animatedProps` on react-native-svg elements. Card it with the failing mount op, sibling geometry, parent tag and suspect file:line; device proof = the flow alone 10x with 0 `Unable to find viewState` events (dedupe by timestamp; logcat carries over between runs).

## Auth deep link lands on an error screen (reset/magic link "expired")
1. Server side first: GoTrue container log (`docker ps` name contains `auth`, e.g. `supabase_auth_tanda`), filter JSON lines for `/recover`, `/verify`, `/token` with status and `grant_type`. `POST /token grant_type=pkce 200` = the server issued a session, so the error screen is the app's own handling, not an expired link.
2. App side: count the `[TANLOCK]` `auth.exchangeCodeForSession` (or `setSession`/`verifyOtp`) `start` lines in logcat around the link open. Two exchanges for one code = double handling: a PKCE code is single-use and the verifier is removed after the first, so the second returns `{error}` in ms with no network call, and that error drives the screen. Before PKCE a double `setSession` was harmless, so this appears exactly when a PR switches auth links to PKCE.
3. `git grep exchangeCodeForSession` for every caller (app-level link handler + the screen) and card it: one owner per code (single-flight keyed by the code), a re-delivered link must not flip an established session to invalid, test that fails on develop, device proof = `journey-reset-link` passes.

## React Native gotchas found
- RN's built-in URL (no react-native-url-polyfill in Tanda) has no usable pathname/host/searchParams: any `new URL(x).pathname` check silently fails on device while bun tests pass. Parse by hand.
- Rig Supabase URL has a `/sb` base path (`/sb/auth/v1/token`): never `startsWith('/auth/v1/')`.
- ~127-135 s hangs = Linux TCP connect timeout on a dead socket; supabase-js queues all auth calls behind one lock with no timeout, so one hung /logout or /token blocks setSession/getSession.
- Never bound getSession by returning session:null for a signed-in user: callers send the anon key -> 401s/empty pulls ('numbers may be incomplete').

## Board stall to watch
- When a PR head moves after a Juno SHIP (rebase/fixup) and the TAN card sits in Ship, nothing re-dispatches Juno; eng-loop now requeues the card to In Review (REQUEUED alert). Juno refuses DM review requests: only a card run counts. Never answer repeated 'no Juno SHIP covering <head>' with silence without checking the card stage.
- Editing eng-loop.py trips the seal alert: run `python3 ~/.hermes/scripts/juno-gate.py seal` after.