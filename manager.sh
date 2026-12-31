#!/usr/bin/env bash
# Stop systemctl from printing clickable file links. In some terminals an unfinished
# link leaves the rest of the screen underlined.
export SYSTEMD_URLIFY=0

source /opt/csvoidx-manager/modules/protocol-manager.sh

PURPLE='\033[1;35m'
CYAN='\033[1;36m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
RED='\033[1;31m'
RESET='\033[0m'

show_header() {
    clear
    echo -e "${PURPLE}CSVOIDX Manager | v1.0.0 Premium Edition${RESET}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"

    source /etc/os-release
    echo "OS: $PRETTY_NAME"
    echo "Uptime: $(uptime -p)"
    echo "Memory: $(free -m | awk '/Mem:/ {printf "%.1f%% Used", $3/$2*100}')"
    echo "System Load: $(awk '{print $1}' /proc/loadavg)"
    license_line

    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
}

pause_menu() {
    echo
    read -rp "Press Enter to continue..."
}

source /opt/csvoidx-manager/modules/ssh-users.sh

source /opt/csvoidx-manager/modules/renew-user.sh

source /opt/csvoidx-manager/modules/registry.sh

source /opt/csvoidx-manager/modules/bandwidth-view.sh
source /opt/csvoidx-manager/modules/lock-user.sh

source /opt/csvoidx-manager/modules/user-edit-delete.sh

source /opt/csvoidx-manager/modules/unlock-user.sh

source /opt/csvoidx-manager/modules/user-list.sh

source /opt/csvoidx-manager/modules/client-config.sh

source /opt/csvoidx-manager/modules/cleanup-expired.sh

source /opt/csvoidx-manager/modules/torrent-block.sh

source /opt/csvoidx-manager/modules/backup-restore.sh

source /opt/csvoidx-manager/modules/trial-user.sh
source /opt/csvoidx-manager/modules/bulk-create.sh
source /opt/csvoidx-manager/modules/license.sh
source /opt/csvoidx-manager/modules/wireguard-out.sh
source /opt/csvoidx-manager/modules/traffic-monitor.sh
source /opt/csvoidx-manager/modules/desec-manager.sh
source /opt/csvoidx-manager/modules/ssh-banner.sh
source /opt/csvoidx-manager/modules/auto-reboot.sh
source /opt/csvoidx-manager/modules/xui-manager.sh

main_menu() {
    while true; do
        show_header


        printf '\n'
        printf "${CYAN}━━━━━━━━━━━━━━━━━━ USER MANAGEMENT ━━━━━━━━━━━━━━━━━━${RESET}\n"

        menu_item() {
            printf " ${YELLOW}[%-2s]${RESET} %-27s" "$1" "$2"
        }

        menu_pair() {
            menu_item "$1" "$2"
            menu_item "$3" "$4"
            printf '\n'
        }

        menu_pair 1 "Create SSH User" 2 "Delete SSH User"
        menu_pair 3 "Renew SSH User" 4 "Lock SSH User"
        menu_pair 5 "Unlock SSH User" 6 "Edit User Details"
        menu_pair 7 "List Managed Users" 8 "Generate Client Config"
        menu_pair 9 "Create Trial Account" 10 "View User Bandwidth"
        menu_item 11 "Bulk Create Users"
        printf '\n\n'

        printf "${CYAN}━━━━━━━━━━━━━━━━━━ VPN & PROTOCOLS ━━━━━━━━━━━━━━━━━━${RESET}\n"
        menu_pair 12 "Protocol Manager" 13 "Traffic Monitor"
        menu_pair 14 "Block Torrent (Anti-P2P)" 23 "3X-UI Panel"
        printf '\n'

        printf "${PURPLE}━━━━━━━━━━━━━━━━━━ SYSTEM SETTINGS ━━━━━━━━━━━━━━━━━${RESET}\n"
        menu_pair 15 "Free Domain (deSEC)" 16 "SSH Banner Config"
        menu_pair 17 "Auto-Reboot Task" 18 "Backup User Data"
        menu_pair 19 "Restore User Data" 20 "Cleanup Expired Users"
        menu_pair 21 "WebSocket Manager" 22 "SSH Tunnel Manager"
        menu_item 25 "WireGuard Outbound"
        [[ -f /etc/csvoidx/license.conf ]] && menu_item 24 "License / Update"
        printf '\n'
        printf '\n'

        printf "${RED}━━━━━━━━━━━━━━━━━━ DANGER ZONE ━━━━━━━━━━━━━━━━━━━━━${RESET}\n"
        printf " ${RED}[99]${RESET} Uninstall Script"
        printf "       ${GREEN}[0]${RESET} Exit\n\n"
        read -rp "Select an option: " choice

        case "$choice" in
            20) csvoidx_cleanup_expired; pause_menu ;;
            8) csvoidx_client_config; pause_menu ;;
            5) unlock_ssh_user; pause_menu ;;
            6) edit_ssh_user; pause_menu ;;
            2) delete_ssh_user; pause_menu ;;
            10) view_user_bandwidth; pause_menu ;;
            4) lock_ssh_user; pause_menu ;;
            22) bash /opt/csvoidx-manager/modules/tunnel-status.sh ;;
            7) csvoidx_list_users; pause_menu ;;
            3) license_require && renew_ssh_user; pause_menu ;;
            1) license_require && create_ssh_user; pause_menu ;;
            0)
                echo "Exiting CSVOIDX Manager..."
                break
                ;;
            9) license_require && trial_menu; pause_menu ;;
            11) license_require && bulk_create_users; pause_menu ;;
            12) protocol_manager; pause_menu ;;
            13) traffic_monitor; pause_menu ;;
            15) desec_menu; pause_menu ;;
            16) ssh_banner_menu; pause_menu ;;
            17) auto_reboot_menu; pause_menu ;;
            23) xui_menu; pause_menu ;;
            24) license_menu; pause_menu ;;
            25) wgo_menu; pause_menu ;;
            14) torrent_menu; pause_menu ;;
            18) backup_menu; pause_menu ;;
            19) restore_menu; pause_menu ;;
            99)
                bash /opt/csvoidx-manager/uninstall.sh
                if [[ ! -d /opt/csvoidx-manager ]]; then
                    echo "Goodbye."
                    exit 0
                fi
                pause_menu
                ;;
            21) bash /opt/csvoidx-manager/modules/websocket.sh ;;
        *)
                echo -e "${YELLOW}Module under development.${RESET}"
                pause_menu
                ;;
        esac
    done
}


csvoidx_intro() {
    [[ -t 1 ]] || return 0

    local CYAN=$'\033[1;36m'
    local PURPLE=$'\033[1;35m'
    local GREEN=$'\033[1;32m'
    local RESET=$'\033[0m'

    clear

    printf "\n\n"
    printf "${CYAN}"
    echo "    ╔════════════════════════════════════════════╗"
    echo "    ║                                            ║"
    echo "    ║           C S V O I D X                    ║"
    echo "    ║                                            ║"
    echo "    ║             CYBER CORE                     ║"
    echo "    ║                                            ║"
    echo "    ╚════════════════════════════════════════════╝"
    printf "${RESET}\n"

    printf "${PURPLE}    INITIALIZING SYSTEM ${RESET}\n\n"

    local i
    for ((i=1; i<=20; i++)); do
        printf "\r    ${CYAN}["
        printf "%${i}s" "" | tr ' ' '█'
        printf "%$((20-i))s" ""
        printf "] %3d%%${RESET}" "$((i*5))"
        sleep 0.07
    done

    printf "\n\n${GREEN}    SYSTEM READY${RESET}\n"
    sleep 0.6
}

csvoidx_intro
main_menu
