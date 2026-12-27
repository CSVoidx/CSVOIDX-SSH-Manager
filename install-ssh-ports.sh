#!/usr/bin/env bash
set -Eeuo pipefail

BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "===================================="
echo "  CSVOIDX SSH PORT INSTALLER"
echo "===================================="

STEPS=(
    prepare-ssh-ports.sh
    setup-ssh-ports.sh
    activate-ssh-ports.sh
    verify-ssh-ports.sh
    rollback-ssh-ports.sh
)

ERRORS=0

for step in "${STEPS[@]}"; do
    if [[ ! -f "$BASE/$step" ]]; then
        echo "[MISSING] $step"
        ERRORS=$((ERRORS + 1))
    elif bash -n "$BASE/$step"; then
        echo "[OK] $step"
    else
        echo "[ERROR] Syntax: $step"
        ERRORS=$((ERRORS + 1))
    fi
done

echo

if [[ "$ERRORS" -ne 0 ]]; then
    echo "[ERROR] Installer validation failed"
    exit 1
fi

echo "[OK] All SSH installer scripts detected"
echo "[INFO] Execution disabled until rollback integration is verified"
echo "[INFO] No SSH configuration modified"
echo "CSVOIDX STEP 21.12 READY"
