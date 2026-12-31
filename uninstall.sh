#!/usr/bin/env bash
# CSVOIDX uninstaller. Removes the services, Nginx config, extra SSH ports and files.
# SSH users are kept unless you explicitly choose to delete them.
set -u

BASE="/opt/csvoidx-manager"
SSH_DROPIN_DIR="/etc/systemd/system/ssh.socket.d"
NGINX_CONF="/etc/nginx/conf.d/csvoidx-2052.conf"

main() {
    echo "===================================="
    echo "      CSVOIDX UNINSTALL MANAGER"
    echo "===================================="

    if [[ $EUID -ne 0 ]]; then
        echo "[ERROR] Root access required"
        return 1
    fi

    if [[ ! -d "$BASE" && ! -d /etc/csvoidx && ! -f /etc/systemd/system/csvoidx-ssh-ws.service ]]; then
        echo "[INFO] CSVOIDX Manager is not installed"
        return 0
    fi

    echo "This will remove:"
    echo "  - CSVOIDX services (WebSocket, proxy ports, accounting, usage page)"
    echo "  - Nginx config on port 2052 and extra SSH ports added by CSVOIDX"
    echo "  - $BASE, /etc/csvoidx and the 'csvoidx' command"
    echo "SSH users and their passwords are NOT deleted unless you choose so."
    echo
    local answer
    read -rp "Type UNINSTALL to continue: " answer
    if [[ "$answer" != "UNINSTALL" ]]; then
        echo "Cancelled. Nothing was changed."
        return 2
    fi

    local del_users="no" del_data="no"
    read -rp "Also delete usage/bandwidth data (/var/lib/csvoidx*)? (yes/no): " del_data
    if [[ -s /var/lib/csvoidx-manager/users.txt ]]; then
        read -rp "Also DELETE all CSVOIDX-managed SSH users and their home folders? (yes/no): " del_users
    fi

    echo
    echo "[1/6] Stopping services"
    local f unit
    for f in /etc/csvoidx/proxy/*; do
        [[ -f "$f" ]] || continue
        unit="csvoidx-sshproxy@${f##*/}"
        systemctl disable --now "$unit" >/dev/null 2>&1
        if command -v ufw >/dev/null 2>&1 && ufw status | grep -q '^Status: active'; then
            ufw delete allow "${f##*/}/tcp" >/dev/null 2>&1
        fi
    done
    for unit in csvoidx-ssh-ws csvoidx-ws csvoidx-accounting csvoidx-usage csvoidx-torrent csvoidx-backup.timer csvoidx-trial.timer csvoidx-reboot.timer csvoidx-desec.timer csvoidx-license.timer csvoidx-wgout.service; do
        systemctl disable --now "$unit" >/dev/null 2>&1
    done
    rm -f /etc/systemd/system/csvoidx-ssh-ws.service \
          /etc/systemd/system/csvoidx-ws.service \
          /etc/systemd/system/csvoidx-accounting.service \
          /etc/systemd/system/csvoidx-usage.service \
          /etc/systemd/system/csvoidx-torrent.service \
          /etc/systemd/system/csvoidx-backup.service \
          /etc/systemd/system/csvoidx-backup.timer \
          /etc/systemd/system/csvoidx-trial.service \
          /etc/systemd/system/csvoidx-license.service \
          /etc/systemd/system/csvoidx-license.timer \
          /etc/systemd/system/csvoidx-wgout.service \
          /etc/systemd/system/csvoidx-trial.timer \
          /etc/systemd/system/csvoidx-reboot.service \
          /etc/systemd/system/csvoidx-reboot.timer \
          /etc/systemd/system/csvoidx-desec.service \
          /etc/systemd/system/csvoidx-desec.timer \
          /etc/systemd/system/csvoidx-sshproxy@.service
    bash /opt/csvoidx-manager/wg-route.sh down >/dev/null 2>&1
    systemctl daemon-reload
    # remove the torrent firewall rules
    local ipt
    for ipt in iptables ip6tables; do
        command -v "$ipt" >/dev/null 2>&1 || continue
        while "$ipt" -w -D OUTPUT -j CSVOIDX_TORRENT 2>/dev/null; do :; done
        "$ipt" -w -F CSVOIDX_TORRENT 2>/dev/null
        "$ipt" -w -X CSVOIDX_TORRENT 2>/dev/null
    done

    # SSH banner added by menu 16
    if [[ -f /etc/ssh/sshd_config.d/00-csvoidx-banner.conf ]]; then
        rm -f /etc/ssh/sshd_config.d/00-csvoidx-banner.conf /etc/ssh/csvoidx-banner.txt
        systemctl reload ssh >/dev/null 2>&1
    fi

    echo "[2/6] Removing Nginx config"
    if [[ -f "$NGINX_CONF" ]]; then
        rm -f "$NGINX_CONF"
        if command -v nginx >/dev/null 2>&1 && nginx -t >/dev/null 2>&1; then
            systemctl reload nginx >/dev/null 2>&1
        fi
    fi

    echo "[3/6] Removing extra SSH ports"
    local ports_removed=0
    for f in "$SSH_DROPIN_DIR"/csvoidx-*.conf; do
        [[ -f "$f" ]] || continue
        if command -v ufw >/dev/null 2>&1 && ufw status | grep -q '^Status: active'; then
            ufw delete allow "$(grep -oE '[0-9]+$' "$f" | tail -n1)/tcp" >/dev/null 2>&1
        fi
        rm -f "$f"
        ports_removed=1
    done
    if (( ports_removed )); then
        systemctl daemon-reload
        systemctl stop ssh.service >/dev/null 2>&1
        systemctl restart ssh.socket >/dev/null 2>&1
        if ! systemctl is-active --quiet ssh.socket; then
            echo "[WARNING] ssh.socket is not active. Check: systemctl status ssh.socket"
        fi
    fi

    echo "[4/6] Deleting SSH users"
    if [[ "$del_users" == "yes" && -s /var/lib/csvoidx-manager/users.txt ]]; then
        local u
        while IFS= read -r u; do
            [[ "$u" =~ ^[a-z_][a-z0-9_-]{0,31}$ && "$u" != "root" ]] || continue
            id "$u" &>/dev/null || continue
            (( $(id -u "$u") >= 1000 )) || continue
            pkill -KILL -u "$u" 2>/dev/null
            userdel -r "$u" 2>/dev/null && echo "  deleted $u"
        done < /var/lib/csvoidx-manager/users.txt
    else
        echo "  SSH users kept"
    fi

    echo "[5/6] Removing data"
    if [[ "$del_data" == "yes" || "$del_users" == "yes" ]]; then
        rm -rf /var/lib/csvoidx /var/lib/csvoidx-manager
    else
        echo "  usage/bandwidth data kept in /var/lib/csvoidx*"
    fi

    echo "[6/6] Removing files"
    rm -f /usr/local/bin/csvoidx
    rm -rf /etc/csvoidx "$BASE"

    echo
    echo "CSVOIDX UNINSTALLED"
    echo "Backup files in /root/csvoidx-backups were kept."
    echo "3X-UI (if you installed it from menu 23) was NOT removed."
    echo "To install again, run the one-command installer."
    return 0
}

main "$@"
rc=$?
exit "$rc"
