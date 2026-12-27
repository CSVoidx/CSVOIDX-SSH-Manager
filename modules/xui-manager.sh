#!/usr/bin/env bash
# Menu 23: install and manage the 3X-UI panel (official installer by MHSanaei).

XUI_INSTALL_URL="${CSVOIDX_XUI_URL:-https://raw.githubusercontent.com/MHSanaei/3x-ui/master/install.sh}"
XUI_BIN="${CSVOIDX_XUI_BIN:-/usr/local/x-ui/x-ui}"
XUI_DB="${CSVOIDX_XUI_DB:-/etc/x-ui/x-ui.db}"
XUI_BK_DIR="${CSVOIDX_BACKUP_DIR:-/root/csvoidx-backups}"

xui_installed() {
    [[ -x "$XUI_BIN" ]] || command -v x-ui >/dev/null 2>&1
}

xui_need() {
    xui_installed || { echo "3X-UI is not installed. Use option 1 first."; return 1; }
}

xui_csvoidx_ports() {
    local p ports="" f
    ports="$(sshd -T 2>/dev/null | awk '$1 == "port" {printf "%s ", $2}')"
    [[ -f /etc/nginx/conf.d/csvoidx-2052.conf ]] && ports+="2052 "
    for f in /etc/csvoidx/proxy/*; do
        [[ -f "$f" ]] && ports+="${f##*/} "
    done
    for p in /etc/systemd/system/ssh.socket.d/csvoidx-*.conf; do
        [[ -f "$p" ]] || continue
        p=${p##*/csvoidx-}; ports+="${p%.conf} "
    done
    printf '%s\n' "$ports"
}

xui_status_line() {
    if xui_installed; then
        printf 'Status: INSTALLED, service %s\n' "$(systemctl is-active x-ui 2>/dev/null || echo unknown)"
    else
        echo "Status: not installed"
    fi
}

# xui_install [version]
xui_install() {
    local ver="${1:-}" tmp ok

    if xui_installed; then
        echo "3X-UI is already installed. Use option 8 to update."
        return 0
    fi
    if [[ -n "$ver" && ! "$ver" =~ ^v?[0-9]+(\.[0-9]+){1,3}$ ]]; then
        echo "Invalid version. Example: v2.6.0"
        return 1
    fi

    echo
    echo "This downloads and runs the official 3X-UI installer:"
    echo "  $XUI_INSTALL_URL"
    echo
    echo "Ports already used by CSVOIDX / SSH (do NOT use them for the panel):"
    echo "  $(xui_csvoidx_ports)"
    if ss -ltnH 2>/dev/null | awk '{print $4}' | grep -qE ':80$'; then
        echo "Port 80 is in use. If the installer offers a Let's Encrypt certificate that needs port 80, skip it."
    fi
    echo "Write down the panel address, username and password it prints at the end."
    echo
    read -rp "Type YES to install 3X-UI: " ok
    [[ "$ok" == "YES" ]] || { echo "Cancelled."; return 0; }

    tmp=$(mktemp) || return 1
    if ! curl -fsSL --max-time 60 -o "$tmp" "$XUI_INSTALL_URL"; then
        rm -f -- "${tmp:?}"
        echo "Download failed. Check the internet connection of the VPS."
        return 1
    fi
    if [[ "$(head -c 2 "$tmp")" != "#!" ]] || (( $(stat -c %s "$tmp") > 1048576 )); then
        rm -f -- "${tmp:?}"
        echo "The downloaded file is not a shell script. Stopped."
        return 1
    fi
    if [[ -n "$ver" ]]; then
        [[ "$ver" == v* ]] || ver="v$ver"
        bash "$tmp" "$ver"
    else
        bash "$tmp"
    fi
    rm -f -- "${tmp:?}"
    echo
    if xui_installed; then
        echo "3X-UI installed. Show the login again with option 3."
    else
        echo "3X-UI does not look installed. Read the messages above."
    fi
}

xui_install_version() {
    local ver
    read -rp "Version (e.g. v2.6.0): " ver
    xui_install "$ver"
}

xui_info() {
    local out port base ip
    xui_need || return 1
    echo
    echo "---------- 3X-UI panel settings ----------"
    out=$("$XUI_BIN" setting -show true 2>&1) || out=$("$XUI_BIN" setting -show 2>&1)
    printf '%s\n' "$out"
    echo "------------------------------------------"
    port=$(awk -F': *' 'tolower($1) ~ /^port$/ {print $2; exit}' <<< "$out" | tr -dc '0-9')
    base=$(awk -F': *' 'tolower($1) ~ /webbasepath/ {print $2; exit}' <<< "$out" | tr -d '[:space:]')
    ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    if [[ -n "$port" ]]; then
        [[ -n "$base" ]] || base="/"
        [[ "$base" == /* ]] || base="/$base"
        echo "Panel URL: http://${ip:-YOUR_VPS_IP}:${port}${base}   (https:// if you set a certificate)"
    fi
    echo "Open the panel port in your cloud firewall if the page does not load."
}

xui_reset_login() {
    local u p
    xui_need || return 1
    read -rp "New panel username: " u
    [[ "$u" =~ ^[A-Za-z0-9_.-]{3,32}$ ]] || { echo "Username: 3-32 letters, numbers, . _ -"; return 1; }
    read -rsp "New panel password (min 8): " p; echo
    (( ${#p} >= 8 )) || { echo "Password too short."; return 1; }
    if "$XUI_BIN" setting -username "$u" -password "$p"; then
        systemctl restart x-ui
        echo "Login changed. Panel restarted."
    else
        echo "Could not change the login."
    fi
}

xui_service_menu() {
    local opt
    xui_need || return 1
    echo " [1] Status  [2] Start  [3] Stop  [4] Restart  [5] Last 30 log lines  [0] Back"
    read -rp "Select option: " opt
    case "$opt" in
        1) systemctl status x-ui --no-pager ;;
        2) systemctl start x-ui && echo "Started." ;;
        3) systemctl stop x-ui && echo "Stopped." ;;
        4) systemctl restart x-ui && echo "Restarted." ;;
        5) journalctl -u x-ui -n 30 --no-pager ;;
        0) ;;
        *) echo "Invalid option." ;;
    esac
}

xui_open_cli() {
    xui_need || return 1
    if command -v x-ui >/dev/null 2>&1; then x-ui; else "$XUI_BIN"; fi
}

xui_backup() {
    local ts out pass1 pass2 ans
    xui_need || return 1
    [[ -f "$XUI_DB" ]] || { echo "Database not found: $XUI_DB"; return 1; }

    ts=$(date +%Y%m%d-%H%M%S)
    mkdir -p "$XUI_BK_DIR" && chmod 700 "$XUI_BK_DIR"
    out="$XUI_BK_DIR/x-ui-$ts.db"

    if command -v sqlite3 >/dev/null 2>&1; then
        sqlite3 "$XUI_DB" ".backup '$out'" || cp -p -- "$XUI_DB" "$out"
    else
        cp -p -- "$XUI_DB" "$out"
    fi
    [[ -s "$out" ]] || { echo "Backup failed."; return 1; }

    read -rsp "Password for the file (empty = none): " pass1; echo
    if [[ -n "$pass1" ]]; then
        read -rsp "Repeat password: " pass2; echo
        [[ "$pass1" == "$pass2" && ${#pass1} -ge 6 ]] || { rm -f -- "${out:?}"; echo "Passwords differ or shorter than 6."; return 1; }
        if CSVOIDX_BK_PASS="$pass1" openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt \
            -in "$out" -out "$out.enc" -pass env:CSVOIDX_BK_PASS; then
            rm -f -- "${out:?}"
            out="$out.enc"
        else
            rm -f -- "${out:?}" "${out:?}.enc"
            echo "Encryption failed."
            return 1
        fi
    fi
    chmod 600 "$out"
    echo "3X-UI database saved: $out"

    if declare -F tg_configured >/dev/null && tg_configured; then
        read -rp "Send it to your Telegram bot chat? (yes/no): " ans
        if [[ "$ans" == "yes" ]]; then
            tg_run "$(tg_get TOKEN)" "$(tg_get CHAT)" send "$out" "3X-UI database $(date '+%Y-%m-%d %H:%M')" && echo "Sent."
        fi
    fi
}

xui_restore() {
    local file pass work src before
    xui_need || return 1

    echo "Saved 3X-UI backups:"
    ls -1t "$XUI_BK_DIR"/x-ui-*.db* 2>/dev/null | sed 's/^/  /' || true
    read -rp "Path of the backup file (.db or .db.enc): " file
    [[ -f "$file" ]] || { echo "File not found."; return 1; }

    work=$(mktemp -d) || return 1
    chmod 700 "$work"
    src="$file"
    if [[ "$(head -c 8 -- "$file" | tr -d '\0')" == "Salted__" ]]; then
        read -rsp "Backup password: " pass; echo
        src="$work/plain.db"
        if ! CSVOIDX_BK_PASS="$pass" openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 \
            -in "$file" -out "$src" -pass env:CSVOIDX_BK_PASS 2>/dev/null; then
            rm -rf -- "${work:?}"
            echo "Wrong password or damaged file."
            return 1
        fi
    fi
    if [[ "$(head -c 15 -- "$src")" != "SQLite format 3" ]]; then
        rm -rf -- "${work:?}"
        echo "This is not a 3X-UI (SQLite) database file."
        return 1
    fi

    read -rp "Replace the current panel database with this file? Type RESTORE: " pass
    [[ "$pass" == "RESTORE" ]] || { rm -rf -- "${work:?}"; echo "Cancelled."; return 0; }

    mkdir -p "$XUI_BK_DIR" && chmod 700 "$XUI_BK_DIR"
    before="$XUI_BK_DIR/x-ui-before-restore-$(date +%Y%m%d-%H%M%S).db"
    systemctl stop x-ui 2>/dev/null
    [[ -f "$XUI_DB" ]] && cp -p -- "$XUI_DB" "$before" && chmod 600 "$before"
    mkdir -p "$(dirname "$XUI_DB")"
    install -m 600 -o root -g root "$src" "$XUI_DB"
    rm -f -- "${XUI_DB:?}-wal" "${XUI_DB:?}-shm"
    rm -rf -- "${work:?}"
    systemctl start x-ui
    echo "Restored. The previous database was kept as: $before"
    echo "Panel status: $(systemctl is-active x-ui)"
}

xui_update() {
    xui_need || return 1
    echo "Updating 3X-UI with its own updater..."
    if command -v x-ui >/dev/null 2>&1; then
        x-ui update
    else
        echo "The x-ui command was not found. Run the official installer again to update:"
        echo "  bash <(curl -Ls $XUI_INSTALL_URL)"
        return 1
    fi
}

xui_uninstall() {
    local ans
    xui_need || return 1
    echo "This removes the 3X-UI panel and its Xray config. CSVOIDX stays untouched."
    echo "Tip: take a database backup first (option 6)."
    read -rp "Type UNINSTALL 3XUI to continue: " ans
    [[ "$ans" == "UNINSTALL 3XUI" ]] || { echo "Cancelled."; return 0; }
    if command -v x-ui >/dev/null 2>&1; then
        x-ui uninstall
    else
        systemctl disable --now x-ui 2>/dev/null
        echo "x-ui command missing; service stopped only."
    fi
}

xui_menu() {
    local opt
    while true; do
        echo
        echo "========== 3X-UI PANEL =========="
        xui_status_line
        echo " [1] Install 3X-UI (latest)"
        echo " [2] Install a specific version"
        echo " [3] Panel login / URL"
        echo " [4] Change panel username / password"
        echo " [5] Start / Stop / Restart / Logs"
        echo " [6] Backup 3X-UI database"
        echo " [7] Restore 3X-UI database"
        echo " [8] Update 3X-UI"
        echo " [9] Open the x-ui menu"
        echo " [10] Uninstall 3X-UI"
        echo " [0] Back"
        read -rp "Select option: " opt
        case "$opt" in
            1) xui_install ;;
            2) xui_install_version ;;
            3) xui_info ;;
            4) xui_reset_login ;;
            5) xui_service_menu ;;
            6) xui_backup ;;
            7) xui_restore ;;
            8) xui_update ;;
            9) xui_open_cli ;;
            10) xui_uninstall ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
