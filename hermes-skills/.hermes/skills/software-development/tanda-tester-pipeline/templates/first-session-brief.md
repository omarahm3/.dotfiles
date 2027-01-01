# BRIEF: first open to first capture, fresh guest, <build>, in <languages>

From Hermes, on the founder's order. Read all of it before touching the emulator.
Goal: <what the founder wants to learn, e.g. where new people leave before a first capture>.

## Setup
- Build: `~/emu-checks-3012/<apk>` (<version>, <commit>, which server it talks to). Do not build anything.
- Emulator: `tanda` (Android 15). One emulator only.
- Host microphone stays OFF: never `adb emu avd hostmicon` or Extended controls > Microphone. A macOS alert: leave it, do not click or read it, tell Hermes.
- Demo that should hear a sentence: BEFORE the first tap on welcome, `adb shell am start -a android.intent.action.VIEW -d "tanda-dev://test/voice-fixture?name=coffee45"` (English "coffee 45").
- Fresh guest install for EVERY run: `adb uninstall sh.mrg.tanda.dev`, `adb install <apk>`, open from the launcher icon. No `pm grant`. Never sign in.
- Phone language through the Settings app (not app-only), record `adb shell getprop persist.sys.locale`: EN = English (United States), PT = Português (Brasil), AR = العربية (مصر).

## Runs, one at a time
- R1 EN shortest path: always the quickest visible way on (skip / not now / later; Allow the mic). First capture TYPED: `<local item + amount>`.
- R2 EN demo path with the fixture link, then the typed first capture.
- R3 EN mic DENIED: note whether and where typing is still offered.
- R4 PT and R5 AR shortest path, typed first capture in that language.

## Counting taps
- A tap = any touch (buttons, links, permission answers, closing a sheet, keyboard send). Typing the sentence counts 1. The launcher icon is tap 0.
- `MIC` = taps until the real (not demo) mic would record. `TEXT` = taps until the real text box is focused with the keyboard up. `SAVED` = taps until the first row is on Today.

## For EVERY screen (shot `~/emu-checks-3012/shots/<round>/R<n>-<nn>.png`)
- Title as shown, buttons, which one you tapped.
- Any DECISION asked before going on (permission, language, currency, account, notifications, reminder, plan, survey): quote it. Can it be skipped, how.
- Blocks or confusion: errors, spinners over 3 s, cut text, untranslated words, RTL mistakes, keyboard over the box, mixed digit systems. Quote exact text.

## Answer format (`~/emu-checks-3012/<ROUND>-RESULTS.md`), one line per item starting with a fixed word
- `SETUP R<n> <lang> <locale prop> <install time>`
- `SCREEN R<n> <nn> <name> | buttons: ... | tapped: ... | decision: "<quote>" or none | skip: how/no | issues: ... | <shot>`
- `COUNT R<n> MIC=<n> TEXT=<n> SAVED=<n>`
- `SAVED R<n> <what the row shows>`
- `EXTRA R<n> <anything odd>`
End with `<ROUND> DONE`.

## Limits
- PASS/FAIL only from the screen, never from code. No cards, commits, PRs or app code. Download nothing. Do not touch the local Supabase. omlx-server never stops. Retry a failed boot/install once, then stop and report.
- When done: phone language back to English (United States), leave the last install, say so.
