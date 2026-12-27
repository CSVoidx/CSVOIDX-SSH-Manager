#!/usr/bin/env bash
set -Eeuo pipefail

BASE="/opt/csvoidx-manager"

echo "===================================="
echo " CSVOIDX PYTHON ENVIRONMENT SETUP"
echo "===================================="

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Root access required"
    exit 1
fi

if [[ ! -d "$BASE" ]]; then
    echo "[ERROR] CSVOIDX installation directory missing"
    exit 1
fi

python3 -m venv "$BASE/.venv"

"$BASE/.venv/bin/python" -m pip install \
    "websockets>=13,<16"

"$BASE/.venv/bin/python" -c \
    "import websockets; print('[OK] WebSockets installed:', websockets.version)"

echo "[OK] CSVOIDX PYTHON ENVIRONMENT READY"
