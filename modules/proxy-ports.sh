#!/usr/bin/env bash

HTTP_PORTS=(80 8080 8880 2052 2082 2086 2095)
HTTPS_PORTS=(443 2053 2083 2087 2096 8443)

CONFIG_DIR="/etc/csvoidx"
PORT_FILE="$CONFIG_DIR/proxy-ports.conf"

mkdir -p "$CONFIG_DIR"

[[ -f "$PORT_FILE" ]] || touch "$PORT_FILE"

show_ports() {
    echo "===== CSVOIDX PROXY PORTS ====="
    if [[ -s "$PORT_FILE" ]]; then
        cat "$PORT_FILE"
    else
        echo "No ports selected."
    fi
}

add_port() {
    local port="$1"

    if [[ ! "$port" =~ ^[0-9]+$ ]] ||
       (( 10#$port < 1 || 10#$port > 65535 )); then
        echo "Invalid port."
        return 1
    fi

    port=$((10#$port))

    if [[ "$port" == "22" ]]; then
        echo "Port 22 is reserved for SSH."
        return 1
    fi

    if grep -qx "$port" "$PORT_FILE"; then
        echo "Port already selected."
        return 0
    fi

    echo "$port" >> "$PORT_FILE"
    sort -nu "$PORT_FILE" -o "$PORT_FILE"
    echo "Port $port added."
}

remove_port() {
    local port="$1"
    sed -i "/^${port}$/d" "$PORT_FILE"
    echo "Port $port removed."
}

proxy_port_menu() {
    while true; do
        echo
        echo "===== CSVOIDX PROXY PORT MANAGER ====="
        echo "[1] Add Cloudflare HTTP Ports"
        echo "[2] Add Cloudflare HTTPS Ports"
        echo "[3] Add All Cloudflare Ports"
        echo "[4] Add Custom Port"
        echo "[5] Remove Port"
        echo "[6] View Selected Ports"
        echo "[0] Back"
        read -rp "Select option: " choice

        case "$choice" in
            1)
                for p in "${HTTP_PORTS[@]}"; do
                    add_port "$p"
                done
                ;;
            2)
                for p in "${HTTPS_PORTS[@]}"; do
                    add_port "$p"
                done
                ;;
            3)
                for p in "${HTTP_PORTS[@]}" "${HTTPS_PORTS[@]}"; do
                    add_port "$p"
                done
                ;;
            4)
                read -rp "Enter custom port: " p
                add_port "$p"
                ;;
            5)
                read -rp "Port to remove: " p
                if [[ "$p" =~ ^[0-9]+$ ]] &&
                   (( 10#$p >= 1 && 10#$p <= 65535 )); then
                    remove_port "$((10#$p))"
                else
                    echo "Invalid port."
                fi
                ;;
            6)
                show_ports
                ;;
            0)
                return
                ;;
            *)
                echo "Invalid option."
                ;;
        esac
    done
}

proxy_port_menu
