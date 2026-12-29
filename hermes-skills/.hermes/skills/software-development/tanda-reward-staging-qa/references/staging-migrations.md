# Staging migrations: compare before you apply

Since 29 Dec 2026 `tanda-staging.sh migrate` does this by itself (called by `update`, `up` and every `deps-sync.sh` tick; backup `backups/auto-*.dump`, log `migrate.log`; test `tests/test_staging_migrate.py`). It runs from a private copy of the commit whose config must name the staging database, because `update` rewrites `config.toml` in place and the CLI follows that file. `--db-url` does not work here: the CLI demands TLS. The steps below are for schema that was applied by hand and has no record: `migrate` would run such a file again. On 29 Dec 2026: 62 recorded, 24 develop files with no record, and by content 10 of the 24 were on staging and 14 were not.

## The compare (read-only)
`~/.hermes/state/jan-growth/staging_mig_check.py [--json OUT]` sends ONE catalog SELECT through `tanda-staging.sh sql` (names, numeric scales, flag names, a hash of each function body; no user data) and prints `applied`, `not applied` or `partly applied` for each develop file that has no record.

Traps the script handles, and that a hand check must handle too:
- Hash a function body from the RAW file text with all white space removed, and hash `prosrc` the same way in SQL (`md5(regexp_replace(prosrc, '[[:space:]]+', '', 'g'))`). Postgres keeps comments inside a body, so a comment-stripped hash never matches.
- A function that exists with another body: compare it with every develop file's version of that function. A later file's version means this file is superseded (counts as applied); an older file's version means this file is missing.
- A policy, trigger or index that exists proves nothing when an older file creates the same name: `git grep -l -F "<name>" origin/develop -- supabase/migrations`. Read "partly applied" as "not applied" when every object new in the file is absent. The script matches policies by name only, so settle them by definition: `select policyname, cmd, qual, with_check from pg_policies` against the file's `CREATE POLICY` text. State in the report what was not compared (grants, policy bodies).
- Files that create no named object need a check of their effect: a flag row (`private.feature_flags.flag`), a constraint name (`pg_constraint`), a column scale (`information_schema.columns.numeric_scale`), a dropped function or trigger (still there or not).
- `ALTER TABLE` inside a `format('%I')` loop names no table in the file: check the effect (count of tables that have the column).

## Applying (done once, 29 Dec 2026, 24 unrecorded files, no error)
Scripts in `~/.hermes/state/jan-growth/`: `stg-migrate-tan499.sh pre|repair|up|post|unhold` (edit the two version lists) and `stg-sb.sh <supabase args>` (the pinned CLI with the same guard and clean env as `sb()` in the sealed script, which has no passthrough).
1. Another chat first: see SKILL.md (second chat, HOLD, card comment). Write `state/tanda-staging/HOLD` for the run: `deps-sync.sh` skips its update while it exists. Remove it at the end.
2. `pre`: the CLI's pending list (`stg-sb.sh migration list --local`) must equal the checked list; `pg_dump -Fc` and `pg_dumpall --globals-only` through `docker exec supabase_db_tanda-staging` as role `postgres` (`supabase_admin` is refused on the socket) into `state/tanda-staging/backups/`, mode 600. Prove the dump reads back before relying on it: `pg_restore -l` lists the `TABLE DATA` entries, and `pg_restore -a -n public -t expenses -f -` yields the live row count.
3. `repair`: `migration repair --local --status applied <versions already on staging>` records them without running their SQL. Never run a superseded file: it would put the older function body back.
4. `up`: `migration up --local --include-all` (without `--include-all` the CLI refuses files older than the last record). NOTICE lines for `DROP ... IF EXISTS` are normal.
5. Checks: `staging_mig_check.py` (0 unrecorded), `staging_catalog_diff.py` (staging's public schema against `scripts/parity-catalog.generated.json`: tables, columns, indexes, constraints; 0 differences), every function body equal to its LAST definition in develop, `stg-pull-smoke.sh` (REST answers 200 for `server_updated_at` on the 13 pulled tables), `notify pgrst, 'reload schema'`, `tanda-staging.sh api`, `verify`.
6. Append a line to `state/tanda-staging/changes.log` and put the evidence on the card as a comment.

## Facts
- `tanda-staging.sh`, `pm2` and `verify` need `PATH=/home/mrg/n/bin:$PATH` in a tool shell; without it `status` prints an empty pm2 state and `verify` cannot find the API.
- `verify`: 25 PASS is the clean result. It fails while a migration is pending.
- Failure message to the founder, once per migration: `deps-sync.sh` leaves `state/tanda-staging/migrate-failed`; `scripts/bot-chat-alerts.py` turns it into one message, stamped in `migrate-alerts/`. The same script delivers the `disk-guard.sh` and `ci-eligibility-watch.sh` alerts, which they leave in the outbox `state/bot-chat-alerts/` (`bot-chat-alerts.py queue <key> < text`, first line = headline). It sends nothing unless it runs as ONE no-agent Hermes job (every 5m, deliver `bot-chat`): check `cronjob_manage list` for that job before you say alerts are on. Test: `tests/test_bot_chat_alerts.py`. How delivery and retries work: skill `hermes-self-administration`, `references/bot-chat-alert-jobs.md`.
- Never route a founder alert through Discord (`approval-notify.py`, `discord_notify.py`): he stopped using it and the bot token is gone from `.env`, so posts fail with 401. When moving an old Discord sender, first check that it still needs moving: a script past its own end date sends nothing, and a no-agent `bot-chat` job that exits non-zero already posts a "script failed" alert. A sender that runs every tick needs its own throttle stamp, or the move turns a silent failure into a repeating message.
- A direct `docker` call needs `DOCKER_HOST=unix:///run/user/1000/docker.sock`: staging runs on the rootless daemon, and the default one answers `No such container`, which looks like staging being down. `tanda-staging.sh sql` sets it itself.
- After the schema is right, prove the client: run the real capture step (skill `tanda-media-pipeline`, `references/web-capture-build.md`, "Prove a capture end to end").
- The staging checkout is the `S=` line of `tanda-staging.sh` (`/home/mrg/projects/tanda-develop`), not `.staging`.
- `tanda-staging.sh` is sealed: a change to it needs the founder's yes.
- `pm2 jlist` can print nothing in a tool shell; `curl http://127.0.0.1:3101/health` still tells whether the API is up.
- `tanda-migration-diff.sh` compares the OLD checkout `/home/mrg/projects/tanda` with the cloud dev and prod projects, not local staging.
- Back up staging before any apply. Never a plain `supabase migration up` while unrecorded files are on staging: it runs them a second time.
