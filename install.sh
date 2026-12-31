#!/usr/bin/env bash
set -Eeuo pipefail

# GitHub repo (owner/name)
REPO="${CSVOIDX_REPO:-CSVoidx/CSVOIDX-SSH-Manager}"
BRANCH="${CSVOIDX_BRANCH:-main}"
BASE="/opt/csvoidx-manager"
NGINX_CONF="/etc/nginx/conf.d/csvoidx-2052.conf"
SERVICE="/etc/systemd/system/csvoidx-ssh-ws.service"

die()  { echo "[ERROR] $*" >&2; exit 1; }
step() { echo; echo "==> $*"; }
trap 'echo "[ERROR] Install failed at line $LINENO: $BASH_COMMAND" >&2' ERR

echo "======================================"
echo "       CSVOIDX SSH MANAGER"
echo "         PUBLIC INSTALLER"
echo "======================================"

[[ $EUID -eq 0 ]] || die "Run as root."
[[ -f /etc/os-release ]] || die "Unsupported operating system."
. /etc/os-release
[[ "$ID" == "ubuntu" && "$VERSION_ID" == "24.04" ]] || die "Ubuntu 24.04 required."
echo "[OK] Ubuntu 24.04 detected"

valid_domain() {
    [[ "$1" =~ ^[a-zA-Z0-9]([a-zA-Z0-9.-]*[a-zA-Z0-9])?$ && "$1" == *.* && "$1" != *..* ]]
}

DOMAIN="${CSVOIDX_DOMAIN:-}"
if [[ -z "$DOMAIN" && -s /etc/csvoidx/domain.conf ]]; then
    DOMAIN=$(tr -d '\r\n' < /etc/csvoidx/domain.conf)
    echo "[INFO] Using saved domain: $DOMAIN"
fi
while ! valid_domain "$DOMAIN"; do
    read -rp "Enter Your Domain: " DOMAIN || die "No domain given."
    valid_domain "$DOMAIN" || echo "[ERROR] Invalid domain. Try again."
done
getent ahostsv4 "$DOMAIN" >/dev/null || die "Domain DNS lookup failed: $DOMAIN"
echo "[OK] Domain resolves: $DOMAIN"

step "Installing dependencies"
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y openssh-server nginx python3 python3-venv python3-pip \
    curl ca-certificates tar iproute2 openssl iptables

step "Fetching CSVOIDX files"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
SELF_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)

if [[ -f "$SELF_DIR/manager.sh" && -d "$SELF_DIR/modules" ]]; then
    SRC="$SELF_DIR"
else
    curl -fsSL "https://github.com/$REPO/archive/refs/heads/$BRANCH.tar.gz" -o "$TMP/src.tar.gz"
    mkdir "$TMP/src"
    tar -xzf "$TMP/src.tar.gz" -C "$TMP/src" --strip-components=1
    SRC="$TMP/src"
fi

for f in manager.sh ssh-ws.py ssh-proxy.py accounting.py usage-server.py torrent-apply.sh backup.sh telegram.py desec.py wg-route.sh license-client.py trial-reaper.sh reboot-task.sh modules installer/nginx-template.conf; do
    [[ -e "$SRC/$f" ]] || die "Missing file in source: $f"
done

mkdir -p "$BASE"
if [[ "$SRC" != "$BASE" ]]; then
    cp -r "$SRC/." "$BASE/"
fi
chmod 755 "$BASE" "$BASE/manager.sh" "$BASE/torrent-apply.sh" "$BASE/backup.sh" "$BASE/trial-reaper.sh" "$BASE/reboot-task.sh" "$BASE/wg-route.sh"

step "Creating data directories"
mkdir -p /etc/csvoidx /var/lib/csvoidx/bandwidth /var/lib/csvoidx/tokens /var/lib/csvoidx/usage /var/lib/csvoidx/torrent /var/lib/csvoidx/trials /var/lib/csvoidx/wgout /var/lib/csvoidx-manager/identities
chmod 700 /var/lib/csvoidx/wgout /var/lib/csvoidx/bandwidth /var/lib/csvoidx/tokens /var/lib/csvoidx/torrent /var/lib/csvoidx/trials /var/lib/csvoidx-manager
chmod 755 /var/lib/csvoidx/usage
touch /var/lib/csvoidx-manager/users.txt
chmod 600 /var/lib/csvoidx-manager/users.txt
printf '%s\n' "$DOMAIN" > /etc/csvoidx/domain.conf
chmod 644 /etc/csvoidx/domain.conf

step "Creating TLS certificate (self-signed)"
TLS_DIR=/etc/csvoidx/tls
mkdir -p "$TLS_DIR"
chmod 755 /etc/csvoidx "$TLS_DIR"
if [[ ! -s "$TLS_DIR/cert.pem" || ! -s "$TLS_DIR/key.pem" ]]; then
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$DOMAIN" \
        -keyout "$TLS_DIR/key.pem" -out "$TLS_DIR/cert.pem" 2>/dev/null
fi
chgrp nogroup "$TLS_DIR/key.pem"
chmod 640 "$TLS_DIR/key.pem"
chmod 644 "$TLS_DIR/cert.pem"

step "Checking SSH (configuration is not modified)"
systemctl is-active --quiet ssh.socket || systemctl is-active --quiet ssh || systemctl enable --now ssh
mkdir -p /run/sshd
SSHD_CONFIG=$(sshd -T)
SSH_PORT=$(awk '$1 == "port" && !p {p = $2} END {print p}' <<<"$SSHD_CONFIG")
[[ "$SSH_PORT" =~ ^[0-9]+$ ]] || die "Could not detect the SSH port."
echo "[OK] SSH port: $SSH_PORT"

step "Setting up Python environment"
python3 -m venv "$BASE/.venv"
"$BASE/.venv/bin/python" -m pip install --quiet "websockets>=13,<16"

step "Installing SSH WebSocket service"
cat > "$SERVICE" <<UNIT
[Unit]
Description=CSVOIDX SSH WebSocket Bridge
After=network.target ssh.service

[Service]
Type=simple
User=nobody
Environment=SSH_PORT=$SSH_PORT
WorkingDirectory=$BASE
ExecStart=$BASE/.venv/bin/python $BASE/ssh-ws.py
Restart=always
RestartSec=3
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
if [[ ! -f /etc/csvoidx/proxy/2052 ]]; then
    systemctl enable csvoidx-ssh-ws
    systemctl restart csvoidx-ssh-ws
fi

step "Installing bandwidth accounting service"
cat > /etc/systemd/system/csvoidx-accounting.service <<UNIT
[Unit]
Description=CSVOIDX Bandwidth Accounting
After=network.target ssh.service

[Service]
Type=simple
ExecStart=/usr/bin/python3 -I $BASE/accounting.py
Restart=always
RestartSec=3
NoNewPrivileges=true
ProtectHome=true

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable csvoidx-accounting
systemctl restart csvoidx-accounting

step "Installing usage page service"
cat > /etc/systemd/system/csvoidx-usage.service <<UNIT
[Unit]
Description=CSVOIDX Usage Page
After=network.target csvoidx-accounting.service

[Service]
Type=simple
User=nobody
ExecStart=/usr/bin/python3 -I $BASE/usage-server.py
Restart=always
RestartSec=3
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable csvoidx-usage
systemctl restart csvoidx-usage

step "Installing torrent block (per user)"
cat > /etc/systemd/system/csvoidx-torrent.service <<UNIT
[Unit]
Description=CSVOIDX per-user torrent block rules
After=network-pre.target ufw.service
Wants=network-pre.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/bash $BASE/torrent-apply.sh
SuccessExitStatus=0 3

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable csvoidx-torrent
bash "$BASE/torrent-apply.sh" || true

step "Installing trial account cleanup timer"
bash "$BASE/trial-reaper.sh" install-timer || echo "[WARNING] Could not enable the trial cleanup timer."

if [[ -f /etc/csvoidx/license.conf ]]; then
    step "Installing license check timer"
    cat > /etc/systemd/system/csvoidx-license.service <<UNIT
[Unit]
Description=CSVOIDX license check
After=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/bin/python3 -I $BASE/license-client.py check
UNIT
    cat > /etc/systemd/system/csvoidx-license.timer <<UNIT
[Unit]
Description=CSVOIDX daily license check

[Timer]
OnCalendar=*-*-* 03:30:00
RandomizedDelaySec=3600
Persistent=true

[Install]
WantedBy=timers.target
UNIT
    systemctl daemon-reload
    systemctl enable --now csvoidx-license.timer || echo "[WARNING] Could not enable the license timer."
fi

step "Configuring Nginx"
# Free port 80 from the stock Nginx welcome page
rm -f /etc/nginx/sites-enabled/default
if [[ ! -f /etc/csvoidx/proxy/2052 ]]; then
    [[ ! -f "$NGINX_CONF" ]] || cp "$NGINX_CONF" "$TMP/nginx.old"
    sed "s/DOMAIN/$DOMAIN/g" "$BASE/installer/nginx-template.conf" > "$NGINX_CONF"
fi
if ! nginx -t; then
    if [[ -f "$TMP/nginx.old" ]]; then cp "$TMP/nginx.old" "$NGINX_CONF"; else rm -f "$NGINX_CONF"; fi
    die "Nginx validation failed"
fi
systemctl enable nginx
systemctl restart nginx

if command -v ufw >/dev/null 2>&1 && ufw status | grep -q '^Status: active'; then
    ufw allow "$SSH_PORT/tcp"
    ufw allow 2052/tcp
fi

# Refresh proxy ports added earlier
for f in /etc/csvoidx/proxy/*; do
    [[ -f "$f" ]] || continue
    systemctl restart "csvoidx-sshproxy@${f##*/}"
done

ln -sfn "$BASE/manager.sh" /usr/local/bin/csvoidx

step "Verifying"
sleep 2
if [[ ! -f /etc/csvoidx/proxy/2052 ]]; then
    systemctl is-active --quiet csvoidx-ssh-ws || die "WebSocket service failed: journalctl -u csvoidx-ssh-ws"
    curl -fsS --max-time 8 -H "Host: $DOMAIN" http://127.0.0.1:2052/ || die "Nginx port 2052 not responding"
fi

if ! grep -qx 'passwordauthentication yes' <<<"$SSHD_CONFIG"; then
    echo "[WARNING] SSH password login is disabled; password users cannot connect."
fi

echo
echo "======================================"
echo "[OK] CSVOIDX INSTALLED"
echo "Domain : $DOMAIN"
echo "SSH    : $SSH_PORT"
echo "WS     : port 2052, path /ssh"
echo "Menu   : csvoidx"
echo "Usage  : csvoidx -> 10 (used / left / online)"
echo "Link   : csvoidx -> 8 (usage link to give each user)"
echo "Torrent: csvoidx -> 14 (block torrent for chosen users)"
echo "Backup : csvoidx -> 18 (backup)  |  19 (restore on a new VPS)"
echo "Trial  : csvoidx -> 9  |  Bulk: 11  |  Traffic: 13"
echo "Domain : csvoidx -> 15 (free deSEC domain)  |  Banner: 16  |  Reboot: 17"
echo "3X-UI  : csvoidx -> 23 (install / manage the 3X-UI panel)"
echo "Ports  : csvoidx -> 12 -> 6"
echo "======================================"
