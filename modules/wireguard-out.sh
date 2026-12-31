#!/usr/bin/env bash
# Menu 25: WireGuard outbound. SSH users' traffic leaves through a WireGuard upstream
# (another country / WARP-style), the same idea as an outbound in 3X-UI.

WGO_IFACE="${CSVOIDX_WG_IFACE:-csvwg0}"
WGO_CONF="${CSVOIDX_WG_CONF:-/etc/wireguard/$WGO_IFACE.conf}"
WGO_CFG="${CSVOIDX_WG_CFG:-/etc/csvoidx/wgout}"
WGO_USERS="${CSVOIDX_WG_USERS:-/var/lib/csvoidx/wgout}"
WGO_SCRIPT="${CSVOIDX_WG_SCRIPT:-/opt/csvoidx-manager/wg-route.sh}"
WGO_UNITS="${CSVOIDX_UNIT_DIR:-/etc/systemd/system}"

wgo_key_ok()  { [[ "$1" =~ ^[A-Za-z0-9+/]{43}=$ ]]; }
wgo_addr_ok() { [[ "$1" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/([0-9]|[12][0-9]|3[0-2])$ ]]; }
wgo_ep_ok()   { [[ "$1" =~ ^[A-Za-z0-9.-]+:[0-9]{1,5}$ || "$1" =~ ^\[[0-9a-fA-F:]+\]:[0-9]{1,5}$ ]] && { local p=${1##*:}; (( p >= 1 && p <= 65535 )); }; }

wgo_write_conf() {   # PRIVATE ADDRESS PEERPUB ENDPOINT [PSK] [MTU]
    local priv="$1" addr="$2" pub="$3" ep="$4" psk="${5:-}" mtu="${6:-1280}"
    mkdir -p "$(dirname "$WGO_CONF")" "$WGO_CFG" "$WGO_USERS"
    chmod 700 "$WGO_CFG" "$WGO_USERS"
    ( umask 077
      {
        echo "[Interface]"
        echo "PrivateKey = $priv"
        echo "Address = $addr"
        echo "MTU = $mtu"
        echo "Table = off"
        echo
        echo "[Peer]"
        echo "PublicKey = $pub"
        [[ -n "$psk" ]] && echo "PresharedKey = $psk"
        echo "AllowedIPs = 0.0.0.0/0"
        echo "Endpoint = $ep"
        echo "PersistentKeepalive = 25"
      } > "$WGO_CONF" )
    chmod 600 "$WGO_CONF"
}

wgo_configured() { [[ -s "$WGO_CONF" ]]; }

wgo_state() { bash "$WGO_SCRIPT" status 2>/dev/null; }

wgo_install_unit() {
    cat > "$WGO_UNITS/csvoidx-wgout.service" <<UNIT
[Unit]
Description=CSVOIDX WireGuard outbound for SSH users
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/bash $WGO_SCRIPT up
ExecStop=/bin/bash $WGO_SCRIPT down

[Install]
WantedBy=multi-user.target
UNIT
    systemctl daemon-reload
    systemctl enable csvoidx-wgout.service >/dev/null 2>&1
}

wgo_configure() {
    echo
    echo "Enter the details of your WireGuard upstream (from your WireGuard provider / config)."
    local priv addr pub ep psk mtu
    read -rp "Private key: " priv
    wgo_key_ok "$priv" || { echo "That is not a valid WireGuard key."; return 1; }
    read -rp "Address (e.g. 10.66.66.2/32): " addr
    addr=${addr%%,*}; addr=${addr// /}
    wgo_addr_ok "$addr" || { echo "Address must look like 10.66.66.2/32 (IPv4)."; return 1; }
    read -rp "Peer public key: " pub
    wgo_key_ok "$pub" || { echo "That is not a valid WireGuard key."; return 1; }
    read -rp "Endpoint (host:port): " ep
    wgo_ep_ok "$ep" || { echo "Endpoint must look like host:51820."; return 1; }
    read -rp "Preshared key (Enter to skip): " psk
    [[ -z "$psk" ]] || wgo_key_ok "$psk" || { echo "That is not a valid WireGuard key."; return 1; }
    read -rp "MTU [1280]: " mtu
    mtu=${mtu:-1280}
    [[ "$mtu" =~ ^[0-9]{3,4}$ ]] || { echo "Invalid MTU."; return 1; }
    wgo_write_conf "$priv" "$addr" "$pub" "$ep" "$psk" "$mtu"
    echo "Saved."
}

# Paste a normal WireGuard config; only the needed fields are taken, nothing else is run.
wgo_import() {
    echo
    echo "Paste the WireGuard config, then type END on a new line:"
    local line sect="" priv="" addr="" pub="" ep="" psk="" mtu="" k v
    while IFS= read -r line; do
        line=${line%$'\r'}
        [[ "$line" == END ]] && break
        line=${line#"${line%%[![:space:]]*}"}
        case "$line" in
            "[Interface]"*) sect=i; continue ;;
            "[Peer]"*) sect=p; continue ;;
        esac
        [[ "$line" == *=* ]] || continue
        k=${line%%=*}; v=${line#*=}
        k=${k//[[:space:]]/}; v=${v#"${v%%[![:space:]]*}"}; v=${v%"${v##*[![:space:]]}"}
        case "$sect:$k" in
            i:PrivateKey) priv=$v ;;
            i:Address)
                local a
                for a in ${v//,/ }; do wgo_addr_ok "$a" && { addr=$a; break; }; done ;;
            i:MTU) mtu=$v ;;
            p:PublicKey) pub=$v ;;
            p:PresharedKey) psk=$v ;;
            p:Endpoint) ep=$v ;;
        esac
    done
    wgo_key_ok "$priv" || { echo "Config has no valid PrivateKey."; return 1; }
    wgo_addr_ok "$addr" || { echo "Config has no IPv4 Address."; return 1; }
    wgo_key_ok "$pub" || { echo "Config has no valid peer PublicKey."; return 1; }
    wgo_ep_ok "$ep" || { echo "Config has no valid Endpoint."; return 1; }
    [[ -z "$psk" ]] || wgo_key_ok "$psk" || { echo "Invalid PresharedKey."; return 1; }
    [[ "$mtu" =~ ^[0-9]{3,4}$ ]] || mtu=1280
    wgo_write_conf "$priv" "$addr" "$pub" "$ep" "$psk" "$mtu"
    echo "Imported. (DNS, routing and script lines in the config were ignored on purpose.)"
}

wgo_start() {
    wgo_configured || { echo "Configure the upstream first (option 1 or 2)."; return 1; }
    wgo_install_unit
    bash "$WGO_SCRIPT" up || return 1
    echo "Tunnel is up."
}

wgo_stop() {
    systemctl disable csvoidx-wgout.service >/dev/null 2>&1
    bash "$WGO_SCRIPT" down
    echo "Tunnel stopped. Users go out through the normal server IP again."
}

wgo_mode_set() {
    mkdir -p "$WGO_CFG"; chmod 700 "$WGO_CFG"
    printf '%s\n' "$1" > "$WGO_CFG/mode"
    bash "$WGO_SCRIPT" apply
}

wgo_user_add() {
    local u="$1"
    [[ "$u" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || { echo "Invalid user name."; return 1; }
    id "$u" >/dev/null 2>&1 || { echo "User $u does not exist."; return 1; }
    (( $(id -u "$u") >= 1000 )) || { echo "Only normal users can be routed."; return 1; }
    mkdir -p "$WGO_USERS"; chmod 700 "$WGO_USERS"
    : > "$WGO_USERS/$u"
    [[ "${WGO_NOAPPLY:-0}" == 1 ]] || bash "$WGO_SCRIPT" apply
}

wgo_user_remove() {
    local u="$1"
    [[ "$u" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || { echo "Invalid user name."; return 1; }
    [[ -e "$WGO_USERS/$u" ]] || { echo "$u is not routed through WireGuard."; return 1; }
    rm -f -- "${WGO_USERS:?}/$u"
    bash "$WGO_SCRIPT" apply
}

# Question used by Create / Trial / Bulk. Sets WGO_WANT=yes|no. Silent when WireGuard is not set up.
wgo_ask_new() {   # $1 = "this user" / "all of them"
    WGO_WANT=no
    wgo_configured || return 0
    local m=users
    [[ -s "$WGO_CFG/mode" ]] && IFS= read -r m < "$WGO_CFG/mode"
    if [[ "$m" == all ]]; then
        echo "WireGuard: ALL users are routed already."
        return 0
    fi
    read -rp "Route ${1:-this user} through WireGuard? (yes/no) [no]: " WGO_WANT
    WGO_WANT=${WGO_WANT:-no}
    [[ "$WGO_WANT" == yes ]] || WGO_WANT=no
}

wgo_list() {
    local f n=0
    shopt -s nullglob
    for f in "$WGO_USERS"/*; do
        printf '  %s\n' "${f##*/}"; n=$((n + 1))
    done
    (( n )) || echo "  (none)"
}

# Compare the server's public IP with the IP seen from inside the tunnel.
wgo_test() {
    local s state mode cnt direct via u
    s=$(wgo_state); read -r state mode cnt <<<"$s"
    [[ "$state" == up ]] || { echo "Tunnel is not running."; return 1; }
    direct=$(curl -s -m 10 https://api.ipify.org 2>/dev/null)
    echo "Server IP (direct):      ${direct:-unknown}"
    if [[ "$mode" == all ]]; then
        u=$(awk -F: '$3 >= 1000 && $3 < 60000 {print $1; exit}' /etc/passwd)
    else
        u=$(ls "$WGO_USERS" 2>/dev/null | head -n1)
    fi
    [[ -n "$u" ]] || { echo "No user to test with. Add a user first."; return 1; }
    via=$(runuser -u "$u" -- curl -s -m 15 https://api.ipify.org 2>/dev/null)
    echo "IP seen by user '$u':   ${via:-no answer}"
    if [[ -z "$via" ]]; then
        echo "No answer through the tunnel: check the keys / endpoint, or the upstream is down."
    elif [[ "$via" != "$direct" ]]; then
        echo "OK - traffic leaves through the WireGuard upstream."
    else
        echo "Same IP as the server - routing is not active for this user."
    fi
}

wgo_menu() {
    while true; do
        echo
        echo "===== WireGuard Outbound ====="
        local s state mode cnt ep="-"
        s=$(wgo_state); read -r state mode cnt <<<"$s"
        wgo_configured && ep=$(awk -F' = ' '$1 == "Endpoint" {print $2}' "$WGO_CONF")
        echo "Upstream:  $ep"
        echo "Tunnel:    ${state:-down}"
        if [[ "$mode" == all ]]; then echo "Routing:   ALL users"; else echo "Routing:   selected users (${cnt:-0})"; fi
        echo
        echo " [1] Enter upstream details"
        echo " [2] Paste a WireGuard config"
        echo " [3] Start / restart tunnel"
        echo " [4] Stop tunnel"
        echo " [5] Add a user to WireGuard"
        echo " [6] Remove a user from WireGuard"
        echo " [7] Route ALL users / only selected users"
        echo " [8] List routed users"
        echo " [9] Test connection"
        echo " [10] Delete upstream config"
        echo " [0] Back"
        local c u
        read -rp "Select: " c
        case "$c" in
            1) wgo_configure ;;
            2) wgo_import ;;
            3) wgo_start ;;
            4) wgo_stop ;;
            5) read -rp "Username: " u; wgo_user_add "$u" && echo "$u now uses WireGuard." ;;
            6) read -rp "Username: " u; wgo_user_remove "$u" && echo "$u uses the normal IP again." ;;
            7)
                if [[ "$mode" == all ]]; then wgo_mode_set users && echo "Only selected users are routed."
                else wgo_mode_set all && echo "All users are routed through WireGuard."; fi ;;
            8) wgo_list ;;
            9) wgo_test ;;
            10)
                read -rp "Delete the upstream and stop routing? (yes/no): " u
                if [[ "$u" == yes ]]; then
                    wgo_stop; systemctl disable csvoidx-wgout.service >/dev/null 2>&1
                    rm -f -- "$WGO_CONF" "$WGO_UNITS/csvoidx-wgout.service"
                    systemctl daemon-reload
                    echo "Deleted."
                fi ;;
            0) return ;;
        esac
    done
}
