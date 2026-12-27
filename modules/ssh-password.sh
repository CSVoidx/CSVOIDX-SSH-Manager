#!/usr/bin/env bash

set_ssh_password() {
    local username="$1"
    local password confirm

    if [[ $EUID -ne 0 ]]; then
        echo "Root access required."
        return 1
    fi

    if ! id "$username" &>/dev/null; then
        echo "SSH user not found."
        return 1
    fi

    read -rsp "Enter Password: " password
    echo
    read -rsp "Confirm Password: " confirm
    echo

    if [[ "$password" != "$confirm" ]]; then
        echo "Passwords do not match."
        return 1
    fi

    if (( ${#password} < 12 )); then
        echo "Password must contain at least 12 characters."
        return 1
    fi

    if ! printf '%s:%s\n' "$username" "$password" | chpasswd; then
        echo "Password setup failed."
        return 1
    fi

    unset confirm

    echo "Password configured successfully."
    echo "Password: $password"

    unset password
}
