#!/usr/bin/env bash

PROXY_DIR="/etc/csvoidx-proxy"
BASE_CONF="/etc/tinyproxy/tinyproxy.conf"

mkdir -p "$PROXY_DIR"

proxy_ports() {
    echo
    printf '\033[1;36mACTIVE HTTP PROXY PORTS\033[0m\n'
    ss -lntp | grep -E 'tinyproxy|:8888' || true
    echo
}

add_proxy() {
    read -rp "Enter new HTTP Proxy Port: " port

    if ! [[ "$port" =~ ^[0-9]+$ ]] ||
       (( port < 1024 || port > 65535 )); then
        echo "Invalid port (1024-65535)"
        return
    fi

    if ss -lntH | awk '{print $4}' |
       grep -Eq ":${port}$"; then
        echo "Port already in use!"
        return
    fi

    if [[ -f "$PROXY_DIR/$port.conf" ]]; then
        echo "Port already configured!"
        return
    fi

    sed -E \
      -e "s/^Port[[:space:]]+[0-9]+/Port $port/" \
      -e "s/^Listen[[:space:]]+.*/Listen 127.0.0.1/" \
      "$BASE_CONF" > "$PROXY_DIR/$port.conf"

    cat > "/etc/systemd/system/csvoidx-proxy-$port.service" <<SERVICE
[Unit]
Description=CSVOIDX HTTP Proxy $port
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/tinyproxy -d -c $PROXY_DIR/$port.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
SERVICE

    systemctl daemon-reload

    if systemctl enable --now "csvoidx-proxy-$port"; then
        echo "HTTP Proxy $port started on 127.0.0.1"
    else
        echo "Failed to start proxy."
        systemctl status "csvoidx-proxy-$port" --no-pager
    fi
}

remove_proxy() {
    read -rp "Enter HTTP Proxy Port to remove: " port

    if ! [[ "$port" =~ ^[0-9]+$ ]]; then
        echo "Invalid port."
        return
    fi

    if [[ ! -f "$PROXY_DIR/$port.conf" ]]; then
        echo "This port is not managed by CSVOIDX."
        return
    fi

    systemctl disable --now "csvoidx-proxy-$port"
    rm -f "/etc/systemd/system/csvoidx-proxy-$port.service"
    rm -f "$PROXY_DIR/$port.conf"
    systemctl daemon-reload

    echo "Proxy port $port removed."
}

http_proxy_manager() {
    local choice

    while true; do
        clear
        printf '\033[1;36m'
        echo "=========================================="
        echo "       CSVOIDX HTTP PROXY MANAGER"
        echo "=========================================="
        printf '\033[0m'
        echo
        echo "[1] Add HTTP Proxy Port"
        echo "[2] Remove HTTP Proxy Port"
        echo "[3] List Active Proxy Ports"
        echo "[4] Proxy Service Status"
        echo "[0] Back"
        echo

        read -rp "Select option: " choice

        case "$choice" in
            1) add_proxy ;;
            2) remove_proxy ;;
            3) proxy_ports ;;
            4)
                systemctl status tinyproxy --no-pager
                ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac

        read -rp "Press Enter to continue..."
    done
}
