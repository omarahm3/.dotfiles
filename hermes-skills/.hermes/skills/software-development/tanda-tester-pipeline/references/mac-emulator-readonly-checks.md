# Android checks on the founder's Mac without touching his emulator state

- Boot `medium_phone` with `-read-only -no-snapshot-load -no-snapshot-save -gpu host` from `~/android-emulator-37.4.4`. Nothing is written to the AVD, so there is nothing to restore. Prove it: sha256 of the AVD's qcow2 and snapshot files before and after.
- Build: EAS `staging-release` APK (all ABIs, own JS, staging server). Copy it to `/tmp` on the Mac, install, delete after. The Mac's emulator reaches the staging tailnet address as it is.
- Driver: `~/.hermes/state/jan-growth/first-session/emu.sh` (boot, stop) and `ph.py` (ui, tap, type, screenshots, `fresh`, `guest`, `top`).
- `-change-locale` does nothing on the Play image (no root). Change the language in Settings: add it, then drag it to the top. Search works in the system's own language only, so put English on top first. Android asks to replace a second region of one language, and asks for the digits for Saudi Arabia.
- Stock Android offers no English (Saudi Arabia). For such a pair use `cmd locale set-app-locales <package> --locales en-SA` after the install and before the first start, and say so in the report.
- Time zone: `cmd alarm set-timezone Asia/Riyadh`.
- `input text` types Latin letters only. For an Arabic save use the suggested chip.
- Weekly recap: Sunday is for Egypt, Gulf (not UAE), Jordan and Iraq. A US phone gets Monday by design.
