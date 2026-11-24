#!/usr/bin/env bash
set -euo pipefail

echo "======================================"
echo "       CSVOIDX SSH MANAGER"
echo "         PUBLIC INSTALLER"
echo "======================================"

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Run as root."
    exit 1
fi

if [[ ! -f /etc/os-release ]]; then
    echo "[ERROR] Unsupported operating system."
    exit 1
fi

. /etc/os-release

if [[ "$ID" != "ubuntu" || "$VERSION_ID" != "24.04" ]]; then
    echo "[ERROR] Ubuntu 24.04 required."
    exit 1
fi

echo "[OK] Ubuntu 24.04 detected"

while true; do
    read -rp "Enter Your Domain: " DOMAIN

    if [[ "$DOMAIN" =~ ^[a-zA-Z0-9]([a-zA-Z0-9.-]*[a-zA-Z0-9])?$ ]] &&
       [[ "$DOMAIN" == *.* ]] &&
       [[ "$DOMAIN" != *..* ]]; then
        break
    fi

    echo "[ERROR] Invalid domain. Try again."
done

echo
echo "Domain: $DOMAIN"
echo "Checking DNS..."

if ! command -v getent >/dev/null 2>&1; then
    echo "[ERROR] DNS lookup utility unavailable."
    exit 1
fi

if ! getent ahostsv4 "$DOMAIN" >/dev/null; then
    echo "[ERROR] Domain DNS lookup failed."
    exit 1
fi

echo "[OK] Domain resolves successfully"

mkdir -p /etc/csvoidx
printf '%s\n' "$DOMAIN" > /etc/csvoidx/domain.conf
chmod 644 /etc/csvoidx/domain.conf

echo
echo "[OK] Domain configuration saved"
echo "[OK] Installer preflight completed"
echo
echo "Next: Install SSH, Nginx, TLS and protocol services."

install -d -m 700 /var/lib/csvoidx-manager
install -d -m 700 /var/lib/csvoidx/bandwidth
touch /var/lib/csvoidx-manager/users.txt
chmod 600 /var/lib/csvoidx-manager/users.txt

echo "CSVOIDX storage initialization complete."

install -d -m 755 /opt/csvoidx-manager/modules

for module in registry expiry user-list; do
    install -m 644 "modules/$module.sh" \
        "/opt/csvoidx-manager/modules/$module.sh"
done

echo "CSVOIDX administration modules installed."

for module in ssh-users user-edit-delete ssh-password lock-user unlock-user renew-user; do
    bash -n "modules/$module.sh" || exit 1
    install -m 644 "modules/$module.sh" \
        "/opt/csvoidx-manager/modules/$module.sh"
done

echo "SSH administration modules ready."

for module in bandwidth-view protocol-manager; do
    install -m 644 "modules/$module.sh" \
        "/opt/csvoidx-manager/modules/$module.sh"
done

echo "[OK] Administration modules installed."

install -m 755 manager.sh /opt/csvoidx-manager/manager.sh

ln -sfn /opt/csvoidx-manager/manager.sh /usr/local/bin/csvoidx

echo "[OK] Manager launcher installed."
echo "Launch command: csvoidx"
