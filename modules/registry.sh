#!/usr/bin/env bash

REGISTRY="/var/lib/csvoidx-manager/users.txt"

register_user() {
    local username="$1"

    [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || return 1
    id "$username" &>/dev/null || return 1

    if ! grep -Fxq -- "$username" "$REGISTRY"; then
        printf '%s\n' "$username" >> "$REGISTRY"
    fi
}

is_managed_user() {
    local username="$1"

    [[ "$username" != "root" ]] || return 1
    [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || return 1

    grep -Fxq -- "$username" "$REGISTRY"
}

list_managed_users() {
    echo "===== CSVOIDX MANAGED USERS ====="

    if [[ ! -s "$REGISTRY" ]]; then
        echo "No managed users found."
        return
    fi

    while IFS= read -r username; do
        if id "$username" &>/dev/null; then
            echo "User: $username"
            chage -l "$username" | grep "Account expires"
            echo "----------------------------"
        fi
    done < "$REGISTRY"
}
