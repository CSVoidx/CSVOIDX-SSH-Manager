#!/usr/bin/env bash
# Run by csvoidx-reboot.service at the scheduled time.
BASE="${CSVOIDX_BASE:-/opt/csvoidx-manager}"

# optional: send a fresh backup to Telegram first
if [[ -f /etc/csvoidx/reboot.backup && -x "$BASE/backup.sh" ]]; then
    bash "$BASE/backup.sh" auto || true
fi

sync
systemctl reboot
