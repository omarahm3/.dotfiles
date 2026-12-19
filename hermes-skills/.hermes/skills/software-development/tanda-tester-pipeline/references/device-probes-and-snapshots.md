# Mac rig: snapshots, probes, session age

## Signed-in snapshot must match the DB template
- Re-baseline order: restore the DB template, sign omar-test in FRESH on the device, confirm the new session row exists in the DB, then run `reset-db.sh template` and `snapshot.sh save` back to back.
- Why: a snapshot whose session isn't in the restored template survives about 30 min. Then the refresh hits `refresh_token_not_found` and the app signs out ("Your session ended"), and every later flow fails with what look like app bugs.
- Re-save the snapshot after every app install, because `snapshot.sh load` restores the app version baked into the snapshot.

## Release builds strip console.*
- `packages/mobile/babel.config.js` adds `transform-remove-console` in production. A staging release build logs nothing through `console.*`, warn included, and a diagnostic that catches its own error fails silently.
- Live reads during a passing run: a dev/staging-only hidden Text with a testID, read with `adb shell uiautomator dump`. Existing ones: `voice-fixture-record`, `voice-request-record`, `auth-op-record`. Mount probes AFTER the screen stack in `app/_layout.tsx`, or the screens cover them.
- Reads AFTER a failure: Maestro's SAVED failure hierarchy drops tiny hidden probes even when they sit on top, and a dump taken after `run-suite.sh` returns is too late (the flow has reset the app). A device-side file does not work either: expo-file-system's File/Directory API refuses raw `/storage/emulated/0/Android/data/...` paths (the catch swallows it), and every flow's `snapshot.sh load` wipes emulator storage anyway.
- Working channel for post-failure diagnostics: the staging build emits each record to logcat through React Native's native logger, which the babel plugin does not strip: `(globalThis as any).nativeLoggingHook?.('[TAG] ' + line, 1)` behind the dev/staging guard (chunk long lines with a `#id n/m` prefix). On the host, stream logcat to a file for the WHOLE suite so it survives snapshot loads: `nohup sh -c 'while true; do adb logcat -v time ReactNativeJS:V *:S >> /tmp/<tag>.log; sleep 1; done' &` started before the suite, killed after it. Pull the file to the VPS and parse it in Python (rejoin chunks, list ops with `ms` > 3000, then print every event of that pid in the failing window with the first stack frames).

## Session-age and auth stalls
- If a flow passes alone right after a snapshot but fails inside the suite (30+ min later), test session age first: run it alone on the SAME snapshot without re-saving it, at the same age. Check device-vs-host clock skew after a load: `adb shell date -u`.
- Kong pattern: `/verify` 303, then no `/user` for ~100 s while `HEAD /rest/v1/` keeps flowing = a later auth call is queued behind the supabase-js auth lock. Find the HOLDER with the logcat channel above before any fix; bounding the queue blindly made `getSession` return `session: null` and sent sync with the anon key.
- A holder op that lasts ~127-135 s is the Linux TCP connect timeout: a socket to the local stack (`10.0.2.2`) that never connects. The app's own request timeout should have fired long before; if it did not, check that the timeout path actually recognises the request (see below).
- React Native's built-in `URL` has no working `pathname`/`host`/`searchParams` (the app has no `react-native-url-polyfill`). Any code that classifies requests with `new URL(raw).pathname` (auth detection, table names, timeouts) silently never matches on device while bun tests pass. Parse the raw string with a regex, and require a test that runs without a WHATWG `URL`. Zero events of a kind you wired (e.g. no `fetch` records among thousands of auth-lock lines) is the tell.

## Voice fixture
- A `[Music]` transcript with `source=mic` in the probe means the fixture failed to load and the recorder silently fell back to the emulator mic. Fix the loading, not the clip. The fixture is now written from embedded bytes.
