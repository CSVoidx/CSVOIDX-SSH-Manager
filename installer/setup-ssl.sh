#!/usr/bin/env bash
set -euo pipefail

DOMAIN=$(cat /etc/csvoidx/domain.conf)

if [[ ! "$DOMAIN" =~ ^[a-zA-Z0-9.-]+$ ]]; then
    echo "[ERROR] Invalid domain"
    exit 1
fi

echo "[CSVOIDX] Checking SSL for $DOMAIN"

if [[ -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]]; then
    echo "[OK] SSL certificate already exists"
    exit 0
fi

echo "[CSVOIDX] Requesting SSL certificate..."

certbot --nginx \
    --non-interactive \
    --agree-tos \
    --register-unsafely-without-email \
    -d "$DOMAIN"

echo "[OK] SSL certificate installed"
