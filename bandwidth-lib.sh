#!/usr/bin/env bash
# Helpers shared by the user modules for bandwidth limits.

BW_DIR="/var/lib/csvoidx/bandwidth"

bw_is_disabled() {
    [[ -f "$BW_DIR/$1.disabled" ]]
}

bw_reset_used() {
    mkdir -p "$BW_DIR"
    printf '0\n' > "$BW_DIR/$1.used"
    chmod 600 "$BW_DIR/$1.used"
}

# Unlock a user that was disabled by the bandwidth limit and clear the flag.
bw_enable_user() {
    local username="$1"

    passwd -u "$username" >/dev/null 2>&1
    rm -f -- "$BW_DIR/$username.disabled"
}

# Remove every bandwidth file of a deleted user.
bw_remove_user() {
    bw_usage_revoke "$1"
    rm -f -- "$BW_DIR/$1.limit" "$BW_DIR/$1.used" "$BW_DIR/$1.disabled" "$BW_DIR/$1.devices"
}

# Device limit = maximum simultaneous SSH connections (0 = unlimited).
bw_device_limit() {
    local n
    n=$(cat "$BW_DIR/$1.devices" 2>/dev/null)
    [[ "$n" =~ ^[0-9]+$ ]] || n=0
    printf '%s\n' "$n"
}

bw_set_devices() {
    mkdir -p "$BW_DIR"
    printf '%s\n' "$2" > "$BW_DIR/$1.devices"
    chmod 600 "$BW_DIR/$1.devices"
}

# ---- Public usage link (served by usage-server.py) ----
BW_TOKEN_DIR="/var/lib/csvoidx/tokens"
BW_USAGE_DIR="/var/lib/csvoidx/usage"

# Print the user's secret token, creating it when missing.
bw_usage_token() {
    local f="$BW_TOKEN_DIR/$1" tok
    mkdir -p "$BW_TOKEN_DIR" && chmod 700 "$BW_TOKEN_DIR"
    tok=$(cat "$f" 2>/dev/null)
    if [[ ! "$tok" =~ ^[0-9a-f]{24}$ ]]; then
        tok=$(openssl rand -hex 12)
        printf '%s\n' "$tok" > "$f"
        chmod 600 "$f"
    fi
    printf '%s\n' "$tok"
}

# Delete the token and its published snapshot (invalidates the link).
bw_usage_revoke() {
    local tok
    tok=$(cat "$BW_TOKEN_DIR/$1" 2>/dev/null)
    [[ "$tok" =~ ^[0-9a-f]{24}$ ]] && rm -f -- "$BW_USAGE_DIR/$tok.json"
    rm -f -- "$BW_TOKEN_DIR/$1"
}

# Port + scheme where the usage page is reachable:
# Nginx 2052 when it is still ours, otherwise the first SSH proxy port.
bw_usage_base() {
    local domain="NOT CONFIGURED" p mode tls=""
    [[ -s /etc/csvoidx/domain.conf ]] && IFS= read -r domain < /etc/csvoidx/domain.conf

    if [[ -f /etc/nginx/conf.d/csvoidx-2052.conf ]]; then
        printf 'http://%s:2052\n' "$domain"
        return
    fi
    for p in 80 8080 8880 2052 2082 2086 2095; do
        if [[ -f /etc/csvoidx/proxy/$p ]] && [[ "$(cat /etc/csvoidx/proxy/$p)" == "http" ]]; then
            if [[ "$p" == "80" ]]; then printf 'http://%s\n' "$domain"; else printf 'http://%s:%s\n' "$domain" "$p"; fi
            return
        fi
    done
    for p in /etc/csvoidx/proxy/*; do
        [[ -f "$p" ]] || continue
        mode=$(cat "$p")
        [[ "$mode" == "http" ]] && { printf 'http://%s:%s\n' "$domain" "${p##*/}"; return; }
        tls="${p##*/}"
    done
    [[ -n "$tls" ]] && { printf 'https://%s:%s\n' "$domain" "$tls"; return; }
    printf 'http://%s:2052\n' "$domain"
}

bw_usage_url() {
    printf '%s/usage/%s\n' "$(bw_usage_base)" "$(bw_usage_token "$1")"
}

# True when a limit of $2 GB (0 = unlimited) is above the usage of user $1.
bw_has_room() {
    local used
    used=$(cat "$BW_DIR/$1.used" 2>/dev/null)
    [[ "$used" =~ ^[0-9]+$ ]] || used=0

    LC_ALL=C awk -v u="$used" -v g="$2" 'BEGIN { exit !(g == 0 || u < g * 1073741824) }'
}
