#!/usr/bin/env bash

source /opt/csvoidx-manager/modules/bandwidth-lib.sh

unlock_ssh_user() {
    local dir="/var/lib/csvoidx/bandwidth"
    local users=()
    local file username choice confirm status

    echo
    printf '\033[1;36m'
    echo "━━━━━━━━ CSVOIDX UNLOCK SSH USER ━━━━━━━━"
    printf '\033[0m'

    printf "%-6s %-20s %-12s\n" "NO." "USERNAME" "STATUS"
    echo "────────────────────────────────────────"

    for file in "$dir"/*.limit; do
        [[ -f "$file" ]] || continue

        username=$(basename "$file" .limit)

        [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || continue
        id "$username" &>/dev/null || continue

        if (( $(id -u "$username") < 1000 )); then
            continue
        fi

        users+=("$username")

        status=$(passwd -S "$username" 2>/dev/null | awk '{print $2}')

        if [[ "$status" == "L" ]]; then
            status="LOCKED"
        elif [[ "$status" == "P" ]]; then
            status="UNLOCKED"
        else
            status="NO PASSWORD"
        fi

        printf "[%-3s] %-20s %-12s\n" \
            "${#users[@]}" "$username" "$status"
    done

    if (( ${#users[@]} == 0 )); then
        echo "No managed SSH users found."
        return 0
    fi

    echo
    echo "[0] Back"
    read -rp "Select User Number: " choice

    [[ "$choice" == "0" ]] && return 0

    if ! [[ "$choice" =~ ^[1-9][0-9]*$ ]] ||
       (( choice > ${#users[@]} )); then
        echo "Invalid selection."
        return 1
    fi

    username="${users[$((choice-1))]}"

    if bw_is_disabled "$username"; then
        echo "$username was disabled because the bandwidth limit was reached."
        read -rp "Reset used bandwidth to 0 and unlock? (yes/no): " confirm

        if [[ "$confirm" == "yes" ]]; then
            bw_reset_used "$username"
            bw_enable_user "$username"
            echo "SUCCESS: $username unlocked and bandwidth reset."
        else
            echo "Cancelled. Raise the limit from Edit User (6) > Bandwidth to re-enable."
        fi
        return 0
    fi

    status=$(passwd -S "$username" 2>/dev/null | awk '{print $2}')

    if [[ "$status" == "P" ]]; then
        echo "User is already unlocked."
        return 0
    fi

    if [[ "$status" != "L" ]]; then
        echo "Cannot unlock: password is not configured."
        return 1
    fi

    read -rp "Unlock $username? (yes/no): " confirm

    if [[ "$confirm" != "yes" ]]; then
        echo "Cancelled."
        return 0
    fi

    if passwd -u "$username"; then
        printf '\033[1;32m'
        echo "SUCCESS: $username password unlocked!"
        printf '\033[0m'
    else
        echo "Failed to unlock user."
        return 1
    fi
}
