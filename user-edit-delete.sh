#!/usr/bin/env bash

source /opt/csvoidx-manager/modules/registry.sh
source /opt/csvoidx-manager/modules/bandwidth-lib.sh
source /opt/csvoidx-manager/modules/torrent-lib.sh

csvoidx_valid_user() {
    local username="$1"

    [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || {
        echo "Invalid username."
        return 1
    }

    id "$username" &>/dev/null || {
        echo "User not found."
        return 1
    }

    local uid
    uid=$(id -u "$username")

    if (( uid < 1000 )) || [[ "$username" == "nobody" ]]; then
        echo "System account protected."
        return 1
    fi

    if [[ "$username" == "$(id -un)" ]]; then
        echo "Current account protected."
        return 1
    fi

    is_managed_user "$username" || {
        echo "Access denied: Not a CSVOIDX managed user."
        return 1
    }

    return 0
}

delete_ssh_user() {
    local username confirm

    echo
    echo "========== CSVOIDX DELETE SSH USER =========="

    read -rp "Enter SSH Username: " username

    csvoidx_valid_user "$username" || return 1

    echo
    echo "Username: $username"
    echo "This will remove the SSH account."
    echo "The user's home directory will be preserved."
    echo

    read -rp "Type DELETE to confirm: " confirm

    [[ "$confirm" == "DELETE" ]] || {
        echo "Cancelled."
        return 0
    }

    if userdel "$username"; then
        bw_remove_user "$username"
        torrent_clear "$username" >/dev/null 2>&1
        sed -i "/^${username}$/d" "$REGISTRY"
        echo "SSH user deleted successfully."
    else
        echo "Failed to delete SSH user."
        return 1
    fi
}

edit_ssh_user() {
    local username choice password confirm gb days

    echo
    echo "========== CSVOIDX EDIT SSH USER =========="

    read -rp "Enter SSH Username: " username

    csvoidx_valid_user "$username" || return 1

    while true; do
        echo
        echo "Editing user: $username"
        echo
        echo "[1] Change Password"
        echo "[2] Change Expiry Date"
        echo "[3] Change Bandwidth Limit"
        echo "[4] Change Device Limit"
        echo "[5] Torrent Block (on / off)"
        echo "[6] View User Details"
        echo "[0] Back"
        echo

        read -rp "Select option: " choice

        case "$choice" in
            1)
                read -rsp "New Password: " password
                echo
                read -rsp "Confirm Password: " confirm
                echo

                if [[ ${#password} -lt 8 || "$password" != "$confirm" ]]; then
                    echo "Password must match and contain at least 8 characters."
                elif printf '%s:%s\n' "$username" "$password" | chpasswd; then
                    echo "Password updated successfully."
                else
                    echo "Password update failed."
                fi

                unset password confirm
                ;;

            2)
                read -rp "Expiry days from today: " days

                if [[ "$days" =~ ^[1-9][0-9]{0,3}$ ]]; then
                    if chage -E "$(date -d "+$days days" +%F)" "$username"; then
                        echo "Expiry updated successfully."
                    else
                        echo "Expiry update failed."
                    fi
                else
                    echo "Invalid number of days."
                fi
                ;;

            3)
                read -rp "New Bandwidth Limit GB (0 = Unlimited): " gb

                if [[ "$gb" =~ ^(0|[1-9][0-9]{0,11})$ ]]; then
                    mkdir -p /var/lib/csvoidx/bandwidth
                    printf '%s\n' "$gb" > "/var/lib/csvoidx/bandwidth/$username.limit"
                    chmod 600 "/var/lib/csvoidx/bandwidth/$username.limit"

                    if [[ "$gb" == "0" ]]; then
                        echo "Bandwidth set to UNLIMITED."
                    else
                        echo "Bandwidth limit saved: $gb GB"
                    fi

                    if bw_is_disabled "$username"; then
                        if bw_has_room "$username" "$gb"; then
                            bw_enable_user "$username"
                            echo "User was disabled by the old limit and is ENABLED again."
                        else
                            echo "User is still over this limit and stays disabled."
                            echo "Raise the limit more, or reset the used bandwidth on Renew / Unlock."
                        fi
                    fi
                else
                    echo "Invalid bandwidth value."
                fi
                ;;

            4)
                read -rp "New Device Limit (0 = Unlimited): " gb

                if [[ "$gb" =~ ^(0|[1-9][0-9]{0,5})$ ]]; then
                    bw_set_devices "$username" "$gb"
                    if [[ "$gb" == "0" ]]; then
                        echo "Device limit set to UNLIMITED."
                    else
                        echo "Device limit saved: $gb (extra devices are disconnected within 5 seconds)."
                    fi
                else
                    echo "Invalid device limit."
                fi
                ;;

            5)
                echo "Torrent now: $(torrent_label "$username")"
                echo "[1] Block (standard)   [2] Block (strict)   [3] Allow   [0] Cancel"
                read -rp "Select: " gb
                case "$gb" in
                    1) torrent_set "$username" standard && echo "Torrent BLOCKED (standard)." ;;
                    2) torrent_set "$username" strict && echo "Torrent BLOCKED (strict)." ;;
                    3) torrent_clear "$username" && echo "Torrent ALLOWED." ;;
                    *) echo "Cancelled." ;;
                esac
                ;;

            6)
                echo
                echo "Username: $username"
                echo "UID: $(id -u "$username")"
                chage -l "$username" | grep -E 'Account expires|Password expires'

                if [[ -f "/var/lib/csvoidx/bandwidth/$username.limit" ]]; then
                    gb=$(cat "/var/lib/csvoidx/bandwidth/$username.limit")
                    [[ "$gb" == "0" ]] && gb="UNLIMITED" || gb="$gb GB"
                    echo "Bandwidth Limit: $gb"
                else
                    echo "Bandwidth Limit: Not configured"
                fi
                gb=$(bw_device_limit "$username")
                [[ "$gb" == "0" ]] && gb="UNLIMITED"
                echo "Device Limit   : $gb"
                echo "Torrent        : $(torrent_label "$username")"
                ;;

            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
