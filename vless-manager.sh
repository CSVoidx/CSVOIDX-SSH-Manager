#!/usr/bin/env bash

CONFIG="/usr/local/etc/xray/config.json"
DOMAIN_FILE="/etc/csvoidx/domain.conf"

while true; do
    clear
    echo "======================================"
    echo "        CSVOIDX VLESS MANAGER"
    echo "======================================"
    echo

    if systemctl is-active --quiet xray; then
        echo " Xray Status : RUNNING"
    else
        echo " Xray Status : NOT RUNNING"
    fi

    if [[ -f "$DOMAIN_FILE" ]]; then
        echo " Domain      : $(cat "$DOMAIN_FILE")"
    fi

    echo
    echo " [1] Xray Service Status"
    echo " [2] Start Xray"
    echo " [3] Stop Xray"
    echo " [4] Restart Xray"
    echo " [5] Generate VLESS UUID"
    echo " [6] View Xray Logs"
    echo " [7] Check Configuration"
    echo " [0] Back"
    echo

    read -rp " Select Option: " opt

    case "$opt" in
        1) systemctl status xray --no-pager ;;
        2) sudo systemctl start xray ;;
        3) sudo systemctl stop xray ;;
        4) sudo systemctl restart xray ;;
        5)
            echo
            echo "Generated UUID:"
            cat /proc/sys/kernel/random/uuid
            ;;
        6) journalctl -u xray -n 30 --no-pager ;;
        7)
            if [[ -f "$CONFIG" ]]; then
                if command -v xray >/dev/null 2>&1; then
                    xray run -test -config "$CONFIG"
                else
                    echo "Xray executable not installed"
                fi
            else
                echo "Xray configuration not found"
            fi
            ;;
        0) exit 0 ;;
        *) echo "Invalid Option" ;;
    esac

    echo
    read -rp "Press Enter to continue..."
done
