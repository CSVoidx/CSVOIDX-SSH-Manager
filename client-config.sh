#!/usr/bin/env bash

CSVOIDX_DOMAIN="NOT CONFIGURED"
if [[ -s /etc/csvoidx/domain.conf ]]; then
    IFS= read -r CSVOIDX_DOMAIN < /etc/csvoidx/domain.conf
fi

csvoidx_client_config() {
    local dir="/var/lib/csvoidx/bandwidth"
    local users=() file username choice limit answer

    echo
    printf '\033[1;36m'
    echo "━━━━━━━━ CSVOIDX CLIENT CONFIG ━━━━━━━━"
    printf '\033[0m'

    for file in "$dir"/*.limit; do
        [[ -f "$file" ]] || continue
        username=$(basename "$file" .limit)

        [[ "$username" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || continue
        id "$username" &>/dev/null || continue
        (( $(id -u "$username") >= 1000 )) || continue

        users+=("$username")
        printf "[%s] %s\n" "${#users[@]}" "$username"
    done

    if (( ${#users[@]} == 0 )); then
        echo "No managed SSH users found."
        return
    fi

    echo "[0] Back"
    read -rp "Select User Number: " choice

    [[ "$choice" == "0" ]] && return

    if ! [[ "$choice" =~ ^[1-9][0-9]*$ ]] ||
       (( choice > ${#users[@]} )); then
        echo "Invalid selection."
        return
    fi

    username="${users[$((choice-1))]}"
    limit=$(cat "$dir/$username.limit")

    [[ "$limit" == "0" ]] && limit="UNLIMITED" || limit="$limit GB"

    echo
    printf '\033[1;32m'
    echo "━━━━━━━━ SSH CONNECTION DETAILS ━━━━━━━━"
    printf '\033[0m'
    echo "Username   : $username"
    echo "Host       : ${CSVOIDX_DOMAIN}"
    echo "SSH Port   : 22"
    echo "WS Port    : 2052"
    echo "WS Path    : /ssh"
    echo "HTTP Proxy : 8888 (localhost only)"
    echo "Bandwidth  : $limit"
    echo
    source /opt/csvoidx-manager/modules/bandwidth-lib.sh
    echo "Usage Link : $(bw_usage_url "$username")"
    echo "             (give this link to the user: used / left / expiry / online)"
    echo
    echo "Password   : Use the password set for this account"
    echo
    echo "NOTE: WebSocket requires a compatible SSH client."
    echo "NOTE: Usage link needs port 2052 /ssh Nginx path (not released as a proxy port)."
    echo
    read -rp "Regenerate usage link (old link stops working)? (yes/no): " answer
    if [[ "$answer" == "yes" ]]; then
        bw_usage_revoke "$username"
        echo "New Link   : $(bw_usage_url "$username")"
    fi
}
