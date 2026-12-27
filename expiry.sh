#!/usr/bin/env bash

set_ssh_expiry() {
    local username="$1"
    local days expiry

    read -rp "Account validity (days 1-365): " days

    if [[ ! "$days" =~ ^[0-9]{1,3}$ ]]; then
        echo "Invalid validity period."
        return 1
    fi

    local days_num=$((10#$days))

    if (( days_num < 1 || days_num > 365 )); then
        echo "Invalid validity period."
        return 1
    fi

    expiry=$(date -u -d "+${days_num} days" +%Y-%m-%d)

    if chage -E "$expiry" "$username"; then
        echo "Account expiry set to: $expiry (UTC)"
    else
        echo "Failed to set account expiry."
        return 1
    fi
}
