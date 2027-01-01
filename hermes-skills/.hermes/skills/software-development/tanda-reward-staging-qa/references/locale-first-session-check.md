# Locale / country first-session check ("run the first session in <language> on <version>")

Goal: what a new user in that language and country sees and saves: per sentence the saved amount, title, category, note, currency; every English or odd word on screen; the currency choice.

## Procedure
1. Version: confirm `appVersion` on origin/master and develop; pick the matching store-build APK on the Mac (`~/emu-checks-*/`). Device checks run on the Mac emulator (skill `tanda-tester-pipeline`, Mac driver), never the Windows emulator.
2. Brief the founder's Mac Claude session (`mac-claude.sh send`), brief file copied by scp: set the phone language through the Settings app, `adb uninstall` + install, answer the mic prompt, stay a guest, never sign in, demo, then each sentence typed. Results file ends with a `<X> DONE` line; watch it with one background rsync loop that also stops when the session goes idle without the marker. Ask it to put the phone back to its original language at the end.
3. Spoken: the Mac has no microphone. Never turn on the host mic. Make voice files with `say -v <native voice>` + `afconvert` (16 kHz mono WAV) and send them to staging `/demo/voice` and `/api/voice/transcribe` -> `/api/voice/process` with a linked user. The founder accepts this server test as the spoken check. `/demo/voice` allows 10 calls per hour per IP and staging may share that bucket with the emulator: pace batches (skill `tanda-data-access`, rate limits). For the wider "where do new people leave" question use `tanda-tester-pipeline` `templates/first-session-brief.md` and `tanda-data-access` `references/activation-analysis.md`.
4. Server matrix on staging (`~/.hermes/state/ptbr-0101/probe.py` + `run.sh`; `LINKED=1` magic-link user, `V2=1`, `RAW=1`, `DEV=1`): run every sentence with BOTH client `accepts` sets: the shipped master client's list (`V2_ACCEPTS` in `useV2CardSession.ts` on master) and develop's. The opt-ins change the answer class (a `settle` accept turns "I paid X" into a command instead of an expense), so a result from one list says nothing about the other build. Also vary `defaultCurrency` (the country's own, USD, EUR, none): a currency word in the sentence can lose to the account default.
5. Run each model-dependent result 3+ times and report as k/n; one run is not a finding.
6. Vision-check the screenshots yourself (saved card, row, detail, error screens, Month/Search examples); do not trust the results file alone.
7. Keep the evidence folder under `~/.hermes/state/<topic>/` (scratch is pruned after 24 h) before filing anything.

## What to look for on screen
- Strings in the other variant of the locale (pt-PT tu forms in pt-BR, etc.): grep the locale for variant markers too.
- Example strings naming brands/shops absent in that country (Search examples, help examples): check every language, not only the one under test.
- Plan names "Free"/"Pro" stay English by founder ruling: do not report them as untranslated.
- Staging app name in system prompts ("Tanda Dev") is expected.

## Local payment words (pix, boleto, bank transfer, instapay...)
- The server has no code for them; they reach the model as plain text. Check what the title, note and `paidByName` become.
- Founder rule: money the user pays or sends TO a person is an expense titled with that person, the rail word kept in title or note; a pay-back only when that person shares a space with the user. Same for bank-transfer wording in all ten languages.

## Reporting
- Table per sentence: typed (device) and spoken (server), then screen words, then currency, then what the server does with the local words, then cards.
- Cards: one rule for all ten languages; reproduce on the server or device before filing; keep each body in `cards/<letter>.txt` next to the evidence so it can be re-PATCHed.

## Store copy a card changes
- Google Play's description can change any day: time it with the Fly deploy + OTA that ships the behaviour.
- The App Store description changes only with a new store version: its lines wait for the next store build (promising less than the app gives meanwhile is acceptable).
- Mira uploads store fields; agents edit only the repo copies (`docs/store/STORE_LISTINGS.md`, `docs/android/04-play-listing-and-questionnaires.md`).
- Never drop or blur the description facts that AI assistants quote (list in `~/projects/tanda-growth/DECISIONS-2026-12-28.md`, "Where users come from"); add a done-line that they are still present in every language.
- Find the live lines with the iTunes lookup API (`https://itunes.apple.com/lookup?bundleId=sh.mrg.tanda&country=<cc>`, one call per storefront) and the Play page, not only the repo docs.
