#!/usr/bin/env bash
set -euo pipefail

echo "===================================="
echo "    CSVOIDX SSH PORT VERIFICATION"
echo "===================================="

if ! systemctl is-active --quiet ssh.socket; then
    echo "[ERROR] SSH socket is inactive"
    exit 1
fi

echo "[OK] SSH socket is active"

echo
echo "[CHECK] Public SSH Port 22"

if ss -H -lnt | awk '$4 ~ /:22$/ {found=1} END {exit !found}'; then
    echo "[OK] Port 22 is listening"
else
    echo "[ERROR] Port 22 is not listening"
    exit 1
fi

echo
echo "[CHECK] Local SSH Port 8080"

if ss -H -lnt | awk '$4 == "127.0.0.1:8080" {found=1} END {exit !found}'; then
    echo "[OK] Port 8080 is listening locally"
else
    echo "[ERROR] Port 8080 is not listening"
    exit 1
fi

echo
echo "===================================="
echo "  CSVOIDX SSH PORT CHECK COMPLETED"
echo "===================================="
