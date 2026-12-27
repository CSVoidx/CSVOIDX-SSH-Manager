#!/usr/bin/env bash

PROXY_DIR="/etc/csvoidx/proxy"
PROXY_UNIT="/etc/systemd/system/csvoidx-sshproxy@.service"
NGINX_CONF="/etc/nginx/conf.d/csvoidx-2052.conf"
CF_HTTP_PORTS=(80 8080 8880 2052 2082 2086 2095)
CF_TLS_PORTS=(443 2053 2083 2087 2096 8443)

proxy_ssh_port() {
    sshd -T 2>/dev/null | awk '$1 == "port" && !p {p = $2} END {print p}'
}

write_proxy_unit() {
    local ssh_port
    ssh_port=$(proxy_ssh_port)

    cat > "$PROXY_UNIT" <<UNIT
[Unit]
Description=CSVOIDX SSH Proxy on port %i
After=network.target ssh.service

[Service]
Type=simple
User=nobody
Environment=SSH_PORT=${ssh_port:-22}
ExecStart=/usr/bin/python3 -I /opt/csvoidx-manager/ssh-proxy.py %i
Restart=on-failure
RestartSec=3
AmbientCapabilities=CAP_NET_BIND_SERVICE
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
LimitNOFILE=4096

[Install]
WantedBy=multi-user.target
UNIT
    systemctl daemon-reload
}

valid_proxy_port() {
    [[ "$1" =~ ^[1-9][0-9]{0,4}$ ]] && (( $1 <= 65535 ))
}

ufw_active() {
    command -v ufw >/dev/null 2>&1 && ufw status | grep -q '^Status: active'
}

port_in_use() {
    [[ -n "$(ss -H -lnt "sport = :$1")" ]]
}

# Port 2052 is used by the Nginx /ssh path until the user releases it.
release_nginx_2052() {
    local answer
    echo "Port 2052 is used by the Nginx WebSocket path (/ssh)."
    read -rp "Disable /ssh and use 2052 as a proxy port? (yes/no): " answer
    [[ "$answer" == "yes" ]] || return 1

    rm -f -- "$NGINX_CONF"
    systemctl reload nginx
    systemctl disable --now csvoidx-ssh-ws
    sleep 1
}

restore_nginx_2052() {
    local domain
    domain=$(tr -d '\r\n' < /etc/csvoidx/domain.conf)
    sed "s/DOMAIN/$domain/g" /opt/csvoidx-manager/installer/nginx-template.conf > "$NGINX_CONF"

    if nginx -t && systemctl reload nginx && systemctl enable --now csvoidx-ssh-ws; then
        echo "Nginx /ssh path restored on 2052."
    else
        echo "Could not restore the Nginx /ssh path."
    fi
}

# activate_port PORT http|tls
activate_port() {
    local port="$1" mode="$2" released=0

    if [[ -f "$PROXY_DIR/$port" ]]; then
        echo "Port $port already added."
        return 0
    fi

    if [[ "$port" == "2052" && -f "$NGINX_CONF" ]]; then
        release_nginx_2052 || return 1
        released=1
    fi

    if port_in_use "$port"; then
        echo "Port $port is already used by another service:"
        ss -lntp "sport = :$port"
        (( released )) && restore_nginx_2052
        return 1
    fi

    write_proxy_unit
    mkdir -p "$PROXY_DIR"
    echo "$mode" > "$PROXY_DIR/$port"
    chmod 644 "$PROXY_DIR/$port"

    if systemctl enable --now "csvoidx-sshproxy@$port" &&
       sleep 1 &&
       systemctl is-active --quiet "csvoidx-sshproxy@$port"; then
        ufw_active && ufw allow "$port/tcp"
        echo "Proxy port $port ($mode) is ACTIVE."
    else
        systemctl disable --now "csvoidx-sshproxy@$port" 2>/dev/null
        rm -f -- "$PROXY_DIR/$port"
        echo "Failed to start. Check: journalctl -u csvoidx-sshproxy@$port"
        (( released )) && restore_nginx_2052
        return 1
    fi
}

add_proxy() {
    local port mode="http" answer
    read -rp "Enter new Proxy Port (1-65535): " port

    if ! valid_proxy_port "$port"; then
        echo "Invalid port."
        return
    fi

    if [[ " ${CF_TLS_PORTS[*]} " == *" $port "* ]]; then
        mode="tls"
    elif [[ " ${CF_HTTP_PORTS[*]} " != *" $port "* ]]; then
        read -rp "Use TLS/SSL on this port? (y/N): " answer
        [[ "$answer" == [yY] ]] && mode="tls"
    fi

    activate_port "$port" "$mode"
}

add_cloudflare() {
    local mode="$1" port
    shift

    echo "Ports: $*"
    for port in "$@"; do
        activate_port "$port" "$mode"
    done
}

remove_proxy() {
    local port
    read -rp "Enter Proxy Port to remove: " port

    if ! valid_proxy_port "$port" || [[ ! -f "$PROXY_DIR/$port" ]]; then
        echo "This port is not managed by CSVOIDX."
        return
    fi

    if ! systemctl disable --now "csvoidx-sshproxy@$port"; then
        echo "Failed to stop port $port."
        return
    fi

    rm -f -- "$PROXY_DIR/$port"
    ufw_active && ufw delete allow "$port/tcp"
    echo "Proxy port $port removed."
    if [[ "$port" == "2052" && ! -f "$NGINX_CONF" ]]; then
        sleep 1
        restore_nginx_2052
    fi
}

proxy_ports() {
    local file port found=0

    echo
    printf '\033[1;36mSSH PROXY PORTS\033[0m\n'

    for file in "$PROXY_DIR"/*; do
        [[ -f "$file" ]] || continue
        port=${file##*/}
        printf '%-8s %-6s %s\n' "$port" "$(cat "$file")" \
            "$(systemctl is-active "csvoidx-sshproxy@$port")"
        found=1
    done

    (( found )) || echo "No ports added yet."
    echo
}

http_proxy_manager() {
    local choice

    while true; do
        clear
        printf '\033[1;36m'
        echo "=========================================="
        echo "       CSVOIDX SSH PROXY MANAGER"
        echo "=========================================="
        printf '\033[0m'
        proxy_ports
        echo "[1] Add Proxy Port"
        echo "[2] Remove Proxy Port"
        echo "[3] Restart All Proxy Ports"
        echo "[4] Activate Cloudflare HTTP Ports (${CF_HTTP_PORTS[*]})"
        echo "[5] Activate Cloudflare HTTPS Ports (${CF_TLS_PORTS[*]})"
        echo "[0] Back"
        echo

        read -rp "Select option: " choice

        case "$choice" in
            1) add_proxy ;;
            2) remove_proxy ;;
            3)
                write_proxy_unit
                local file
                for file in "$PROXY_DIR"/*; do
                    [[ -f "$file" ]] || continue
                    systemctl restart "csvoidx-sshproxy@${file##*/}" &&
                        echo "Restarted ${file##*/}"
                done
                ;;
            4) add_cloudflare http "${CF_HTTP_PORTS[@]}" ;;
            5) add_cloudflare tls "${CF_TLS_PORTS[@]}" ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac

        read -rp "Press Enter to continue..."
    done
}
