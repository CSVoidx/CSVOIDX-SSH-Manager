#!/usr/bin/env bash

csvoidx_cleanup_expired() {
    local dir="/var/lib/csvoidx/bandwidth"
    local users=()
    local file username expiry expiry_epoch
    local choice confirm selected
    local today_epoch

    today_epoch=$(date -u +%s)

    echo
    printf '\033[1;36m'
    echo "━━━━━━━━ CSVOIDX EXPIRED USER CLEANUP ━━━━━━━━"
    printf '\033[0m\n'

    printf "%-5s %-20s %-15s\n" "NO." "USERNAME" "EXPIRY"
    echo "────────────────────────────────────────────"

    for file in "$dir"/*.limit; do
        [[ -f "$file" ]] || continue

        username=$(basename "$file" .limit)

        [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || continue
        id "$username" &>/dev/null || continue
        (( $(id -u "$username") >= 1000 )) || continue

        expiry=$(chage -l "$username" 2>/dev/null |
            awk -F': ' '/^Account expires/ {print $2}')

        [[ -z "$expiry" || "$expiry" == "never" ]] && continue

        expiry_epoch=$(date -d "$expiry" +%s 2>/dev/null) || continue

        if (( expiry_epoch < today_epoch )); then
            users+=("$username")
            printf "[%-3s] %-20s %-15s\n" \
                "${#users[@]}" "$username" "$expiry"
        fi
    done

    if (( ${#users[@]} == 0 )); then
        echo
        echo "No expired SSH users found."
        return 0
    fi

    echo
    echo "[A] Delete ALL expired users"
    echo "[0] Cancel"
    echo
    read -rp "Select option: " choice

    case "$choice" in
        A|a)
            echo
            echo "WARNING: This will delete ${#users[@]} expired SSH accounts."
            read -rp "Type DELETE ALL to confirm: " confirm

            [[ "$confirm" == "DELETE ALL" ]] || {
                echo "Cancelled."
                return 0
            }

            for selected in "${users[@]}"; do
                if userdel "$selected"; then
                    rm -f -- "${dir:?}/${selected:?}.limit" "${dir:?}/${selected:?}.used" "${dir:?}/${selected:?}.disabled"
                    declare -F bw_remove_user >/dev/null && bw_remove_user "$selected"
                    declare -F torrent_clear >/dev/null && torrent_clear "$selected" >/dev/null 2>&1
                    rm -f -- "/var/lib/csvoidx/wgout/${selected:?}" 2>/dev/null
                    sed -i "/^${selected}$/d" /var/lib/csvoidx-manager/users.txt
                    printf '\033[1;32mDELETED: %s\033[0m\n' "$selected"
                else
                    echo "FAILED: $selected"
                fi
            done
            ;;
        0)
            echo "Cancelled."
            ;;
        *)
            echo "Invalid option."
            ;;
    esac
}
