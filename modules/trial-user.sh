#!/usr/bin/env bash
# Menu 9: trial accounts that delete themselves after a few hours.

source /opt/csvoidx-manager/modules/user-create-lib.sh

TRIAL_DIR="/var/lib/csvoidx/trials"
TRIAL_REAPER="/opt/csvoidx-manager/trial-reaper.sh"

trial_ensure_timer() {
    systemctl is-enabled --quiet csvoidx-trial.timer 2>/dev/null && return 0
    bash "$TRIAL_REAPER" install-timer >/dev/null 2>&1
}

trial_fmt_left() {
    local s="$1"
    (( s < 0 )) && s=0
    printf '%dh %02dm' $((s / 3600)) $(((s % 3600) / 60))
}

create_trial_user() {
    local hours gb devices torrent user pass now end expiry_date tries=0

    echo
    echo "========== CSVOIDX TRIAL ACCOUNT =========="
    echo "The account is deleted automatically when the time is over."
    echo
    echo " [1] 1 hour     [2] 3 hours    [3] 6 hours"
    echo " [4] 12 hours   [5] 24 hours   [6] Custom hours (1-72)"
    read -rp "Duration: " hours
    case "$hours" in
        1) hours=1 ;; 2) hours=3 ;; 3) hours=6 ;; 4) hours=12 ;; 5) hours=24 ;;
        6)
            read -rp "Hours (1-72): " hours
            [[ "$hours" =~ ^[0-9]{1,2}$ ]] && (( 10#$hours >= 1 && 10#$hours <= 72 )) || { echo "Invalid hours."; return 1; }
            hours=$((10#$hours))
            ;;
        *) echo "Invalid option."; return 1 ;;
    esac

    read -rp "Bandwidth limit in GB (default 1, 0 = unlimited): " gb
    gb=${gb:-1}
    [[ "$gb" =~ ^(0|[1-9][0-9]{0,5})$ ]] || { echo "Invalid GB."; return 1; }

    read -rp "Device limit (default 1, 0 = unlimited): " devices
    devices=${devices:-1}
    [[ "$devices" =~ ^(0|[1-9][0-9]{0,5})$ ]] || { echo "Invalid device limit."; return 1; }

    read -rp "Block torrent? (yes/no, default yes): " torrent
    torrent=${torrent:-yes}
    [[ "$torrent" == "yes" || "$torrent" == "no" ]] || { echo "Type yes or no."; return 1; }

    WGO_WANT=no
    declare -F wgo_ask_new >/dev/null && wgo_ask_new "this trial"

    while :; do
        user="trial$(head -c 64 /dev/urandom | tr -dc 'a-z0-9' | head -c 5)"
        id "$user" &>/dev/null || break
        (( ++tries > 20 )) && { echo "Could not pick a free username."; return 1; }
    done
    pass=$(csvoidx_gen_password 8)

    now=$(date +%s)
    end=$((now + hours * 3600))
    # The system expiry date is only a safety net (one day after the real end).
    expiry_date=$(date -u -d "@$((end + 86400))" +%Y-%m-%d)

    if ! csvoidx_make_user "$user" "$pass" "$expiry_date" "$gb" "$devices" "$torrent"; then
        echo "Trial account creation failed."
        return 1
    fi

    if [[ "$WGO_WANT" == "yes" ]]; then
        wgo_user_add "$user" >/dev/null 2>&1 || WGO_WANT=failed
    fi

    mkdir -p "$TRIAL_DIR" && chmod 700 "$TRIAL_DIR"
    printf '%s\n' "$end" > "$TRIAL_DIR/$user"
    chmod 600 "$TRIAL_DIR/$user"
    trial_ensure_timer

    echo
    echo "========== CSVOIDX TRIAL =========="
    echo "Host     : $(csvoidx_host)"
    echo "Username : $user"
    echo "Password : $pass"
    echo "Port     : $(csvoidx_ssh_port)"
    echo "Valid    : $hours hour(s), deleted at $(date -d "@$end" '+%Y-%m-%d %H:%M %Z')"
    [[ "$gb" == "0" ]] && echo "Bandwidth: UNLIMITED" || echo "Bandwidth: ${gb} GB"
    [[ "$devices" == "0" ]] && echo "Devices  : UNLIMITED" || echo "Devices  : max $devices"
    [[ "$torrent" == "yes" ]] && echo "Torrent  : BLOCKED" || echo "Torrent  : allowed"
    [[ "$WGO_WANT" == "yes" ]] && echo "WireGuard: ON"
    [[ "$WGO_WANT" == "failed" ]] && echo "WireGuard: could not be enabled (use menu 25)"
    echo "Usage    : $(bw_usage_url "$user")"
    echo "==================================="
}

list_trial_users() {
    local f user end now n=0
    now=$(date +%s)
    echo
    echo "========== ACTIVE TRIAL ACCOUNTS =========="
    printf "%-16s %-12s %s\n" "USERNAME" "TIME LEFT" "ENDS"
    echo "--------------------------------------------"
    for f in "$TRIAL_DIR"/*; do
        [[ -f "$f" ]] || continue
        user=${f##*/}
        end=$(cat "$f" 2>/dev/null)
        [[ "$end" =~ ^[0-9]+$ ]] || continue
        printf "%-16s %-12s %s\n" "$user" "$(trial_fmt_left $((end - now)))" "$(date -d "@$end" '+%m-%d %H:%M')"
        n=$((n + 1))
    done
    (( n )) || echo "No active trial accounts."
}

delete_trial_user() {
    local user
    list_trial_users
    echo
    read -rp "Trial username to delete now (empty = cancel): " user
    [[ -n "$user" ]] || return 0
    if [[ ! "$user" =~ ^[a-z_][a-z0-9_-]{0,31}$ || ! -f "$TRIAL_DIR/$user" ]]; then
        echo "That is not an active trial account."
        return 1
    fi
    if csvoidx_purge_user "$user"; then
        rm -f -- "${TRIAL_DIR:?}/${user:?}"
        echo "Deleted $user."
    else
        echo "Could not delete $user."
        return 1
    fi
}

trial_menu() {
    local opt
    while true; do
        echo
        echo "========== TRIAL ACCOUNTS =========="
        echo " [1] Create trial account"
        echo " [2] List active trial accounts"
        echo " [3] Delete a trial account now"
        echo " [0] Back"
        read -rp "Select option: " opt
        case "$opt" in
            1) create_trial_user ;;
            2) list_trial_users ;;
            3) delete_trial_user ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
