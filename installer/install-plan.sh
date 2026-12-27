#!/usr/bin/env bash
set -Eeuo pipefail

echo "======================================"
echo "   CSVOIDX SSH MANAGER INSTALL PLAN"
echo "======================================"

STEPS=(
    "Install system dependencies"
    "Configure Python environment"
    "Back up original SSH configuration"
    "Configure SSH ports 22 and 8080"
    "Activate and verify SSH ports"
    "Install WebSocket services"
    "Configure Nginx and domain"
    "Validate services and connectivity"
)

for i in "${!STEPS[@]}"; do
    printf '[%02d] %s\n' "$((i+1))" "${STEPS[$i]}"
done

echo
echo "[INFO] Dry run only"
echo "[INFO] No services modified"
echo "[INFO] No packages installed"
echo
echo "CSVOIDX INSTALL PLAN READY"
