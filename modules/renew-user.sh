#!/usr/bin/env bash

source /opt/csvoidx-manager/modules/registry.sh
source /opt/csvoidx-manager/modules/bandwidth-lib.sh

renew_ssh_user() {
    local username days expiry confirm reset

    echo "===== CSVOIDX SSH USER RENEWAL ====="
    read -rp "Enter username: " username

    if [[ ! "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; then
        echo "Invalid username."
        return 1
    fi

    if ! id "$username" &>/dev/null; then
        echo "User does not exist."
        return 1
    fi

    if [[ "$username" == "root" || "$username" == "csvoidx" ]]; then
        echo "Protected system account."
        return 1
    fi

    if ! is_managed_user "$username"; then
        echo "Access denied: Not a CSVOIDX managed user."
        return 1
    fi

    read -rp "New validity (days 1-365): " days

    if [[ ! "$days" =~ ^[0-9]{1,3}$ ]]; then
        echo "Invalid validity period."
        return 1
    fi

    days=$((10#$days))

    if (( days < 1 || days > 365 )); then
        echo "Validity must be between 1 and 365 days."
        return 1
    fi

    expiry=$(date -u -d "+${days} days" +%Y-%m-%d) || return 1

    echo "Username: $username"
    echo "New expiry: $expiry (UTC)"

    read -rp "Confirm renewal? (yes/no): " confirm
    [[ "$confirm" == "yes" ]] || return 0

    if chage -E "$expiry" "$username"; then
        echo "SSH account renewed successfully."

        read -rp "Reset used bandwidth to 0? (yes/no): " reset
        if [[ "$reset" == "yes" ]]; then
            bw_reset_used "$username"
            bw_is_disabled "$username" && bw_enable_user "$username" && echo "User ENABLED again."
            echo "Used bandwidth reset."
        elif bw_is_disabled "$username"; then
            echo "User stays disabled: bandwidth limit already reached."
        fi
    else
        echo "Renewal failed."
        return 1
    fi
}
