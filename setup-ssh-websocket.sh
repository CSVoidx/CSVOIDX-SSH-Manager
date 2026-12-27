#!/usr/bin/env bash
set -Eeuo pipefail

BASE="/opt/csvoidx-manager"
SERVICE="/etc/systemd/system/csvoidx-ssh-ws.service"

echo "===================================="
echo " CSVOIDX SSH WEBSOCKET INSTALLER"
echo "===================================="

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Root access required"
    exit 1
fi

if [[ ! -f "$BASE/ssh-ws.py" ]]; then
    echo "[ERROR] ssh-ws.py not found"
    exit 1
fi

if [[ ! -x "$BASE/.venv/bin/python" ]]; then
    echo "[ERROR] Python virtual environment missing"
    exit 1
fi

if [[ -e "$SERVICE" ]]; then
    echo "[ERROR] Existing service detected; refusing to overwrite"
    exit 1
fi

cat > "$SERVICE" <<'SERVICEFILE'
[Unit]
Description=CSVOIDX SSH WebSocket Bridge
After=network.target ssh.service

[Service]
Type=simple
User=root
WorkingDirectory=/opt/csvoidx-manager
ExecStart=/opt/csvoidx-manager/.venv/bin/python /opt/csvoidx-manager/ssh-ws.py
Restart=always
RestartSec=3
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
SERVICEFILE

systemctl daemon-reload
systemctl enable --now csvoidx-ssh-ws

if ! systemctl is-active --quiet csvoidx-ssh-ws; then
    echo "[ERROR] SSH WebSocket service failed"
    exit 1
fi

echo "[OK] CSVOIDX SSH WEBSOCKET SERVICE ACTIVE"
