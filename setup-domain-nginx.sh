#!/usr/bin/env bash
set -Eeuo pipefail

BASE="/opt/csvoidx-manager"
DOMAIN_FILE="/etc/csvoidx/domain.conf"

echo "===================================="
echo " CSVOIDX NGINX DOMAIN SETUP"
echo "===================================="

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Root access required"
    exit 1
fi

if [[ ! -f "$DOMAIN_FILE" ]]; then
    echo "[ERROR] Domain configuration missing"
    exit 1
fi

DOMAIN=$(tr -d '\r\n' < "$DOMAIN_FILE")

if [[ ! "$DOMAIN" =~ ^[a-zA-Z0-9]([a-zA-Z0-9.-]*[a-zA-Z0-9])?$ ]] || [[ "$DOMAIN" != *.* ]]; then
    echo "[ERROR] Invalid domain"
    exit 1
fi

TEMPLATE="$BASE/installer/nginx-template.conf"
TARGET="/etc/nginx/conf.d/csvoidx-2052.conf"

if [[ ! -f "$TEMPLATE" ]]; then
    echo "[ERROR] Nginx template missing"
    exit 1
fi

if [[ -e "$TARGET" ]]; then
    echo "[ERROR] Existing Nginx configuration detected"
    exit 1
fi

TEMP=$(mktemp)
trap 'rm -f "$TEMP"' EXIT

sed "s/DOMAIN/$DOMAIN/g" "$TEMPLATE" > "$TEMP"

echo "[INFO] Checking Nginx configuration"

cp "$TEMP" "$TARGET"

if ! nginx -t; then
    rm -f "$TARGET"
    echo "[ERROR] Nginx validation failed"
    exit 1
fi

systemctl reload nginx

echo "[OK] Nginx domain configuration installed"
echo "[OK] WebSocket HTTP Port: 2052"
echo "[OK] SSH WebSocket Path: /ssh"
echo "[OK] Test WebSocket Path: /ws"
