#!/usr/bin/env bash

IDENTITY_DIR="/var/lib/csvoidx-manager/identities"

source /opt/csvoidx-manager/modules/registry.sh

verify_managed_identity() {
    local username="$1"
    local saved_uid current_uid identity_file

    if [[ ! "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; then
        echo "Invalid username."
        return 1
    fi

    if ! is_managed_user "$username"; then
        echo "Not a managed account."
        return 1
    fi

    current_uid=$(id -u "$username" 2>/dev/null) || return 1

    if (( current_uid < 1000 )); then
        echo "Protected system account."
        return 1
    fi

    identity_file="$IDENTITY_DIR/$username.uid"

    if [[ ! -f "$identity_file" || -L "$identity_file" ]]; then
        echo "Identity record missing or invalid."
        return 1
    fi

    saved_uid=$(cat "$identity_file")

    if [[ ! "$saved_uid" =~ ^[0-9]+$ ]]; then
        echo "Invalid saved UID."
        return 1
    fi

    if [[ "$saved_uid" != "$current_uid" ]]; then
        echo "Identity mismatch. Operation blocked."
        return 1
    fi

    echo "Verified managed account: $username (UID $current_uid)"
}
