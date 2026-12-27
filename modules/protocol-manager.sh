source /opt/csvoidx-manager/modules/http-proxy-manager.sh
#!/usr/bin/env bash
source /opt/csvoidx-manager/modules/ssh-extra-port.sh

protocol_manager() {
    local choice

    while true; do
        clear
        echo "=================================="
        echo "     CSVOIDX PROTOCOL MANAGER"
        echo "=================================="
        echo
        echo "[1] SSH Service Status"
        echo "[2] SSH Port Information"
        echo "[3] SSL/TLS Certificate Status"
        echo "[4] WebSocket Service Status"
        echo "[5] Active Listening Ports"
        echo "[6] SSH Proxy Port Manager (Add/Remove)"
        echo "[7] SSH Port Manager (8080)"
        echo "[0] Back to Main Menu"
        echo
        read -rp "Select option: " choice

        case "$choice" in
            1) systemctl status ssh --no-pager ;;
            2) ss -lntp | grep -E 'sshd|"systemd",pid=1,' ;;
            3) echo "Certificate management not configured yet." ;;
            4) systemctl status csvoidx-ssh-ws --no-pager ;;
            5) ss -lnt ;;
            6) http_proxy_manager ;;
            7) ssh_extra_port_manager ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac

        read -rp "Press Enter to continue..."
    done
}
