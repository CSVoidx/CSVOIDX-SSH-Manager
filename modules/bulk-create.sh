#!/usr/bin/env bash
# Menu 11: create many accounts at once and save the list to a file.

source /opt/csvoidx-manager/modules/user-create-lib.sh

bulk_ask_int() {   # prompt default min max
    local v
    read -rp "$1 [$2]: " v
    v=${v:-$2}
    if [[ "$v" =~ ^[0-9]{1,9}$ ]] && (( 10#$v >= $3 && 10#$v <= $4 )); then
        printf '%s\n' "$((10#$v))"
        return 0
    fi
    echo "Enter a number from $3 to $4." >&2
    return 1
}

bulk_create_users() {
    local prefix count days gb devices torrent n name pass out expiry_date url ok
    local made=0 skipped=0 failed=0

    echo
    echo "========== CSVOIDX BULK CREATE =========="

    read -rp "Username prefix (lowercase letters/numbers, e.g. cs) [cs]: " prefix
    prefix=${prefix:-cs}
    [[ "$prefix" =~ ^[a-z_][a-z0-9_-]{0,20}$ ]] || { echo "Invalid prefix (lowercase letters, numbers, - and _; max 21)."; return 1; }

    count=$(bulk_ask_int "How many accounts (1-200)" 10 1 200) || return 1
    days=$(bulk_ask_int "Validity in days (1-365)" 30 1 365) || return 1
    gb=$(bulk_ask_int "Bandwidth limit GB each (0 = unlimited)" 50 0 999999) || return 1
    devices=$(bulk_ask_int "Device limit each (0 = unlimited)" 2 0 100000) || return 1
    read -rp "Block torrent for all of them? (yes/no) [yes]: " torrent
    torrent=${torrent:-yes}
    [[ "$torrent" == "yes" || "$torrent" == "no" ]] || { echo "Type yes or no."; return 1; }

    WGO_WANT=no
    declare -F wgo_ask_new >/dev/null && wgo_ask_new "all of them"

    echo
    echo "Will create $count account(s): ${prefix}001, ${prefix}002 ... (names already in use are skipped) | $days days | ${gb} GB | $devices device(s) | torrent block: $torrent | WireGuard: $WGO_WANT"
    read -rp "Type YES to continue: " ok
    [[ "$ok" == "YES" ]] || { echo "Cancelled."; return 0; }

    expiry_date=$(date -u -d "+${days} days" +%Y-%m-%d)
    mkdir -p /root/csvoidx-bulk && chmod 700 /root/csvoidx-bulk
    out="/root/csvoidx-bulk/bulk-$(date +%Y%m%d-%H%M%S).txt"
    : > "$out"
    chmod 600 "$out"
    {
        echo "CSVOIDX bulk accounts - $(date '+%Y-%m-%d %H:%M')"
        echo "Host: $(csvoidx_host)   SSH port: $(csvoidx_ssh_port)   Valid until: $expiry_date (UTC)"
        echo "Limit: ${gb} GB (0 = unlimited) | Devices: ${devices} (0 = unlimited) | Torrent block: $torrent"
        echo "username | password | usage link"
        echo "-----------------------------------------------"
    } >> "$out"

    export CSVOIDX_DEFER_APPLY=1
    n=0
    while (( made < count && n < count + 2000 )); do
        n=$((n + 1))
        name=$(printf '%s%03d' "$prefix" "$n")
        if id "$name" &>/dev/null; then
            skipped=$((skipped + 1))
            continue
        fi
        pass=$(csvoidx_gen_password 8)
        if csvoidx_make_user "$name" "$pass" "$expiry_date" "$gb" "$devices" "$torrent"; then
            url=$(bw_usage_url "$name")
            printf '%s | %s | %s\n' "$name" "$pass" "$url" >> "$out"
            [[ "$WGO_WANT" == "yes" ]] && WGO_NOAPPLY=1 wgo_user_add "$name" >/dev/null 2>&1
            made=$((made + 1))
        else
            echo "Failed: $name"
            failed=$((failed + 1))
            (( failed >= 5 )) && { echo "Too many failures, stopping."; break; }
        fi
    done
    unset CSVOIDX_DEFER_APPLY
    [[ "$torrent" == "yes" ]] && torrent_apply >/dev/null 2>&1
    [[ "$WGO_WANT" == "yes" ]] && bash /opt/csvoidx-manager/wg-route.sh apply >/dev/null 2>&1

    echo
    echo "Created $made of $count account(s). Existing names skipped: $skipped"
    sed -n '4,$p' "$out"
    echo "-----------------------------------------------"
    echo "Saved to: $out   (only root can read it)"

    if declare -F tg_configured >/dev/null && tg_configured; then
        read -rp "Send this list to your Telegram bot chat? (yes/no): " ok
        if [[ "$ok" == "yes" ]]; then
            tg_run "$(tg_get TOKEN)" "$(tg_get CHAT)" send "$out" "CSVOIDX bulk accounts" && echo "Sent."
        fi
    fi
}
