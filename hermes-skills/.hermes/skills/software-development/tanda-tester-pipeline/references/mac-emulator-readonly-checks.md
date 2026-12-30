# Android checks on the founder's Mac without touching his emulator state

- Boot `medium_phone` with `-read-only -no-snapshot-load -no-snapshot-save -gpu host` from `~/android-emulator-37.4.4`. Nothing is written to the AVD, so there is nothing to restore. Prove it: sha256 of the AVD's qcow2 and snapshot files before and after.
- Build: EAS `staging-release` APK (all ABIs, own JS, staging server). Copy it to `/tmp` on the Mac, install, delete after. The Mac's emulator reaches the staging tailnet address as it is.
- Driver: `~/.hermes/state/jan-growth/first-session/emu.sh` (boot, stop) and `ph.py` (ui, tap, type, screenshots, `fresh`, `guest`, `top`).
- `-change-locale` does nothing on the Play image (no root). Change the language in Settings: add it, then drag it to the top. Search works in the system's own language only, so put English on top first. Android asks to replace a second region of one language, and asks for the digits for Saudi Arabia.
- Stock Android offers no English (Saudi Arabia). For such a pair use `cmd locale set-app-locales <package> --locales en-SA` after the install and before the first start, and say so in the report.
- Time zone: `cmd alarm set-timezone Asia/Riyadh`.
- Date-bound features (Ramadan, recaps, reminders): create the guest and switch reminders on at the REAL time, then `settings put global auto_time 0; cmd alarm set-time <epoch ms>` and reopen the app. A jump of weeks can leave the app on its loading screen, probably because the staging login looks expired: use a fresh guest per jump and do not report it as an app bug without proof.
- Notifications: read the plan first (`dumpsys alarm`, `origWhen` for the package), then wait for the note in `dumpsys notification --noredact`. Android may deliver minutes late, so "not there after 20 seconds" is not a failure while the alarm is still listed.
- Restart or layout flip on first open: clear logcat, `screenrecord`, start the app, then count process ids and `Loading JS Bundle` lines and look at a contact sheet of the frames.
- An expense that seems lost: read the staging row before naming a cause. `DOCKER_HOST` must be the rootless socket (see `tanda-staging.sh`); `deleted_at` set means undone, no row means never saved. Take a screenshot too: repeated runs hit the staging rate limit, and that card ("nothing was saved") leaves the same 0.00 total. Space the runs out and never say "confirmed" from the total alone.
- Close down every time: `emu.sh stop`, delete the APK and log from `/tmp`, compare the checksums.
- `input text` types Latin letters only. For an Arabic save use the suggested chip.
- Weekly recap: Sunday is for Egypt, Gulf (not UAE), Jordan and Iraq. A US phone gets Monday by design.
