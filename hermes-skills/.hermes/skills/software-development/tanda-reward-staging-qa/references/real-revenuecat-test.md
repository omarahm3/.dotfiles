# Controlled real RevenueCat test (needs the founder's explicit approval each time)

What it proves that the fake cannot: real secret key + project, the `pro` entitlement id,
lifetime duration (end_time_ms 2126), and the app's Settings flipping to Pro/Lifetime
(Settings derives the plan from the RevenueCat SDK customerInfo, `entitlementStore.ts`, not from
our server, so the staging server still pointing at the fake does not matter for the app check).

## Procedure
1. Create a staging-only customer (`founder-N@staging.tanda.test`, staging admin API, same
   founder password, append to `reward-qa/founder-accounts.json`). Its UUID exists nowhere in
   prod, so no real user and no prod DB row is involved.
2. Grant through the repo's OWN clients, not a hand-written curl: a one-off bun script that
   imports `buildRevenueCatClients` from the `.staging` checkout, refuses any uid except
   `ALLOWED_UID`, and has modes grant / check / diag (GET subscriber) / revoke / delete.
   Template: `~/.hermes/cache/scratch/reward-qa/real-rc-test.ts`.
3. Load the secret key in-process only:
   `( K=$(grep -E '^REVENUECAT_API_KEY=' <prod server .env> | cut -d= -f2- | tr -d '"'"'"' \r'); export REVENUECAT_API_KEY="$K" ALLOWED_UID=<uuid>; unset K; exec bun real-rc-test.ts grant <uuid> )`
   -- `export` keeps it out of every process cmdline; never echo it, never write it to disk.
4. App step: the staging app has NO RevenueCat SDK key by default (fake purchases gateway).
   Use the PRODUCTION SDK keys: `eas env:list --environment production --format short
   --include-sensitive`, keep only `EXPO_PUBLIC_REVENUECAT_(IOS|ANDROID)_API_KEY` lines, refuse any
   value starting `test_`, write `state/tanda-staging/staging-public.env` (mode 600), run
   `tanda-staging.sh metro`. The `development` EAS env holds Test Store `test_` keys, which
   `resolveStoreApiKey` DROPS for any non-development variant (staging), so the app silently stays
   on the fake gateway and shows Free.
5. Before asking the founder to relaunch, prove the key reached the bundle: fetch the manifest
   (`http://127.0.0.1:8090/?platform=ios`, header `expo-platform: ios`), download `launchAsset.url`
   (rewrite host to 127.0.0.1:8090) and `grep -cF "$KEY"` (count only, never print). Metro log
   `RevenueCat API key not configured` after relaunch = key not in the bundle.
6. Founder: fully close + relaunch, sign in as the test customer, Settings must read `Pro · Lifetime`.
   Expected staging-only LogBox noise with the prod key: `Error fetching offerings` (App Store
   products belong to `sh.mrg.tanda`, staging is `sh.mrg.tanda.dev`), `subscriber was not found`
   and `Error when syncing subscriber attributes` (SDK queried before logIn). Not reward defects.
7. Cleanup, always, in this order: `revoke` (POST
   `/subscribers/{id}/entitlements/pro/revoke_promotionals` -> expect tier free), `delete`
   (DELETE `/subscribers/{id}`), then STOP calling RevenueCat for that id: any GET
   `/subscribers/{id}` (including a 'verify' read) recreates an empty customer. Then remove
   `staging-public.env`, run `metro` again, confirm the pm2 env has no RevenueCat key.

## Known behaviour
- Promotional grant to an app_user_id RevenueCat has never seen returns **404** (subscriber not
  found); the claim route marks it `failed` and every retry 404s again until the app's SDK
  `logIn` creates the customer. A GET `/subscribers/{id}` creates it (first_seen = that GET), after
  which the same grant returns 201. Fix shape: on 404, GET the subscriber then retry once; make the
  fake RevenueCat 404 unknown subscribers so staging covers it.
- Promotional grants appear not to emit webhooks (community report, not official docs); a
  staging-only UUID also has no prod row for a webhook to touch.
