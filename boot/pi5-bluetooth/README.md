# Pi 5: house battery over Bluetooth

On the Pi 5 the Eco-Worthy battery (BT Sensors plugin, see
`boat/bt-sensors/README.md`) would not connect. Found on 2026-12-02:

1. **Bluetooth soft-blocked.** A drive moved from a Pi 4 boots the Pi 5 with
   Bluetooth blocked (`rfkill list`). `rfkill unblock bluetooth` once;
   systemd-rfkill keeps it unblocked after that.
2. **Wi-Fi power saving on the built-in radio.** Wi-Fi and Bluetooth share
   the chip, and the boat hotspot runs on it (wlan0, AP mode). With power
   saving on, every LE connect ended in HCI `0x3e` (Connection Failed to be
   Established). Fix: `90-onboard-wifi-powersave-off`, a NetworkManager
   dispatcher hook that turns it off whenever the built-in radio comes up.
3. **Plugin started before the adapter.** BT Sensors checks the adapter once
   when Signal K starts; if it is off then, the battery is never activated.
   Fix: `signalk-wait-bluetooth.conf`, a signalk.service drop-in that waits
   (at most 60 s) for `Powered: yes`.
4. **Still most connects fail while the hotspot runs**, but a link that gets
   through holds. Restarting Signal K and pausing the hotspot for 15 s
   connected it every time by hand. Fix: `bt-battery-nudge` (+ service), run
   once at boot; it does that only if the battery is not connected ~2 min
   after Signal K starts, at most 3 times. It never runs after boot.

Tried and NOT kept: longer LE connection intervals in
`/etc/bluetooth/main.conf` (no change).

Install / undo: `sudo bash ~/helm/boot/install-pi5-bluetooth.sh [--remove]`

Check after a boot:
`journalctl -u bt-battery-nudge -b -o cat | grep -E "battery|restarting|pausing"`
- `battery connected` alone: nothing needed doing.
- frequent `restarting` / `pausing`: the shared radio is struggling; a USB
  Bluetooth adapter (Realtek RTL8761B, e.g. TP-Link UB500) for the battery
  is the real fix, after which `--remove` this.

If the battery drops mid-day: `sudo systemctl restart signalk`.
