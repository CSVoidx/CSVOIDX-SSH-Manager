#!/usr/bin/env bash
# Menu 15: free domain from deSEC (yourname.dedyn.io) pointed at this VPS.

DESEC_CONF="${CSVOIDX_DESEC_CONF:-/etc/csvoidx/desec.conf}"
DESEC_PY="${CSVOIDX_DESEC_PY:-/opt/csvoidx-manager/desec.py}"
DESEC_UNITS="${CSVOIDX_UNIT_DIR:-/etc/systemd/system}"
DESEC_STATE="${CSVOIDX_DESEC_STATE:-/var/lib/csvoidx/desec.ip}"
CSVOIDX_DOMAIN_FILE="${CSVOIDX_DOMAIN_FILE:-/etc/csvoidx/domain.conf}"
CSVOIDX_NGINX_CONF="${CSVOIDX_NGINX_CONF:-/etc/nginx/conf.d/csvoidx-2052.conf}"
CSVOIDX_NGINX_TEMPLATE="${CSVOIDX_NGINX_TEMPLATE:-/opt/csvoidx-manager/installer/nginx-template.conf}"

desec_get() {
    grep -m1 "^$1=" "$DESEC_CONF" 2>/dev/null | cut -d= -f2-
}

desec_configured() {
    [[ -n "$(desec_get TOKEN)" && -n "$(desec_get DOMAIN)" ]]
}

# desec_py TOKEN args...
desec_py() {
    local token="$1"; shift
    CSVOIDX_DESEC_TOKEN="$token" python3 -I "$DESEC_PY" "$@"
}

desec_save() {   # desec_save TOKEN DOMAIN
    mkdir -p "$(dirname "$DESEC_CONF")"
    ( umask 077; printf 'TOKEN=%s\nDOMAIN=%s\n' "$1" "$2" > "$DESEC_CONF" )
    chmod 600 "$DESEC_CONF"
}

desec_resolves_to() {
    getent ahostsv4 "$1" 2>/dev/null | awk '{print $1; exit}'
}

desec_timer_on() {
    systemctl is-enabled --quiet csvoidx-desec.timer 2>/dev/null
}

desec_status() {
    local d ip cur
    echo
    echo "========== DESEC FREE DOMAIN =========="
    if ! desec_configured; then
        echo "Status      : not set up yet"
        return
    fi
    d=$(desec_get DOMAIN)
    ip=$(desec_resolves_to "$d")
    cur=$(desec_py "$(desec_get TOKEN)" myip 2>/dev/null)
    echo "Domain      : $d"
    echo "Resolves to : ${ip:-not resolving yet (can take a few minutes)}"
    echo "This VPS IP : ${cur:-unknown}"
    if [[ -n "$ip" && -n "$cur" && "$ip" != "$cur" ]]; then
        echo "WARNING     : the domain points to a different IP. Use option 2."
    fi
    if [[ -s "$CSVOIDX_DOMAIN_FILE" && "$(tr -d '\r\n' < "$CSVOIDX_DOMAIN_FILE")" == "$d" ]]; then
        echo "CSVOIDX uses: this domain"
    else
        echo "CSVOIDX uses: $(tr -d '\r\n' < "$CSVOIDX_DOMAIN_FILE" 2>/dev/null) (option 4 switches it)"
    fi
    if desec_timer_on; then echo "Auto update : ON (every 10 minutes)"; else echo "Auto update : off"; fi
}

desec_setup() {
    local token name ip res ans

    echo
    echo "1) Open https://desec.io/signup and create a free account (confirm the email)."
    echo "2) Log in -> 'Token Management' -> create a token and copy it."
    echo
    read -rsp "deSEC token (hidden): " token; echo
    token=$(tr -d '[:space:]' <<< "$token")
    [[ -n "$token" ]] || { echo "No token."; return 1; }
    if ! desec_py "$token" test; then
        return 1
    fi

    read -rp "Choose your free name (only the first part, e.g. csmaster): " name
    name=$(tr 'A-Z' 'a-z' <<< "$name" | sed 's/\.dedyn\.io$//')
    [[ "$name" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]] || { echo "Invalid name (letters, numbers and - only)."; return 1; }
    name="$name.dedyn.io"

    res=$(desec_py "$token" ensure "$name") || return 1
    echo "Domain $name: $res"

    ip=$(desec_py "$token" myip) || return 1
    read -rp "Point $name to this VPS ($ip)? (yes/no): " ans
    [[ "$ans" == "yes" ]] || { echo "Cancelled."; return 0; }
    desec_py "$token" setip "$name" "$ip" || return 1

    desec_save "$token" "$name"
    mkdir -p "$(dirname "$DESEC_STATE")"
    printf '%s\n' "$ip" > "$DESEC_STATE"
    echo "Saved. DNS can take a few minutes to start working."

    read -rp "Use $name as the CSVOIDX domain now? (yes/no): " ans
    [[ "$ans" == "yes" ]] && desec_apply_domain
}

desec_update_ip() {
    local ip
    desec_configured || { echo "Set up deSEC first (option 1)."; return 1; }
    ip=$(desec_py "$(desec_get TOKEN)" myip) || return 1
    desec_py "$(desec_get TOKEN)" setip "$(desec_get DOMAIN)" "$ip" || return 1
    mkdir -p "$(dirname "$DESEC_STATE")"
    printf '%s\n' "$ip" > "$DESEC_STATE"
}

desec_toggle_timer() {
    desec_configured || { echo "Set up deSEC first (option 1)."; return 1; }
    if desec_timer_on; then
        systemctl disable --now csvoidx-desec.timer >/dev/null 2>&1
        echo "Auto update OFF."
        return 0
    fi
    cat > "$DESEC_UNITS/csvoidx-desec.service" <<UNIT
[Unit]
Description=CSVOIDX update deSEC domain when the server IP changes

[Service]
Type=oneshot
ExecStart=/usr/bin/python3 -I $DESEC_PY auto
UNIT
    cat > "$DESEC_UNITS/csvoidx-desec.timer" <<UNIT
[Unit]
Description=CSVOIDX deSEC IP check (every 10 minutes)

[Timer]
OnBootSec=2min
OnUnitActiveSec=10min

[Install]
WantedBy=timers.target
UNIT
    systemctl daemon-reload
    systemctl enable --now csvoidx-desec.timer >/dev/null 2>&1
    echo "Auto update ON: the domain follows this VPS if its IP ever changes."
}

desec_apply_domain() {
    local d old tmp
    desec_configured || { echo "Set up deSEC first (option 1)."; return 1; }
    d=$(desec_get DOMAIN)
    old=$(tr -d '\r\n' < "$CSVOIDX_DOMAIN_FILE" 2>/dev/null)

    mkdir -p "$(dirname "$CSVOIDX_DOMAIN_FILE")"
    printf '%s\n' "$d" > "$CSVOIDX_DOMAIN_FILE"
    chmod 644 "$CSVOIDX_DOMAIN_FILE"

    # Nginx (port 2052) only when that config is still managed by CSVOIDX
    if [[ -f "$CSVOIDX_NGINX_CONF" && ! -f /etc/csvoidx/proxy/2052 && -f "$CSVOIDX_NGINX_TEMPLATE" ]]; then
        tmp=$(mktemp)
        cp "$CSVOIDX_NGINX_CONF" "$tmp"
        sed "s/DOMAIN/$d/g" "$CSVOIDX_NGINX_TEMPLATE" > "$CSVOIDX_NGINX_CONF"
        if command -v nginx >/dev/null 2>&1 && ! nginx -t >/dev/null 2>&1; then
            cp "$tmp" "$CSVOIDX_NGINX_CONF"
            printf '%s\n' "$old" > "$CSVOIDX_DOMAIN_FILE"
            rm -f -- "${tmp:?}"
            echo "Nginx test failed. Old domain restored, nothing changed."
            return 1
        fi
        rm -f -- "${tmp:?}"
        systemctl reload nginx >/dev/null 2>&1
    fi
    echo "CSVOIDX domain is now: $d"
    echo "Usage links and client details use it from now on."
    echo "Users must switch the host/payload in their apps to the new domain."
}

desec_remove() {
    local ans
    read -rp "Remove the saved deSEC token and stop auto update? (yes/no): " ans
    [[ "$ans" == "yes" ]] || { echo "Cancelled."; return 0; }
    systemctl disable --now csvoidx-desec.timer >/dev/null 2>&1
    rm -f -- "${DESEC_UNITS:?}/csvoidx-desec.timer" "${DESEC_UNITS:?}/csvoidx-desec.service" "${DESEC_CONF:?}"
    systemctl daemon-reload
    echo "Removed. The domain itself stays in your deSEC account."
}

desec_menu() {
    local opt
    while true; do
        desec_status
        echo
        echo " [1] Set up free domain (token + name + point to this VPS)"
        echo " [2] Update domain IP now (use this after moving to a new VPS)"
        echo " [3] Auto IP update every 10 minutes (on/off)"
        echo " [4] Use this domain as the CSVOIDX domain"
        echo " [5] Remove deSEC settings"
        echo " [0] Back"
        read -rp "Select option: " opt
        case "$opt" in
            1) desec_setup ;;
            2) desec_update_ip ;;
            3) desec_toggle_timer ;;
            4) desec_apply_domain ;;
            5) desec_remove ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
