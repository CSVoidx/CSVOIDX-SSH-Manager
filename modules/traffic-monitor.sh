#!/usr/bin/env bash
# Menu 13: traffic monitor (read only - nothing is changed here).

TM_BW="${CSVOIDX_BW_DIR:-/var/lib/csvoidx/bandwidth}"
TM_NETDEV="${CSVOIDX_NETDEV:-/proc/net/dev}"

tm_human() {   # bytes -> 1.2 GB
    LC_ALL=C awk -v b="${1:-0}" 'BEGIN {
        split("B KB MB GB TB", u, " "); i = 1
        while (b >= 1024 && i < 5) { b /= 1024; i++ }
        printf (i == 1 ? "%d %s" : "%.2f %s"), b, u[i]
    }'
}

tm_rate() {    # bytes per second -> 1.2 MB/s
    printf '%s/s' "$(tm_human "$1")"
}

tm_iface() {
    local i
    i=$(ip -o route show default 2>/dev/null | awk '{for (k = 1; k < NF; k++) if ($k == "dev") {print $(k+1); exit}}')
    [[ -n "$i" ]] || i=$(awk -F'[: ]+' 'NR > 2 && $2 != "lo" {print $2; exit}' "$TM_NETDEV")
    printf '%s\n' "$i"
}

# tm_counters IFACE -> "rx_bytes tx_bytes"
tm_counters() {
    awk -v ifc="$1" '{
        sub(/^[ \t]+/, "")
        split($0, a, ":")
        if (a[1] == ifc) { split(a[2], f, " "); print f[1], f[9]; exit }
    }' "$TM_NETDEV"
}

tm_online_total() {
    awk '{s += $2} END {print s + 0}' "$TM_BW/.online" 2>/dev/null
}

tm_online_users() {
    awk 'NF == 2 && $2 > 0' "$TM_BW/.online" 2>/dev/null | wc -l
}

tm_ssh_conns() {
    ss -Htn state established 2>/dev/null | awk '$0 ~ /:(22|2052)[ \t]/ {n++} END {print n + 0}'
}

tm_live() {
    local ifc rx0 tx0 rx1 tx1 key rc
    ifc=$(tm_iface)
    [[ -n "$ifc" ]] || { echo "No network interface found."; return 1; }

    read -r rx0 tx0 <<< "$(tm_counters "$ifc")"
    [[ -n "$rx0" ]] || { echo "Cannot read counters of $ifc."; return 1; }

    clear
    echo "===== LIVE TRAFFIC ($ifc) - press q to stop ====="
    echo
    while true; do
        key=""
        read -r -t 1 -n 1 key
        rc=$?
        if [[ "$key" == "q" || "$key" == "Q" ]]; then
            break
        fi
        # rc 1..128 = input closed (not a timeout): stop instead of spinning
        if (( rc > 0 && rc <= 128 )); then
            break
        fi
        read -r rx1 tx1 <<< "$(tm_counters "$ifc")"
        [[ -n "$rx1" ]] || break
        printf '\033[3;1H\033[J'
        printf ' Download : %-14s   Upload : %-14s\n' "$(tm_rate $((rx1 - rx0)))" "$(tm_rate $((tx1 - tx0)))"
        printf ' Received : %-14s   Sent   : %-14s   (since boot)\n' "$(tm_human "$rx1")" "$(tm_human "$tx1")"
        printf ' Online users: %-6s  devices: %-6s\n' "$(tm_online_users)" "$(tm_online_total)"
        rx0=$rx1
        tx0=$tx1
    done
    echo
}

tm_top_users() {
    local f user used limit pct state n=0 now_day exp
    echo
    echo "========== TOP USERS BY USAGE =========="
    printf "%-4s %-18s %-12s %-10s %-8s\n" "NO." "USERNAME" "USED" "LIMIT" "STATUS"
    echo "-----------------------------------------------------------"

    for f in "$TM_BW"/*.used; do
        [[ -f "$f" ]] || continue
        user=${f##*/}; user=${user%.used}
        used=$(cat "$f" 2>/dev/null)
        [[ "$used" =~ ^[0-9]+$ ]] || used=0
        printf '%s %s\n' "$used" "$user"
    done | sort -rn | head -n 20 | while read -r used user; do
        n=$((n + 1))
        limit=$(cat "$TM_BW/$user.limit" 2>/dev/null)
        [[ "$limit" =~ ^[0-9]+$ ]] || limit=0
        if [[ -f "$TM_BW/$user.disabled" ]]; then
            state="LIMIT"
        elif passwd -S "$user" 2>/dev/null | awk '{print $2}' | grep -qx L; then
            state="LOCKED"
        elif ! id "$user" &>/dev/null; then
            state="GONE"
        else
            state="ACTIVE"
        fi
        if (( limit == 0 )); then
            printf "%-4s %-18s %-12s %-10s %-8s\n" "$n" "$user" "$(tm_human "$used")" "unlimited" "$state"
        else
            pct=$(LC_ALL=C awk -v u="$used" -v g="$limit" 'BEGIN {printf "%d", u * 100 / (g * 1073741824)}')
            printf "%-4s %-18s %-12s %-10s %-8s\n" "$n" "$user" "$(tm_human "$used")" "${limit} GB (${pct}%)" "$state"
        fi
    done
    if ! ls "$TM_BW"/*.used >/dev/null 2>&1; then
        echo "No usage data yet."
    fi
}

tm_online_now() {
    local f="$TM_BW/.online" age user cnt dev n=0
    echo
    echo "========== USERS ONLINE NOW =========="
    if [[ ! -f "$f" ]]; then
        echo "No data. Is the accounting service running?  systemctl status csvoidx-accounting"
        return 1
    fi
    age=$(( $(date +%s) - $(stat -c %Y "$f") ))
    if (( age > 60 )); then
        echo "WARNING: data is ${age}s old. Check: systemctl status csvoidx-accounting"
    fi
    printf "%-18s %-12s %-10s\n" "USERNAME" "CONNECTIONS" "DEVICE LIMIT"
    echo "---------------------------------------------"
    while read -r user cnt; do
        [[ -n "$user" && "$cnt" =~ ^[0-9]+$ ]] && (( cnt > 0 )) || continue
        dev=$(cat "$TM_BW/$user.devices" 2>/dev/null)
        [[ "$dev" =~ ^[0-9]+$ ]] || dev=0
        (( dev == 0 )) && dev="unlimited"
        printf "%-18s %-12s %-10s\n" "$user" "$cnt" "$dev"
        n=$((n + 1))
    done < "$f"
    (( n )) || echo "Nobody is connected right now."
}

tm_totals() {
    local ifc rx tx
    ifc=$(tm_iface)
    read -r rx tx <<< "$(tm_counters "$ifc")"
    echo
    echo "========== SERVER TRAFFIC =========="
    echo "Interface      : ${ifc:-unknown}"
    echo "Received       : $(tm_human "${rx:-0}")   (since last boot)"
    echo "Sent           : $(tm_human "${tx:-0}")   (since last boot)"
    echo "Uptime         : $(uptime -p 2>/dev/null)"
    echo "Open SSH/WS conns: $(tm_ssh_conns)"
    echo "Users with a limit: $(ls "$TM_BW"/*.limit 2>/dev/null | wc -l)"
    echo "Total used by all users: $(tm_human "$(cat "$TM_BW"/*.used 2>/dev/null | awk '{s += $1} END {print s + 0}')")"
    if command -v vnstat >/dev/null 2>&1; then
        echo
        vnstat -i "$ifc" 2>/dev/null | head -n 20
    else
        echo
        echo "Tip: apt install vnstat  gives daily/monthly history here."
    fi
}

traffic_monitor() {
    local opt
    while true; do
        echo
        echo "========== TRAFFIC MONITOR =========="
        echo " [1] Live speed (download / upload)"
        echo " [2] Top users by usage"
        echo " [3] Users online now"
        echo " [4] Server totals"
        echo " [0] Back"
        read -rp "Select option: " opt
        case "$opt" in
            1) tm_live ;;
            2) tm_top_users ;;
            3) tm_online_now ;;
            4) tm_totals ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
