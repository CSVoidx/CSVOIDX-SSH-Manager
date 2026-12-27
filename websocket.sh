#!/bin/bash

while true; do
    clear
    echo "=================================="
    echo "     CSVOIDX WEBSOCKET MANAGER"
    echo "=================================="
    echo
    echo "  1. WebSocket Status"
    echo "  2. Start WebSocket"
    echo "  3. Stop WebSocket"
    echo "  4. Restart WebSocket"
    echo "  5. View Logs"
    echo "  0. Exit"
    echo
    read -rp "Select: " opt

    case "$opt" in
        1) systemctl status csvoidx-ssh-ws --no-pager ;;
        2) systemctl start csvoidx-ssh-ws ;;
        3) systemctl stop csvoidx-ssh-ws ;;
        4) systemctl restart csvoidx-ssh-ws ;;
        5) journalctl -u csvoidx-ssh-ws -n 20 --no-pager ;;
        0) exit 0 ;;
        *) echo "Invalid option" ;;
    esac

    echo
    read -rp "Press Enter to continue..."
done
