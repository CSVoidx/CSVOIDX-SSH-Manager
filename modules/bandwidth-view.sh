#!/usr/bin/env bash

bw_human() {
    LC_ALL=C awk -v b="$1" 'BEGIN {
        if (b >= 1073741824) printf "%.2f GB", b / 1073741824
        else if (b >= 1048576) printf "%.1f MB", b / 1048576
        else printf "%d KB", b / 1024
    }'
}

bw_left() {
    LC_ALL=C awk -v u="$1" -v g="$2" 'BEGIN {
        left = g * 1073741824 - u
        if (left < 0) left = 0
        if (left >= 1073741824) printf "%.2f GB", left / 1073741824
        else if (left >= 1048576) printf "%.1f MB", left / 1048576
        else printf "%d KB", left / 1024
    }'
}

view_user_bandwidth() {
    local dir="/var/lib/csvoidx/bandwidth"
    local online_file="$dir/.online"
    local file username limit used left online status total=0 found=0
    local fresh=0 now mtime

    echo
    printf '\033[1;36m'
    echo "======================================================================"
    echo "                      CSVOIDX USER BANDWIDTH"
    echo "======================================================================"
    printf '\033[0m'

    if systemctl is-active --quiet csvoidx-accounting 2>/dev/null && [[ -f "$online_file" ]]; then
        now=$(date +%s)
        mtime=$(stat -c %Y "$online_file" 2>/dev/null || echo 0)
        (( now - mtime <= 30 )) && fresh=1
    fi

    printf "%-16s %-10s %-11s %-11s %-7s %-10s\n" \
        "USERNAME" "LIMIT" "USED" "LEFT" "ONLINE" "STATUS"
    echo "----------------------------------------------------------------------"

    for file in "$dir"/*.limit; do
        [[ -f "$file" ]] || continue

        username=$(basename "$file" .limit)
        [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || continue
        id "$username" &>/dev/null || continue
        (( $(id -u "$username") >= 1000 )) || continue

        limit=$(cat "$file")
        [[ "$limit" =~ ^[0-9]+$ ]] || limit=0

        used=$(cat "$dir/$username.used" 2>/dev/null)
        [[ "$used" =~ ^[0-9]+$ ]] || used=0

        if [[ "$limit" == "0" ]]; then
            left="-"
            limit="UNLIMITED"
        else
            left=$(bw_left "$used" "$limit")
            limit="${limit} GB"
        fi

        if (( fresh )); then
            online=$(awk -v u="$username" '$1 == u {print $2}' "$online_file")
            online=${online:-0}
            total=$((total + online))
            source /opt/csvoidx-manager/modules/bandwidth-lib.sh
            dev=$(bw_device_limit "$username")
            (( dev > 0 )) && online="$online/$dev"
        else
            online="?"
        fi

        if [[ -f "$dir/$username.disabled" ]]; then
            status="LIMIT HIT"
        elif passwd -S "$username" 2>/dev/null | awk '{print $2}' | grep -qx L; then
            status="LOCKED"
        else
            status="ACTIVE"
        fi

        printf "%-16s %-10s %-11s %-11s %-7s %-10s\n" \
            "$username" "$limit" "$(bw_human "$used")" "$left" "$online" "$status"
        found=1
    done

    if (( ! found )); then
        echo "No bandwidth records found."
        return
    fi

    echo "----------------------------------------------------------------------"
    if (( fresh )); then
        echo "Total online connections: $total"
    else
        printf '\033[1;31m'
        echo "Accounting service is NOT running, usage is not being counted."
        echo "Start it with: systemctl restart csvoidx-accounting"
        echo "Last log lines:"
        journalctl -u csvoidx-accounting -n 4 --no-pager 2>/dev/null | sed 's/^/  /'
        echo "If it was never installed, run the install command again."
        printf '\033[0m'
    fi
    echo "Used = upload + download through SSH (1 GB = 1024 MB)."
    echo "ONLINE shows connected devices / device limit (no slash = no limit)."

    source /opt/csvoidx-manager/modules/bandwidth-lib.sh
    echo
    printf '\033[1;36m'
    echo "USAGE LINKS (give each user their own link)"
    printf '\033[0m'
    for file in "$dir"/*.limit; do
        [[ -f "$file" ]] || continue
        username=$(basename "$file" .limit)
        [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || continue
        id "$username" &>/dev/null || continue
        (( $(id -u "$username") >= 1000 )) || continue
        printf "%-16s %s\n" "$username" "$(bw_usage_url "$username")"
    done
    if ! systemctl is-active --quiet csvoidx-usage 2>/dev/null; then
        printf '\033[1;31m'
        echo "Usage page service is NOT running: systemctl restart csvoidx-usage"
        printf '\033[0m'
    fi
}
