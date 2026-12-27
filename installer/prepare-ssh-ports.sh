#!/usr/bin/env bash
set -Eeuo pipefail

CONF="/etc/systemd/system/ssh.socket.d/ports.conf"
BACKUP_DIR="/var/backups/csvoidx-ssh"
STATE="$BACKUP_DIR/original-state"
ORIGINAL="$BACKUP_DIR/original-ports.conf"

[[ $EUID -eq 0 ]] || {
    echo "[ERROR] Root required"
    exit 1
}

if ! systemctl cat ssh.socket >/dev/null 2>&1; then
    echo "[ERROR] ssh.socket not found"
    exit 1
fi

if [[ -e "$STATE" || -e "$ORIGINAL" ]]; then
    echo "[ERROR] Previous backup exists; manual review required"
    exit 1
fi

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

if [[ -e "$CONF" ]]; then
    cp -a "$CONF" "$ORIGINAL"
    echo "EXISTED" > "$STATE"
else
    echo "ABSENT" > "$STATE"
fi

chmod 600 "$STATE"

echo "[OK] Original SSH configuration preserved"
echo "[INFO] No SSH configuration modified"
echo "[INFO] No services restarted"
