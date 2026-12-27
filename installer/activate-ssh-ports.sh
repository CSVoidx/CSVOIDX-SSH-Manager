#!/usr/bin/env bash
set -Eeuo pipefail

BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE="/var/backups/csvoidx-ssh/original-state"
CONF="/etc/systemd/system/ssh.socket.d/ports.conf"

[[ $EUID -eq 0 ]] || exit 1
[[ -f "$STATE" ]] || {
    echo "[ERROR] SSH backup state missing"
    exit 1
}
[[ -f "$CONF" ]] || {
    echo "[ERROR] SSH configuration missing"
    exit 1
}

case "$(cat "$STATE")" in
    EXISTED)
        [[ -f /var/backups/csvoidx-ssh/original-ports.conf ]] || exit 1
        ;;
    ABSENT)
        [[ ! -e /var/backups/csvoidx-ssh/original-ports.conf ]] || exit 1
        ;;
    *)
        echo "[ERROR] Invalid backup state"
        exit 1
        ;;
esac

rollback() {
    trap - ERR
    echo "[WARNING] SSH activation failed"
    bash "$BASE/rollback-ssh-ports.sh"
    echo "[WARNING] Check SSH access before retrying"
}

trap rollback ERR

sshd -t
systemctl daemon-reload
systemctl restart ssh.socket
bash "$BASE/verify-ssh-ports.sh"

trap - ERR
echo "[OK] SSH activation verified"
