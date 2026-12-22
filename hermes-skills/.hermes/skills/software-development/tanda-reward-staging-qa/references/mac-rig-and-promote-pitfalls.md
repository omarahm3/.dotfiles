# Mac rig proving runs and promote ordering: lessons (22 Dec 2026)

## Mac rig (mac-prove.sh)
- Local Supabase on the Mac must carry every develop migration before a proving run. Missing `server_updated_at` (TAN-451 cursor) made every pull 400 and the run meaningless. Check `schema_migrations` max first; Mac Claude applies with `supabase migration up` against LOCAL only (temp config: repo config.toml has inbucket, which the CLI rejects; run as supabase_admin).
- Never start the suite unless Mac Claude reported a fresh `SNAPSHOT saved: HH:MM:SS` for THIS build. mac-prove.sh guards with `grep -qE "SNAPSHOT saved:? [0-9]"` (note the colon). Don't write watchers that match older SNAPSHOT lines in the tmux scrollback.
- Gradle `:app:createReleaseUpdatesResources` ignores app config in its inputs; after the runtimeVersion switch to fingerprint it stayed UP-TO-DATE and the APK lacked `assets/fingerprint` -> crash in MainActivity.onCreate. mac-prove.sh deletes `android/app/build/generated/assets/createReleaseUpdatesResources` every build. EAS clean builds unaffected, but check the store APK has `assets/fingerprint`.
- FAST/DB gates never compile native code. After any PR touching `modules/*/android|ios`, compile on the Mac: run the `ENV=` line from mac-prove.sh, then `cd packages/mobile/android && zsh -ic 'unset ANDROID_SDK_ROOT; ./gradlew :<module>:compileReleaseKotlin'` (node must be on PATH, so use that ENV). To test a PR's file in the founder's checkout, copy the original aside and restore it by ABSOLUTE path (a trap after `cd` with a relative path failed to restore).

## Promote ordering
- Prod migrations -> Fly deploy -> OTA, always. An OTA that reads a column before its migration breaks sync for everyone, and (before TAN-463) a fresh sign-in pushed default settings over real ones.
- OTA-safe cherry-picks must leave out JS that calls a new native module (e.g. #1115 calls #1111's tanda-google-nonce) and app.config-only native settings (#1116 fallbackToCacheTimeout).
- The Mac run covers develop, not the cherry-pick branch: gate the cherry-pick separately before shipping.

## Card handling
- `tan-card.py` has no comment command; `tan-card.py <anything> <KEY> "<Status>" "<why>"` posts the comment and sets the status. HERMES cannot reassign cards (PATCH assigneeId is ignored; JUNO gets 403).
