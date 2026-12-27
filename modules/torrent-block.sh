#!/usr/bin/env bash
# Menu 14: block torrent traffic for the SSH users you choose.

source /opt/csvoidx-manager/modules/registry.sh
source /opt/csvoidx-manager/modules/torrent-lib.sh

torrent_pick_user() {
    local username
    read -rp "SSH Username: " username
    [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || { echo "Invalid username."; return 1; }
    id "$username" &>/dev/null || { echo "User not found."; return 1; }
    (( $(id -u "$username") >= 1000 )) || { echo "System account protected."; return 1; }
    is_managed_user "$username" || { echo "Not a CSVOIDX managed user."; return 1; }
    printf '%s\n' "$username"
}

torrent_show() {
    local f user found=0
    echo "Torrent status of users:"
    for f in "$TORRENT_DIR"/*; do
        [[ -f "$f" ]] || continue
        user=${f##*/}
        id "$user" &>/dev/null || continue
        printf "  %-20s %s\n" "$user" "$(torrent_label "$user")"
        found=1
    done
    (( found )) || echo "  No users are blocked."
}

torrent_menu() {
    local choice username mode

    while true; do
        echo
        printf '\033[1;36m'
        echo "========== CSVOIDX TORRENT BLOCK =========="
        printf '\033[0m'
        torrent_show
        echo
        echo "[1] Block torrent for a user"
        echo "[2] Unblock a user"
        echo "[3] Re-apply rules and test support"
        echo "[4] How it works"
        echo "[0] Back"
        echo
        read -rp "Select option: " choice

        case "$choice" in
            1)
                username=$(torrent_pick_user) || { echo "$username"; continue; }
                echo
                echo "[1] Standard: blocks BitTorrent handshakes, trackers, DHT and torrent DNS lookups"
                echo "[2] Strict  : Standard + only web/DNS ports (80 443 8080 8443 53) are allowed"
                echo "              (strongest, but games and other apps on other ports stop working)"
                read -rp "Mode [1/2]: " mode
                case "$mode" in
                    1) mode=standard ;;
                    2) mode=strict ;;
                    *) echo "Cancelled."; continue ;;
                esac
                if torrent_set "$username" "$mode"; then
                    echo "Torrent is now BLOCKED for $username ($mode)."
                else
                    echo "Saved, but check the warning above."
                fi
                ;;
            2)
                username=$(torrent_pick_user) || { echo "$username"; continue; }
                if [[ -z "$(torrent_mode "$username")" ]]; then
                    echo "$username is not blocked."
                else
                    torrent_clear "$username"
                    echo "Torrent is now ALLOWED for $username."
                fi
                ;;
            3)
                if torrent_apply; then
                    echo "Rules applied. Firewall string match is supported."
                else
                    echo "Rules applied with warnings (see above)."
                fi
                ;;
            4)
                cat <<'INFO'

The firewall matches traffic by the SSH user, so only the users you choose
are affected. Everyone else keeps full access.

Standard : drops packets that contain BitTorrent handshakes, tracker
           announces, DHT queries and DNS lookups of torrent trackers.
Strict   : Standard, and the user may only open web and DNS ports.
           Torrent clients need many other ports, so they cannot work.

Note: fully encrypted torrent traffic cannot be read by Standard mode.
      Use Strict for users you cannot trust. Rules survive a reboot.
INFO
                ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
