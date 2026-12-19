# Mac rig: diagnosing a request that never reaches the API

- The Tanda API logs a request only when it COMPLETES. A missing log line does not mean the request never arrived. Put the logging proxy in front first: `~/rigproxy.ts` (bun, :3003 -> :3002, logs START/BODY/END). Point Tailscale at it with `tailscale serve --bg --https=10000 http://127.0.0.1:3003` (Tailscale CLI on the Mac: /Applications/Tailscale.app/Contents/MacOS/Tailscale). Restore it with `--https=10000 http://127.0.0.1:3002` when done.
- The app origin is `https://mrgeekmac.tail23d1d8.ts.net:10000`, with the API at `/` and Supabase at `/sb`, so everything shares one HTTP/2 connection. Plain :443 returns 404 for /api/*.
- Supabase traffic: `~/.kiri/bin/docker logs --since <ISO> supabase_kong_tanda` (docker is only on the kiri PATH).
- Network blip test: loop `adb shell nc -z -w2 <origin-host> 10000` every 1 s during the flow. Recording stop is followed by connect FAILs about 3 s later (emulator artefact).
- TAN-387 (#1054): OkHttp pingInterval 5 s so the retry gets a fresh connection. It is native and Android-only, so it ships with the next store build, not via OTA.
- `expo run:android` does NOT re-run prebuild when android/ exists (it is gitignored and generated), so new config plugins are silently left out. mac-prove.sh now runs `expo prebuild --platform android --no-install` first and greps the plugin marker.
- A snapshot load restores the app build it was saved with, so A/B tests of older builds need a re-saved snapshot.
- The logcat ring buffer is wiped or wrapped by later runs. Save logcat per run (`mac-voice5-lc.sh`) before you need it.
- The Mac can sleep or drop off Tailscale mid-run (ssh: Connection timed out). Wait for ssh in a loop, then resume.
- Scripts: ~/.hermes/scripts/mac-prove.sh (pull, API restart, prebuild, build, snapshot, suite), mac-voice5.sh, mac-voice5-lc.sh.
- First 12/12: 19 Dec at develop 2bda38b8.
