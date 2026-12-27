#!/usr/bin/env bash

lock_ssh_user() {
    local dir="/var/lib/csvoidx/bandwidth"
    local users=()
    local file username choice confirm status

    echo
    printf '\033[1;36m'
    echo "━━━━━━━━ CSVOIDX LOCK SSH USER ━━━━━━━━"
    printf '\033[0m'

    printf "%-6s %-20s %-12s\n" "NO." "USERNAME" "STATUS"
    echo "────────────────────────────────────────"

    for file in "$dir"/*.limit; do
        [[ -f "$file" ]] || continue

        username=$(basename "$file" .limit)

        id "$username" &>/dev/null || continue

        if (( $(id -u "$username") < 1000 )); then
            continue
        fi

        users+=("$username")

        if passwd -S "$username" | awk '{print $2}' | grep -qx L; then
            status="LOCKED"
        else
            status="UNLOCKED"
        fi

        printf "[%-3s] %-20s %-12s\n" \
            "${#users[@]}" "$username" "$status"
    done

    if (( ${#users[@]} == 0 )); then
        echo "No managed SSH users found."
        return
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

    read -rp "Lock $username? (yes/no): " confirm

    if [[ "$confirm" != "yes" ]]; then
        echo "Cancelled."
        return
    fi

    if passwd -l "$username"; then
        printf '\033[1;32m'
        echo "SUCCESS: $username password locked!"
        printf '\033[0m'
    else
        echo "Failed to lock user."
    fi
}
