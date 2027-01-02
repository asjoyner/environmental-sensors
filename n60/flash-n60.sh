#!/bin/bash
# Back up the N60's flash, then write the ESPHome firmware. Usage: ./flash-n60.sh [port]
set -euo pipefail
cd "$(dirname "$0")"
port=${1:-/dev/ttyACM0}
[ -e "$port" ] || { echo "No $port. Plug in the N60, or pass the port name."; exit 1; }
[ -r "$port" ] && [ -w "$port" ] || { echo "No permission on $port. Run: sudo chmod a+rw $port   then run this again."; exit 1; }
sha256sum -c --quiet SHA256SUMS
if [ ! -x venv/bin/esptool ]; then
    python3 -m venv venv || { echo "Run: sudo apt install python3-venv   then run this again."; exit 1; }
    venv/bin/pip -q install 'esptool>=5,<6'
fi
et() { venv/bin/esptool --chip esp32s3 --port "$port" "$@"; }

echo "== 1/3 Identify"
et flash-id | tee chip.txt
grep -q '16MB' chip.txt || { echo "STOP: expected 16MB of flash. Nothing was changed."; exit 1; }

echo "== 2/3 Back up the current contents (a few minutes)"
if [ ! -s n60-original.bin ]; then
    et --baud 921600 read-flash 0 0x1000000 n60-original.partial
    [ "$(stat -c %s n60-original.partial)" -eq 16777216 ] || { echo "STOP: backup is incomplete. Nothing was changed."; exit 1; }
    mv n60-original.partial n60-original.bin
fi

echo "== 3/3 Write the new firmware"
read -rp "Backup saved as n60-original.bin. Write the firmware now? [y/N] " a
[ "$a" = y ] || { echo "Stopped. Nothing was changed."; exit 1; }
et --baud 921600 write-flash 0x0 n60-basement.factory.bin
echo "Done. Press the board's reset button, or unplug and replug its power and USB."
