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
    rm -f -- "$BW_DIR/$1.limit" "$BW_DIR/$1.used" "$BW_DIR/$1.disabled"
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

bw_usage_url() {
    local domain="NOT CONFIGURED"
    [[ -s /etc/csvoidx/domain.conf ]] && IFS= read -r domain < /etc/csvoidx/domain.conf
    printf 'http://%s:2052/usage/%s\n' "$domain" "$(bw_usage_token "$1")"
}

# True when a limit of $2 GB (0 = unlimited) is above the usage of user $1.
bw_has_room() {
    local used
    used=$(cat "$BW_DIR/$1.used" 2>/dev/null)
    [[ "$used" =~ ^[0-9]+$ ]] || used=0

    LC_ALL=C awk -v u="$used" -v g="$2" 'BEGIN { exit !(g == 0 || u < g * 1073741824) }'
}
