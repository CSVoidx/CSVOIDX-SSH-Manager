#!/usr/bin/env bash
# Routes chosen SSH users' outgoing traffic through a WireGuard upstream (like a 3X-UI WireGuard outbound).
# Works per Linux user id: "ip rule uidrange N-N lookup 51820", table 51820 = default via the tunnel.
# If the tunnel is down the table falls back to a blackhole, so traffic never leaks out of the real IP.
#
#   wg-route.sh up       start the tunnel and apply the rules
#   wg-route.sh down     remove the rules and stop the tunnel
#   wg-route.sh apply    re-read the user list / mode and rewrite the rules
#   wg-route.sh status   prints: up|down <mode> <user count>

IFACE="${CSVOIDX_WG_IFACE:-csvwg0}"
TABLE=51820
PRIO=10000
WG_CONF="${CSVOIDX_WG_CONF:-/etc/wireguard/$IFACE.conf}"
CFG_DIR="${CSVOIDX_WG_CFG:-/etc/csvoidx/wgout}"
USERS_DIR="${CSVOIDX_WG_USERS:-/var/lib/csvoidx/wgout}"
UID_MIN=1000
UID_MAX=60000

iface_up() { ip link show "$IFACE" >/dev/null 2>&1; }

mode() { local m=users; [[ -s "$CFG_DIR/mode" ]] && IFS= read -r m < "$CFG_DIR/mode"; [[ "$m" == all ]] && echo all || echo users; }

clear_rules() {
    local i
    for i in $(seq 1 2000); do
        ip rule del priority "$PRIO" 2>/dev/null || break
    done
    ip route flush table "$TABLE" 2>/dev/null
    return 0
}

count_users() {
    local n=0 f u
    shopt -s nullglob
    for f in "$USERS_DIR"/*; do
        u=${f##*/}
        id "$u" >/dev/null 2>&1 && n=$((n + 1))
    done
    echo "$n"
}

apply() {
    clear_rules
    # nothing selected: leave routing untouched
    if [[ "$(mode)" == users && "$(count_users)" == 0 ]]; then
        return 0
    fi
    ip route replace blackhole default metric 200 table "$TABLE" || return 1
    if iface_up; then
        ip route replace default dev "$IFACE" metric 100 table "$TABLE" || return 1
    fi
    if [[ "$(mode)" == all ]]; then
        ip rule add priority "$PRIO" uidrange "$UID_MIN-$UID_MAX" lookup "$TABLE" || return 1
    else
        local f u uid
        shopt -s nullglob
        for f in "$USERS_DIR"/*; do
            u=${f##*/}
            uid=$(id -u "$u" 2>/dev/null) || continue
            (( uid >= UID_MIN )) || continue
            ip rule add priority "$PRIO" uidrange "$uid-$uid" lookup "$TABLE" || return 1
        done
    fi
    return 0
}

up() {
    [[ -s "$WG_CONF" ]] || { echo "WireGuard is not configured yet."; return 1; }
    if ! command -v wg-quick >/dev/null 2>&1; then
        echo "Installing wireguard-tools..."
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq wireguard-tools >/dev/null || { echo "Could not install wireguard-tools."; return 1; }
    fi
    if iface_up; then wg-quick down "$IFACE" >/dev/null 2>&1; fi
    wg-quick up "$IFACE" >/dev/null 2>&1 || { echo "wg-quick failed. Check the keys, address and endpoint."; return 1; }
    apply
}

down() {
    clear_rules
    if iface_up; then wg-quick down "$IFACE" >/dev/null 2>&1; fi
    return 0
}

case "${1:-}" in
    up) up ;;
    down) down ;;
    apply) apply ;;
    status)
        if iface_up; then s=up; else s=down; fi
        echo "$s $(mode) $(count_users)"
        ;;
    *) echo "usage: wg-route.sh up|down|apply|status"; exit 64 ;;
esac
