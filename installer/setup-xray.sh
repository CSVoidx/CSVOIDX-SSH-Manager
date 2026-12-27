#!/usr/bin/env bash
set -euo pipefail

echo "[CSVOIDX] Checking Xray installation..."

if command -v xray >/dev/null 2>&1; then
    echo "[OK] Xray already installed"
    xray version | head -n 1
    exit 0
fi

echo "[INFO] Xray is not installed."
echo "[INFO] Official installer:"
echo "https://github.com/XTLS/Xray-install"

echo
echo "[NEXT] Verify and install Xray from its official release."
echo "[NEXT] Configure VLESS, WebSocket and TLS separately."
