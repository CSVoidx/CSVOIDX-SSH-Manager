#!/usr/bin/env bash
set -euo pipefail

DOMAIN=$(cat /etc/csvoidx/domain.conf)
TEMPLATE="/opt/csvoidx-manager/installer/nginx-template.conf"
CONFIG="/etc/nginx/conf.d/csvoidx-domain.conf"

[[ -f "$TEMPLATE" ]] || {
    echo "[ERROR] Nginx template missing"
    exit 1
}

[[ "$DOMAIN" =~ ^[a-zA-Z0-9.-]+$ ]] || {
    echo "[ERROR] Invalid domain"
    exit 1
}

echo "[CSVOIDX] Configuring Nginx for $DOMAIN"

# Preserve existing configuration
if [[ -f "$CONFIG" ]]; then
    cp "$CONFIG" "${CONFIG}.backup"
fi

sed "s/DOMAIN/$DOMAIN/g" "$TEMPLATE" > "$CONFIG"

if nginx -t; then
    systemctl reload nginx
    echo "[OK] Nginx configured successfully"
else
    echo "[ERROR] Nginx configuration failed"
    if [[ -f "${CONFIG}.backup" ]]; then
        cp "${CONFIG}.backup" "$CONFIG"
    else
        rm -f "$CONFIG"
    fi
    exit 1
fi
