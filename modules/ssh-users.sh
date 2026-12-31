#!/usr/bin/env bash

source /opt/csvoidx-manager/modules/expiry.sh

source /opt/csvoidx-manager/modules/registry.sh

source /opt/csvoidx-manager/modules/bandwidth-lib.sh

source /opt/csvoidx-manager/modules/torrent-lib.sh

create_ssh_user() {
    if [[ $EUID -ne 0 ]]; then
        echo "Root access required."
        return 1
    fi

    echo "===== CSVOIDX SSH ACCOUNT ====="

    local username password confirm days expiry

    read -rp "Username: " username

    if [[ ! "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; then
        echo "Invalid username."
        return 1
    fi

    if id "$username" &>/dev/null; then
        echo "Username already exists."
        return 1
    fi

    read -rp "Password: " password
    read -rp "Confirm Password: " confirm

    if [[ ${#password} -lt 4 || "$password" != "$confirm" ]]; then
        echo "Passwords must match and contain at least 4 characters."
        return 1
    fi

    local bandwidth_gb

    while true; do
        read -rp "Bandwidth Limit (GB, 0 = Unlimited): " bandwidth_gb

        if [[ "$bandwidth_gb" =~ ^(0|[1-9][0-9]*)$ ]] &&
           (( ${#bandwidth_gb} <= 12 )); then
            break
        fi

        echo "Invalid bandwidth. Enter a whole number (0 = Unlimited)."
    done

    local devices block_torrent

    while true; do
        read -rp "Device Limit (max devices at the same time, 0 = Unlimited): " devices

        if [[ "$devices" =~ ^(0|[1-9][0-9]{0,5})$ ]]; then
            break
        fi

        echo "Invalid device limit. Enter a whole number (0 = Unlimited)."
    done

    read -rp "Block torrent for this user? (yes/no): " block_torrent

    WGO_WANT=no
    declare -F wgo_ask_new >/dev/null && wgo_ask_new "this user"

    if ! useradd -m -s /bin/bash "$username"; then
        echo "Account creation failed."
        return 1
    fi

    if ! printf '%s:%s\n' "$username" "$password" | chpasswd; then
        userdel -r "$username"
        echo "Password setup failed."
        return 1
    fi

    if ! set_ssh_expiry "$username"; then
        userdel -r "$username"
        echo "Expiry setup failed."
        return 1
    fi

    if ! register_user "$username"; then
        echo "Registry update failed. Manual review required."
        return 1
    fi

    local bandwidth_file="/var/lib/csvoidx/bandwidth/$username.limit"
    printf '%s\n' "$bandwidth_gb" > "$bandwidth_file"
    chmod 600 "$bandwidth_file"
    rm -f -- "/var/lib/csvoidx/bandwidth/$username.disabled"
    printf '0\n' > "/var/lib/csvoidx/bandwidth/$username.used"
    chmod 600 "/var/lib/csvoidx/bandwidth/$username.used"

    bw_set_devices "$username" "$devices"

    if [[ "$block_torrent" == "yes" ]]; then
        torrent_set "$username" standard >/dev/null 2>&1
    fi

    if [[ "$WGO_WANT" == "yes" ]]; then
        wgo_user_add "$username" >/dev/null 2>&1 || WGO_WANT=failed
    fi

    expiry=$(chage -l "$username" | grep "^Account expires" | cut -d: -f2-)

    echo
    echo "========== CSVOIDX SSH =========="
    echo "Username : $username"
    echo "Password : $password"
    echo "Port     : 22"
    echo "Expiry   : $expiry"
    if [[ "$bandwidth_gb" == "0" ]]; then
        echo "Bandwidth: UNLIMITED"
    else
        echo "Bandwidth: ${bandwidth_gb} GB"
    fi
    if [[ "$devices" == "0" ]]; then
        echo "Devices  : UNLIMITED"
    else
        echo "Devices  : max $devices"
    fi
    if [[ "$block_torrent" == "yes" ]]; then
        echo "Torrent  : BLOCKED"
    else
        echo "Torrent  : allowed"
    fi
    [[ "$WGO_WANT" == "yes" ]] && echo "WireGuard: ON (exits via your WireGuard upstream)"
    [[ "$WGO_WANT" == "failed" ]] && echo "WireGuard: could not be enabled (use menu 25)"
    echo "Usage    : $(bw_usage_url "$username")"
    echo "Status   : CREATED"
    echo "Auth     : PASSWORD"
    echo "================================="
    unset password confirm
}
