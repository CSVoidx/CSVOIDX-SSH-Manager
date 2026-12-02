#!/usr/bin/env bash
set -Eeuo pipefail

BASE="/opt/csvoidx-manager"

echo "===================================="
echo "      CSVOIDX UNINSTALL MANAGER"
echo "===================================="

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Root access required"
    exit 1
fi

if [[ ! -d "$BASE" ]]; then
    echo "[INFO] CSVOIDX Manager not installed"
    exit 0
fi

echo "[OK] CSVOIDX installation detected"

echo
echo "[INFO] Checking managed services"

for service in csvoidx-ws csvoidx-ssh-ws csvoidx-accounting csvoidx-usage; do
    if systemctl list-unit-files "${service}.service" --no-legend 2>/dev/null | grep -q "${service}.service"; then
        echo "[FOUND] $service"
    else
        echo "[NOT FOUND] $service"
    fi
done

echo
echo "[INFO] Automatic uninstall disabled"
echo "[INFO] SSH users and system services preserved"
echo "[INFO] No files deleted"

echo
echo "CSVOIDX UNINSTALL PRECHECK COMPLETED"
