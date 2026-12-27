#!/usr/bin/env bash
set -Eeuo pipefail

CONF="/etc/systemd/system/ssh.socket.d/ports.conf"
BACKUP_DIR="/var/backups/csvoidx-ssh"
STATE="$BACKUP_DIR/original-state"
ORIGINAL="$BACKUP_DIR/original-ports.conf"

[[ $EUID -eq 0 ]] || {
    echo "[ERROR] Root access required"
    exit 1
}

[[ -f "$STATE" ]] || {
    echo "[ERROR] Original SSH state missing"
    exit 1
}

STATE_VALUE=$(cat "$STATE")

case "$STATE_VALUE" in
    EXISTED)
        [[ -f "$ORIGINAL" ]] || {
            echo "[ERROR] Original backup missing"
            exit 1
        }
        ;;
    ABSENT)
        [[ ! -e "$ORIGINAL" ]] || {
            echo "[ERROR] Conflicting backup state"
            exit 1
        }
        ;;
    *)
        echo "[ERROR] Invalid backup state"
        exit 1
        ;;
esac

echo "[INFO] Restoring original SSH configuration"

mkdir -p "$(dirname "$CONF")"

if [[ "$STATE_VALUE" == "EXISTED" ]]; then
    cp -a "$ORIGINAL" "$CONF"
else
    rm -f "$CONF"
fi

systemctl daemon-reload

echo "[INFO] Original configuration restored"
echo "[WARNING] SSH socket not restarted automatically"
echo "[INFO] Verify SSH access before activating changes"
