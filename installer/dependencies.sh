#!/usr/bin/env bash
set -euo pipefail

echo "[CSVOIDX] Installing dependencies..."

export DEBIAN_FRONTEND=noninteractive

apt-get update

apt-get install -y \
    openssh-server \
    nginx \
    certbot \
    python3-certbot-nginx \
    python3 \
    python3-venv \
    python3-pip \
    curl \
    ca-certificates \
    unzip \
    jq

systemctl enable --now ssh
systemctl enable --now nginx

echo "[OK] Dependencies installed"
echo "[OK] SSH service enabled"
echo "[OK] Nginx service enabled"
