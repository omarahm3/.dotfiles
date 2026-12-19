#!/bin/bash
# Mac: run the 12 journeys ONE AT A TIME, easy on the emulator. Per flow: emulator alive + auth health check,
# run-flow.sh, close Chrome, 20 s pause. store second to last, reset-link last (it leaves Chrome open).
# Restarts the emulator only if it is dead (via /tmp/emu-restart.sh = this skill's scripts/emu-restart.sh).
# Usage on the Mac: nohup bash /tmp/gentle-run.sh >/dev/null 2>&1 </dev/null & disown ; results in /tmp/gentle.log
# Plain bash over SSH has no ~/.maestro/bin, node or docker on PATH: set them here.
export PATH=$HOME/.maestro/bin:/usr/local/bin:/opt/homebrew/bin:$HOME/.kiri/bin:$HOME/Library/Android/sdk/platform-tools:$PATH
export MAIL_BOX=http://127.0.0.1:54324/api/v1/ MAIL_LINK_ORIGIN=http://10.0.2.2:
cd ~/projects/tanda/packages/mobile/.maestro || exit 1
FLOWS="${FLOWS:-core-save-undo journey-ar-large-font journey-auth journey-back journey-cold-start journey-form journey-month-currency journey-notifications journey-shared-totals journey-voice journey-store journey-reset-link}"
: > /tmp/gentle.log
alive() { [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; }
for f in $FLOWS; do
  alive || { echo "emulator dead before $f, restarting" >> /tmp/gentle.log; bash /tmp/emu-restart.sh >> /tmp/gentle.log 2>&1; }
  [ "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:54321/auth/v1/health)" = 200 ] || echo "auth unhealthy before $f" >> /tmp/gentle.log
  s=$(date +%s)
  if ./scripts/run-flow.sh "flows/$f.yaml" > "/tmp/gentle-$f.log" 2>&1; then r=PASS; else r=FAIL; fi
  adb shell am force-stop com.android.chrome >/dev/null 2>&1
  echo "$r $(( $(date +%s) - s ))s $f $(date +%H:%M:%S)" >> /tmp/gentle.log
  sleep "${PAUSE_S:-20}"
done
echo "qemu crash reports today: $(ls ~/Library/Logs/DiagnosticReports/ | grep -c "qemu.*$(date +%Y-%m-%d)")" >> /tmp/gentle.log
