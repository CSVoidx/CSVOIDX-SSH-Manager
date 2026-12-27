#!/usr/bin/env bash
set -Eeuo pipefail

BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF="/etc/systemd/system/ssh.socket.d/ports.conf"
STATE="/var/backups/csvoidx-ssh/original-state"

[[ $EUID -eq 0 ]] || {
    echo "[ERROR] Root required"
    exit 1
}

[[ -f "$STATE" ]] || {
    echo "[ERROR] Run prepare-ssh-ports.sh first"
    exit 1
}

mkdir -p "$(dirname "$CONF")"

cat > "$CONF" <<'PORTS'
[Socket]
ListenStream=
ListenStream=0.0.0.0:22
ListenStream=[::]:22
ListenStream=127.0.0.1:8080
PORTS

echo "[OK] SSH configuration prepared"
echo "[INFO] Activation pending"
