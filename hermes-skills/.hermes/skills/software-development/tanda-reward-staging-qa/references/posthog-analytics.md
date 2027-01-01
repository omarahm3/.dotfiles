# PostHog analytics questions (read-only)

Query with the read-only helper `posthog-q.py "<HogQL>"` in `~/.hermes/scripts/` (EU project 396055; export the project id in the shell first to skip the projects lookup).

## Event shape
- The app sends through its own transport (`posthogEvent.ts`, `$lib: tanda-fetch`), not the SDK. Version and build variant are the custom keys `properties.app_version` and `properties.app_variant`; `$app_version`, `$os` etc. are always null. Common props (`guest`, `shell`, `voice_mode`, `app_lang`, `region_bucket`, `day`, `cohort_week`) come from `commonProps.ts` inside `trackEvent`.
- Count a property's presence with `coalesce(properties.x,'') != ''`: a bare `properties.x != ''` counts nulls as set and gives nonsense totals.
- Saved funnel: insight "Activation funnel" (insights API with `search=activation`; read its `query` for steps and breakdown).

## "Property X is empty for most people"
1. Split by `app_version`, `app_variant` FIRST, then by event. A common prop added after the live store build is missing for every user on older binaries; that is not a per-event bug.
2. Compare the prop's first-seen timestamp with the merge that added it and the live store versions (iTunes lookup for `sh.mrg.tanda`, Play page `[[["x.y.z"]]]`).
3. Check events that bypass `trackEvent` only if the new version still has empties.
4. Tell the founder which users a fix reaches: OTAs reach only installs of the same runtime (`runtimeVersion` fingerprint policy), older binaries get it with the store update, and past events cannot be filled. Suggest breaking the funnel down by `app_version` meanwhile; do not edit insights unasked.

## "How many of these people are mine / test installs?"
The PostHog distinct_id is a random install id that never reaches the server (`privacy.ts` promises it is unlinked), so no account list filters it directly. For a one-off count, link by time on Hermes's side only:
1. Internal accounts = `tcc.excluded_users` (founder's accounts). Read production with `~/.hermes/scripts/prod-sql-ro.sh "<SQL>"` (Supabase Management API `/database/query`, `read_only: true`); PostgREST exposes only `public`, so `tcc`/`auth` need this route.
2. Saves: match each PostHog `expense_saved` timestamp to `public.expenses.created_at` within 5 s (client clock on both; expect ~90% matched), output only `left(md5(user_id),6)` labels and an `is excluded` boolean, never ids or emails.
3. Onboarding: match `signup_completed` / step `today` / `sign_in_success` to `auth.users.created_at` within 90 s; an account created long before the window cannot be a new onboarding person.
4. Store review accounts are NOT in the founder list and show up as users: classify them by email domain/local-part pattern only (Play review account on the `tanda.mrg.sh` domain, Apple review `areview@`), plus `app_variant` staging and iOS versions not yet on the App Store. Offer to add them to `tcc.excluded_users` (production write: his yes).
   - Before adding ANY account to `tcc.excluded_users` (store reviewers may be mid-review), prove the list changes nothing the account sees: on production list every function, view, matview, RLS policy and trigger whose source mentions `excluded_users` or `is_test_account` (`pg_proc.prosrc`, `pg_views.definition`, `pg_policies.qual/with_check`; there is no `cron` schema, do not join `cron.job`), then `git grep` both names on origin/master and origin/develop, `~/projects/tanda-control-center/src` and the agent script folders. Expected readers: only the `tcc` reporting functions and the `mira.accounts` view. Anything that sends, gates or shows = wait. Write it into the card of any feature that reads the list ("analytics only; a failing check answers false").
   - Insert through the Management API WITHOUT `read_only`, idempotent and self-checking: `insert ... select id, '<reason>' from auth.users where email in (...) and id not in (select user_id from tcc.excluded_users) returning left(md5(user_id::text),6), reason`, then read back the counts per reason and `mira.accounts` test count.
   - After any change to the list, tell Mira (marketer profile, her weekly numbers must use the same list): `~/.local/bin/marketer chat -Q -q "<message>"`. Her model connection can time out before she sees it; retry once as a background job with notify and confirm her reply says where she saved it.
5. Report per group (mine / test / real-or-unknown) and name the blind spot: his own GUEST installs cannot be told apart. If his number (e.g. "16 people") does not reproduce, say so and give yours with its definition instead of forcing a match.

Lasting fix (card, accepted design): one boolean common prop `internal`, true for a non-production variant or API base URL, or when the server's flags answer says the signed-in account is on `tcc.excluded_users` (SECURITY DEFINER function, service_role only); sticky on the install until reinstall; everyone else sends false. Never send an account id, email or hash of either to PostHog. After it ships, set the project's internal/test-users filter (`internal != true`, `app_variant = production`). Past events can only be hidden by a distinct_id list in that filter (get each person's distinct ids with `groupUniqArray(distinct_id)` grouped by person_id).

## Changing PostHog settings or insights
The test-users filter and an insight's `filterTestAccounts` need write scopes (`project:write`, `insight:write`) that the read-only helper does not have (403 `missing required scope`). Ask the founder to grant them before promising the change. Keep the before/after filter JSON in `~/.hermes/state/` so it can be undone, and keep the existing cohort entry in `test_account_filters` when adding to it.

## Adding a common property
- Put it in `commonProps.ts` through a module mirror set from the settings store (pattern: `setVoiceModeMirror` on hydrate, on the setter, on the guest default), `'unknown'` before known. Codes and enums only: no amounts, names, free text, country or location beyond the existing `region_bucket`.
- Done-when: a contract test that every event body carries the prop, and the existing privacy tests stay green. Founder-merged PRs that change `trackEvent` break sibling exact-equality payload tests (see SKILL.md 4f).
