# Maestro on another machine (founder's Mac, Apple Silicon)

Use when the founder wants to run the repo flows (`packages/mobile/.maestro/flows/`) on a machine other than this server. He already has the Maestro CLI and a JDK 17.

## Android emulator without Android Studio
Use Google's native `android` CLI. The old `cmdline-tools` `avdmanager` fails on new system images with `Could not load devices from .../devices.xml`, because new images no longer ship that file. That error means the tool is too old, not that the image is broken.
1. Remove any Homebrew `android-commandlinetools` and its `ANDROID_HOME`/PATH lines first. Two SDK roots means images install into one folder while the emulator reads the other.
2. `brew tap android/tap && brew install android-cli && android update && android info` (prints the SDK root, usually `~/Library/Android/sdk`). Export `ANDROID_HOME` to that root and add `$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator` to PATH in `~/.zshrc`. If `adb` is not found, platform-tools is missing or the PATH lines aren't loaded.
3. `android sdk install platform-tools emulator`, then a system image. Package names use slashes: `system-images/android-35/google_apis_playstore/arm64-v8a`. Use only arm64 on Apple Silicon. Trust `ls $ANDROID_HOME/system-images/...` over `android sdk list`, which can misreport what is installed.
4. `emulator -accel-check` should report `Hypervisor.Framework`.
5. `android emulator create medium_phone`. The profile is positional, so `--profile=` is rejected. The command picks the image itself, so check it with `grep -E 'image.sysdir|^target|tag.id|hw.ramSize' ~/.android/avd/medium_phone.avd/config.ini`. Change keys IN PLACE with `sed -i ''`, never by appending (duplicate INI keys are unpredictable). Raise `hw.ramSize` to 4096. `medium_phone` is already 1080x2400 at 420 dpi, the rig's screen size.
6. `emulator -avd medium_phone -no-boot-anim -gpu host &`, then `adb wait-for-device && adb shell getprop sys.boot_completed` (1 = ready).

Image choice: the rig runs android-35 `google_apis_playstore`, and the flows were validated there. A Play Store image is fine: `adb shell pm grant/revoke`, `settings put global` and `am force-stop` need no root. API 36 works but is unvalidated. Offer 35 for parity, and accept his choice. If he keeps 36, a failure at a system dialog or back gesture points at the API difference before the app.

## App to run flows against
- Default: a `development` profile APK built on EAS from current develop (all ABIs, `sh.mrg.tanda.dev`). Load it from Metro with `adb shell am start -a android.intent.action.VIEW -d "exp+tanda://expo-development-client/?url=https%3A%2F%2Fvmi3049799.tail23d1d8.ts.net%3A10001" sh.mrg.tanda.dev`. The machine needs Tailscale, and Metro on :10001 must be up: check it before sending the link.
- Old EAS dev APKs from an earlier SDK won't run current JS, and the rig's local APK is x86_64-only. Build a fresh one in the background and send the `build:view` artifact URL.
- "Latest release" on an emulator: the production .aab can't be `adb install`ed, is `sh.mrg.tanda` (the flows target `.dev`) and talks to PROD. Explain that, offer `staging-release` (APK, embedded JS, staging, `.dev`) as an option, and wait for his pick. Never start a second build he didn't choose. When his whole stack is local (below), an EAS cloud staging build is wrong: it lacks his gitignored `.env.local` and talks to the VPS staging. Build it on his Mac instead: `cd packages/mobile && APP_VARIANT=staging npx expo run:android --variant release --no-bundler` (reads `.env.local`, same `.dev` id, replaces the dev client, no Metro needed). Check: no dev-menu gear, sign-in works.

## Whole stack on his machine (API + Metro + emulator + DB all local)
The app ignores a local API: each variant hardcodes its backends in `packages/mobile/src/config/appEnvironments.ts`.

| Variant | API | Supabase |
|---|---|---|
| development (default when `APP_VARIANT` is unset) | `tanda-api-dev.mrg.sh` (dead, 404) | Tanda Dev cloud `zcmr...` (migrations far behind) |
| staging | `https://vmi3049799.tail23d1d8.ts.net:10000` | same host `/sb` |
| production | `api.gettanda.app` | prod |

A self-hosted Supabase URL is accepted ONLY in `staging` and ONLY over `https:` (`assertSupabaseEnvironment` / the self-hosted URL check throw otherwise), so `http://localhost` or `10.0.2.2` fails at boot. Working local recipe:
1. `docker ps` works (any Docker-compatible runtime, e.g. Kiri), `brew install supabase/tap/supabase`, then `supabase start` at the repo root: applies every `supabase/migrations/*`. Later pulls: `supabase migration up --local`. Keys: `supabase status -o env`.
   A newer Supabase CLI refuses the repo config with `inbucket ... is no longer supported. Use local_smtp`: rename the `[inbucket]` header to `[local_smtp]` LOCALLY only (CI and this server run the older CLI, so committing it can break them).
2. Test data: the accounts (omar-test with ~1000 expenses and spaces, sam-test, fresh2-test) exist only as rows in the staging DB, so empty admin-API logins fail most flows. Dump staging instead: `DOCKER_HOST=unix:///run/user/1000/docker.sock docker exec -i supabase_db_tanda-staging pg_dump -U postgres -d postgres --data-only --inserts --on-conflict-do-nothing --disable-triggers -n public -n auth -T auth.schema_migrations -T auth.audit_log_entries -T auth.flow_state -T auth.refresh_tokens -T auth.sessions -T 'auth.mfa_*' -T auth.one_time_tokens > staging-fixtures.sql` (password hashes come along, so logins match the flows). Hand it over as a file, never commit it: staging holds a few real emails besides `@staging.tanda.test`. He loads it with `docker exec -i supabase_db_tanda psql -U postgres < staging-fixtures.sql` and must run it TWICE: data loads in alphabetical table order, so `expenses`/`expense_recurring_rules` hit the FK on `vaults` the first time. `permission denied: "RI_ConstraintTrigger..." is a system trigger` and `must be owner of table` (auth tables) are harmless (local `postgres` is not a full superuser, so triggers stay on). Verify with per-table counts against the dump's `grep -c` of `INSERT INTO <table>`; one space expense rejected by `paid_by must be a member of the space` is expected. Pro still won't match: staging's Pro comes from the fake RevenueCat on this server.
3. Server: start with `bun --env-file=<file> run src/index.ts` on a file whose Supabase block points at the local stack. Never plain `.env`: in the founder's checkouts `packages/server/.env` is PROD. Write REAL values: a `$SB_SERVICE_ROLE_KEY` line only works in the shell that exported it, and a new terminal leaves it empty. Boot refuses unless `REQUIRED_ENV_KEYS` in `packages/server/src/config/env.ts` are all non-empty (SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, NODE_ENV, GROQ_API_KEY, REVENUECAT_API_KEY, REVENUECAT_WEBHOOK_SECRET; the RevenueCat ones can be placeholders locally). Name-only check: `for k in ...; do grep -qE "^$k=.+" <file> || echo MISSING $k; done`.
4. HTTPS via Tailscale on that machine: `tailscale serve --bg --https=10000 http://127.0.0.1:3000` and `tailscale serve --bg --https=10000 --set-path /sb http://127.0.0.1:54321`; `curl https://<mac>.ts.net:10000/health`.
5. Point the app at it WITHOUT touching tracked files: `EXPO_PUBLIC_STAGING_ORIGIN=https://<mac>.<tailnet>.ts.net:10000` in `packages/mobile/.env.local` (gitignored by `**/.env.*`). Bare https origin, no path or trailing slash, staging variant only; the `/sb` Supabase path is derived. The staging anon key is the standard local key.
6. `APP_VARIANT=staging bun expo start --dev-client --clear` (`--clear`, or Metro serves a bundle cached with another variant). Prove the variant: `curl -s -H 'expo-platform: android' http://localhost:8081 | grep -o '"variant":"[a-z]*"'`, then `adb shell am force-stop sh.mrg.tanda.dev` and reopen. App logs must show `host: <mac>... path: /sb/rest/v1/...`; `zcmrjqizghnfigjerysp.supabase.co` means it still runs the development variant.

## Which database did an error come from
A Sentry event like `column expenses.<x> does not exist` from his build: check the column AND the recording migration on every DB before blaming one.
- Prod: bun SQL with `PROD_SUPABASE_DB_URL` (read-only query on `information_schema.columns` + `supabase_migrations.schema_migrations`).
- Tanda Dev cloud: Management API `POST /v1/projects/zcmrjqizghnfigjerysp/database/query` with `~/.supabase/access-token` (no DB password needed, so never ask him to paste one).
- Staging: `DOCKER_HOST=unix:///run/user/1000/docker.sock docker exec -i supabase_db_tanda-staging psql -U postgres -At -c ...` (rootless daemon; plain `docker ps` shows other containers). Staging's `schema_migrations` under-records: check the migration's OBJECTS (`to_regclass`, `to_regproc`, `pg_policies`, flag rows) to tell applied from missing.
`environment: development` in Sentry plus a column only Dev lacks = the app ran the development variant (unset `APP_VARIANT` on his Metro), not staging.

## Flows outside the rig
- `maestro test packages/mobile/.maestro/flows/<id>.yaml` from a fresh clone. Plain Maestro ignores the `# adb-before/after:` and `# rig-before:` headers, so run those adb steps by hand. `rig-before: endpro` flows need this server and are skipped elsewhere.
- `journey-cold-start` and anything using `common/cold-open.yaml` reopen the app through the dev-client link, so they only work on a dev-client build.
- The `maestro.paused` switch only gates this server. On his machine nothing blocks him, but say the pause order still stands.
