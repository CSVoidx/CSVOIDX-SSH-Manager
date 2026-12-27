#!/usr/bin/env bash
set -Eeuo pipefail

BASE="/opt/csvoidx-manager"

echo "===================================="
echo "       CSVOIDX UPDATE MANAGER"
echo "===================================="

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Root access required"
    exit 1
fi

if [[ ! -d "$BASE" ]]; then
    echo "[ERROR] CSVOIDX Manager not installed"
    exit 1
fi

echo "[INFO] Installation found"
echo "[INFO] Automatic updates not enabled yet"
echo "[INFO] Update requires verified GitHub release"
echo "[OK] CSVOIDX UPDATE CHECK COMPLETED"
