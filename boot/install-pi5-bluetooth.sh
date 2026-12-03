#!/bin/bash
# =====================================================================
# Pi 5: keep the house battery's Bluetooth link working.
#
#   sudo bash ~/helm/boot/install-pi5-bluetooth.sh            # install
#   sudo bash ~/helm/boot/install-pi5-bluetooth.sh --remove   # undo
#
# Installs the three small pieces in boot/pi5-bluetooth/ (see its
# README.md for why each exists) and unblocks Bluetooth. Safe to run
# twice. Files are COPIED, root-owned, rather than run from ~/helm,
# because they run as root.
# =====================================================================
set -euo pipefail
[ "$(id -u)" = "0" ] || { echo "run me with sudo" >&2; exit 1; }

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/pi5-bluetooth"
HOOK=/etc/NetworkManager/dispatcher.d/90-onboard-wifi-powersave-off
DROPIN=/etc/systemd/system/signalk.service.d/wait-bluetooth.conf
NUDGE=/usr/local/sbin/bt-battery-nudge
UNIT=/etc/systemd/system/bt-battery-nudge.service
ok(){ printf '   %s\n' "$*"; }

if [ "${1:-}" = "--remove" ]; then
  systemctl disable bt-battery-nudge 2>/dev/null || true
  rm -f "$HOOK" "$DROPIN" "$NUDGE" "$UNIT"
  rmdir --ignore-fail-on-non-empty "$(dirname "$DROPIN")" 2>/dev/null || true
  systemctl daemon-reload
  ok "removed (Wi-Fi power saving returns at the next boot)"
  exit 0
fi

install -D -o root -g root -m 0755 "$SRC/90-onboard-wifi-powersave-off" "$HOOK"
install -D -o root -g root -m 0644 "$SRC/signalk-wait-bluetooth.conf" "$DROPIN"
install -D -o root -g root -m 0755 "$SRC/bt-battery-nudge" "$NUDGE"
install -D -o root -g root -m 0644 "$SRC/bt-battery-nudge.service" "$UNIT"
systemctl daemon-reload
systemctl enable bt-battery-nudge >/dev/null 2>&1
ok "installed $HOOK"
ok "installed $DROPIN"
ok "installed $NUDGE + bt-battery-nudge.service (enabled)"

# A drive moved from a Pi 4 starts with Bluetooth soft-blocked on the Pi 5.
# Unblocked once, systemd-rfkill keeps it unblocked across reboots.
rfkill unblock bluetooth 2>/dev/null && ok "Bluetooth unblocked" || true
# Power saving off now too, without waiting for the hotspot to come up again.
for n in /sys/class/net/*; do
  [ "$(basename "$(readlink -f "$n/device/driver" 2>/dev/null)")" = brcmfmac ] &&
    iw dev "$(basename "$n")" set power_save off 2>/dev/null &&
    ok "power saving off on $(basename "$n")"
done
ok "done - takes full effect at the next boot"
