#!/bin/bash

CSVOIDX_DOMAIN="NOT CONFIGURED"
if [[ -s /etc/csvoidx/domain.conf ]]; then
    IFS= read -r CSVOIDX_DOMAIN < /etc/csvoidx/domain.conf
fi

while true; do
    clear
    echo "======================================"
    echo "       CSVOIDX TUNNEL MANAGER"
    echo "======================================"
    echo
    echo "DOMAIN : ${CSVOIDX_DOMAIN}"
    echo "HTTP   : 2052"
    SSH_PORT=$(sshd -T 2>/dev/null | awk '$1 == "port" && !p {p = $2} END {print p}')
    echo "SSH    : ${SSH_PORT:=22}"
    echo "WS     : /ssh"
    echo
    echo "========== SERVICE STATUS =========="

    for svc in ssh nginx csvoidx-ssh-ws; do
        printf "%-20s : " "$svc"
        systemctl is-active "$svc"
    done

    echo
    echo "========== ACTIVE PORTS =========="
    ss -lntp

    echo
    echo "========== OPTIONS =========="
    echo "[1] Refresh Status"
    echo "[2] Test HTTP 2052"
    echo "[3] Test Local SSH"
    echo "[0] Back"
    echo

    read -rp "Select: " opt

    case "$opt" in
        1) ;;
        2)
            curl -sS --max-time 8 \
              http://127.0.0.1:2052/
            echo
            read -rp "Press Enter..."
            ;;
        3)
            timeout 3 bash -c \
              "cat < /dev/tcp/127.0.0.1/${SSH_PORT}" \
              | head -n 1
            read -rp "Press Enter..."
            ;;
        0) break ;;
        *) echo "Invalid option"; sleep 1 ;;
    esac
done
