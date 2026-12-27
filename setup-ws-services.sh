#!/usr/bin/env bash
set -Eeuo pipefail

BASE="/opt/csvoidx-manager"

echo "===================================="
echo " CSVOIDX WEBSOCKET SERVICES SETUP"
echo "===================================="

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Root access required"
    exit 1
fi

for file in \
    "$BASE/ssh-ws.py" \
    "$BASE/ws-test.py" \
    "$BASE/.venv/bin/python"
do
    if [[ ! -f "$file" ]]; then
        echo "[ERROR] Missing: $file"
        exit 1
    fi
done

echo "[INFO] Installing WebSocket services"

bash "$BASE/installer/setup-websocket.sh"
bash "$BASE/installer/setup-ssh-websocket.sh"

echo "[INFO] Verifying services"

systemctl is-active --quiet csvoidx-ws
systemctl is-active --quiet csvoidx-ssh-ws

echo "[OK] WebSocket services active"
