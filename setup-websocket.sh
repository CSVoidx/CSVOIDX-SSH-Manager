#!/usr/bin/env bash
set -euo pipefail

APP="/opt/csvoidx-manager"
SERVICE="/etc/systemd/system/csvoidx-ws.service"

echo "[CSVOIDX] Setting up WebSocket..."

python3 -m venv "$APP/.venv"
"$APP/.venv/bin/python" -m pip install "websockets==17.4"

if [[ ! -f "$APP/ws-test.py" ]]; then
    echo "[ERROR] WebSocket backend missing"
    exit 1
fi

if [[ -f "$SERVICE" ]]; then
    echo "[OK] Existing WebSocket service preserved"
    exit 0
fi

cat > "$SERVICE" <<'UNIT'
[Unit]
Description=CSVOIDX WebSocket Service
After=network.target

[Service]
Type=simple
User=nobody
WorkingDirectory=/opt/csvoidx-manager
ExecStart=/opt/csvoidx-manager/.venv/bin/python /opt/csvoidx-manager/ws-test.py
Restart=on-failure
RestartSec=3
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable --now csvoidx-ws

echo "[OK] WebSocket service installed"
