#!/usr/bin/env bash
# Non-interactive account creation shared by Trial (9) and Bulk Create (11).

source /opt/csvoidx-manager/modules/registry.sh
source /opt/csvoidx-manager/modules/bandwidth-lib.sh
source /opt/csvoidx-manager/modules/torrent-lib.sh

# Random password without look-alike characters (no 0 O 1 l I).
csvoidx_gen_password() {
    local len="${1:-8}" p=""
    while (( ${#p} < len )); do
        p+=$(head -c 64 /dev/urandom | tr -dc 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789')
    done
    printf '%s\n' "${p:0:len}"
}

# csvoidx_make_user USER PASSWORD EXPIRY_DATE(YYYY-MM-DD) LIMIT_GB DEVICES TORRENT(yes|no)
# Set CSVOIDX_DEFER_APPLY=1 to skip the firewall refresh (call torrent_apply once afterwards).
csvoidx_make_user() {
    local user="$1" pass="$2" expiry="$3" gb="$4" devices="$5" torrent="$6"

    [[ "$user" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || return 1
    [[ "$expiry" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
    [[ "$gb" =~ ^(0|[1-9][0-9]{0,11})$ ]] || return 1
    [[ "$devices" =~ ^(0|[1-9][0-9]{0,5})$ ]] || return 1
    (( ${#pass} >= 4 )) || return 1
    id "$user" &>/dev/null && return 1

    useradd -m -s /bin/bash "$user" || return 1

    if ! printf '%s:%s\n' "$user" "$pass" | chpasswd || ! chage -E "$expiry" "$user"; then
        userdel -r "$user" >/dev/null 2>&1
        return 1
    fi
    if ! register_user "$user"; then
        userdel -r "$user" >/dev/null 2>&1
        return 1
    fi

    mkdir -p "$BW_DIR"
    printf '%s\n' "$gb" > "$BW_DIR/$user.limit"
    chmod 600 "$BW_DIR/$user.limit"
    rm -f -- "${BW_DIR:?}/${user:?}.disabled"
    printf '0\n' > "$BW_DIR/$user.used"
    chmod 600 "$BW_DIR/$user.used"
    bw_set_devices "$user" "$devices"

    if [[ "$torrent" == "yes" ]]; then
        if [[ "${CSVOIDX_DEFER_APPLY:-0}" == "1" ]]; then
            mkdir -p "$TORRENT_DIR" && chmod 700 "$TORRENT_DIR"
            printf 'standard\n' > "$TORRENT_DIR/$user"
            chmod 600 "$TORRENT_DIR/$user"
        else
            torrent_set "$user" standard >/dev/null 2>&1
        fi
    fi
    return 0
}

# Fully remove an account created by csvoidx_make_user (used for trials).
csvoidx_purge_user() {
    local user="$1"

    [[ "$user" =~ ^[a-z_][a-z0-9_-]{0,31}$ && "$user" != "root" ]] || return 1
    id "$user" &>/dev/null || return 1
    (( $(id -u "$user") >= 1000 )) || return 1
    is_managed_user "$user" || return 1

    pkill -KILL -u "$user" 2>/dev/null
    userdel -r "$user" >/dev/null 2>&1 || userdel "$user" >/dev/null 2>&1 || return 1
    bw_remove_user "$user"
    torrent_clear "$user" >/dev/null 2>&1
    rm -f -- "/var/lib/csvoidx/wgout/${user:?}" 2>/dev/null
    sed -i "/^${user}$/d" "$REGISTRY"
    return 0
}

csvoidx_host() {
    local d="NOT CONFIGURED"
    [[ -s /etc/csvoidx/domain.conf ]] && IFS= read -r d < /etc/csvoidx/domain.conf
    printf '%s\n' "$d"
}

csvoidx_ssh_port() {
    local p
    p=$(sshd -T 2>/dev/null | awk '$1 == "port" && !p {p = $2} END {print p}')
    printf '%s\n' "${p:-22}"
}
