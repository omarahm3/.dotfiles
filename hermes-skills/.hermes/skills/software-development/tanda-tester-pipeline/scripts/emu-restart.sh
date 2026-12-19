#!/bin/bash
# Run ON THE MAC (scp it to /tmp first): restart AVD medium_phone cold and wait for boot.
# GPU (default host) / EXTRA env. The tanda_signed_in snapshot only loads under -gpu host.
# If a host boot dies with hvf_map_safe FATAL, boot once in software first:
#   GPU=swiftshader_indirect EXTRA=-no-window bash /tmp/emu-restart.sh && bash /tmp/emu-restart.sh
export PATH=$HOME/Library/Android/sdk/platform-tools:$PATH
E=/opt/homebrew/share/android-commandlinetools/emulator/emulator
stop() { adb emu kill >/dev/null 2>&1; sleep 3; for p in $(pgrep -f qemu-system-aarch64) $(pgrep -f crashpad_handler); do kill -9 "$p" 2>/dev/null; done; sleep 3; rm -f ~/.android/avd/medium_phone.avd/*.lock; }
stop
for try in 1 2 3 4; do
  nohup "$E" -avd medium_phone -no-boot-anim -gpu ${GPU:-host} ${EXTRA:-} -no-snapshot-load > /tmp/emu.log 2>&1 < /dev/null & disown
  for i in $(seq 1 40); do
    [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { echo "booted (try $try)"; exit 0; }
    grep -q FATAL /tmp/emu.log && break
    sleep 4
  done
  echo "try $try failed: $(grep -m1 -o 'FATAL[^,]*' /tmp/emu.log)"
  stop; sleep 5
done
exit 1
