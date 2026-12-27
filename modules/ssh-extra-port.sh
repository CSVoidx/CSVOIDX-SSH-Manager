#!/usr/bin/env bash
# Extra SSH ports via ssh.socket drop-ins. The existing SSH port is never removed.

SSH_DROPIN_DIR="/etc/systemd/system/ssh.socket.d"

reload_ssh_socket() {
    # Stopping ssh.service keeps current login sessions (KillMode=process).
    systemctl daemon-reload &&
    systemctl stop ssh.service &&
    systemctl restart ssh.socket
}

ssh_port_listening() {
    [[ -n "$(ss -H -lnt "sport = :$1")" ]]
}

add_ssh_port() {
    local port conf
    read -rp "Extra SSH port [8080]: " port
    port=${port:-8080}

    if ! [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
        echo "Invalid port."
        return
    fi

    if ! systemctl is-active --quiet ssh.socket; then
        echo "ssh.socket is not active. No changes made."
        return
    fi

    conf="$SSH_DROPIN_DIR/csvoidx-$port.conf"

    if [[ -f "$conf" ]]; then
        echo "SSH port $port already added."
        return
    fi

    if ssh_port_listening "$port"; then
        echo "Port $port is already in use. If it is a proxy port, remove it first (option 6)."
        return
    fi

    mkdir -p "$SSH_DROPIN_DIR"
    printf '[Socket]\nListenStream=0.0.0.0:%s\nListenStream=[::]:%s\n' \
        "$port" "$port" > "$conf"

    if reload_ssh_socket && ssh_port_listening "$port"; then
        if command -v ufw >/dev/null 2>&1 && ufw status | grep -q '^Status: active'; then
            ufw allow "$port/tcp"
        fi
        echo "SSH port $port is ACTIVE."
    else
        echo "Failed. Restoring the previous SSH configuration."
        rm -f -- "$conf"
        reload_ssh_socket || echo "WARNING: check ssh.socket before closing this session!"
    fi
}

remove_ssh_port() {
    local port conf
    read -rp "Extra SSH port to remove: " port
    conf="$SSH_DROPIN_DIR/csvoidx-$port.conf"

    if ! [[ "$port" =~ ^[0-9]+$ ]] || [[ ! -f "$conf" ]]; then
        echo "This port was not added by CSVOIDX."
        return
    fi

    rm -f -- "$conf"

    if reload_ssh_socket; then
        if command -v ufw >/dev/null 2>&1 && ufw status | grep -q '^Status: active'; then
            ufw delete allow "$port/tcp"
        fi
        echo "SSH port $port removed."
    else
        echo "WARNING: check ssh.socket before closing this session!"
    fi
}

ssh_extra_port_manager() {
    local choice file found

    while true; do
        clear
        echo "=================================="
        echo "     CSVOIDX SSH PORT MANAGER"
        echo "=================================="
        echo
        echo "Extra SSH ports:"
        found=0
        for file in "$SSH_DROPIN_DIR"/csvoidx-*.conf; do
            [[ -f "$file" ]] || continue
            file=${file##*/csvoidx-}
            echo "  ${file%.conf}"
            found=1
        done
        (( found )) || echo "  None"
        echo
        echo "[1] Activate Extra SSH Port (e.g. 8080)"
        echo "[2] Remove Extra SSH Port"
        echo "[0] Back"
        echo

        read -rp "Select option: " choice

        case "$choice" in
            1) add_ssh_port ;;
            2) remove_ssh_port ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac

        read -rp "Press Enter to continue..."
    done
}
