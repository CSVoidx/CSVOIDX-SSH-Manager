#!/usr/bin/env bash
set -Eeuo pipefail

BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "===================================="
echo " CSVOIDX INSTALLATION CONTROLLER"
echo "===================================="

STEPS=(
    "dependencies.sh"
    "setup-python.sh"
    "setup-ssh-ports.sh"
    "activate-ssh-ports.sh"
    "setup-ws-services.sh"
    "setup-domain-nginx.sh"
)

for step in "${STEPS[@]}"; do
    if [[ ! -f "$BASE/installer/$step" ]]; then
        echo "[ERROR] Missing installer: $step"
        exit 1
    fi
    echo "[READY] $step"
done

echo
echo "[INFO] Installation execution disabled"
echo "[INFO] Pending security and rollback testing"
echo "CSVOIDX INSTALLATION CONTROLLER READY"
