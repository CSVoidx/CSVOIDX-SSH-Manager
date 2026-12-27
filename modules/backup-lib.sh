#!/usr/bin/env bash
# CSVOIDX backup / restore: users (password hash, expiry), bandwidth, device
# limits, torrent blocks, usage links, proxy ports and extra SSH ports.

source /opt/csvoidx-manager/modules/registry.sh

BK_DIR="${CSVOIDX_BACKUP_DIR:-/root/csvoidx-backups}"
BK_BW="/var/lib/csvoidx/bandwidth"
BK_TOK="/var/lib/csvoidx/tokens"
BK_TOR="/var/lib/csvoidx/torrent"
BK_PROXY="/etc/csvoidx/proxy"
BK_DROPIN="/etc/systemd/system/ssh.socket.d"
BK_USER_RE='^[a-z_][a-z0-9_-]{0,31}$'
BK_HASH_RE='^([!*]{0,2}(\$[A-Za-z0-9./,=_+-]*){2,5}|[!*]{1,2})$'

# bk_create [passphrase]  -> prints the backup file path
bk_create() {
    local pass="${1:-}" stage out ts u uid sh sline hash exp f port n=0

    ts=$(date +%Y%m%d-%H%M%S)
    mkdir -p "$BK_DIR" && chmod 700 "$BK_DIR"
    stage=$(mktemp -d) || return 1
    chmod 700 "$stage"
    mkdir -p "$stage/data"/{bandwidth,tokens,torrent,proxy}
    : > "$stage/data/users.tsv"

    if [[ -s "$REGISTRY" ]]; then
        while IFS= read -r u; do
            [[ "$u" =~ $BK_USER_RE ]] || continue
            id "$u" &>/dev/null || continue
            uid=$(id -u "$u")
            (( uid >= 1000 )) || continue
            sh=$(getent passwd "$u" | cut -d: -f7)
            sline=$(getent shadow "$u") || continue
            hash=$(cut -d: -f2 <<< "$sline")
            exp=$(cut -d: -f8 <<< "$sline")
            printf '%s\t%s\t%s\t%s\t%s\n' "$u" "$uid" "${sh:-/bin/bash}" "$hash" "$exp" >> "$stage/data/users.tsv"
            n=$((n + 1))
        done < "$REGISTRY"
    fi

    for f in "$BK_BW"/*; do
        [[ -f "$f" ]] && cp -p -- "$f" "$stage/data/bandwidth/"
    done
    for f in "$BK_TOK"/*; do
        [[ -f "$f" ]] && cp -p -- "$f" "$stage/data/tokens/"
    done
    for f in "$BK_TOR"/*; do
        [[ -f "$f" ]] && cp -p -- "$f" "$stage/data/torrent/"
    done
    for f in "$BK_PROXY"/*; do
        [[ -f "$f" ]] && cp -p -- "$f" "$stage/data/proxy/"
    done
    : > "$stage/data/ssh-ports.txt"
    for f in "$BK_DROPIN"/csvoidx-*.conf; do
        [[ -f "$f" ]] || continue
        port=${f##*/csvoidx-}; port=${port%.conf}
        [[ "$port" =~ ^[0-9]{1,5}$ ]] && echo "$port" >> "$stage/data/ssh-ports.txt"
    done

    {
        echo "VERSION=1"
        echo "DATE=$(date '+%Y-%m-%d %H:%M:%S')"
        echo "USERS=$n"
        echo "DOMAIN=$(tr -d '\r\n' < /etc/csvoidx/domain.conf 2>/dev/null)"
    } > "$stage/meta"

    out="$BK_DIR/csvoidx-backup-$ts.tar.gz"
    if ! tar -C "$stage" -czf "$out" meta data; then
        rm -rf "$stage"
        return 1
    fi
    rm -rf "$stage"

    if [[ -n "$pass" ]]; then
        if CSVOIDX_BK_PASS="$pass" openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt \
            -in "$out" -out "$out.enc" -pass env:CSVOIDX_BK_PASS; then
            rm -f -- "$out"
            out="$out.enc"
        else
            rm -f -- "$out" "$out.enc"
            return 1
        fi
    fi
    chmod 600 "$out"
    printf '%s\n' "$out"
}

bk_is_encrypted() {
    [[ "$(head -c 8 -- "$1" 2>/dev/null | tr -d '\0')" == "Salted__" ]]
}

# bk_open FILE [passphrase] -> extracts into a new temp dir, prints it
bk_open() {
    local file="$1" pass="${2:-}" work tarball bad listing

    [[ -f "$file" ]] || { echo "File not found: $file" >&2; return 1; }
    work=$(mktemp -d) || return 1
    chmod 700 "$work"
    tarball="$file"

    if bk_is_encrypted "$file"; then
        if [[ -z "$pass" ]]; then
            echo "This backup is password protected." >&2
            rm -rf "$work"; return 2
        fi
        tarball="$work/plain.tar.gz"
        if ! CSVOIDX_BK_PASS="$pass" openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 \
            -in "$file" -out "$tarball" -pass env:CSVOIDX_BK_PASS 2>/dev/null; then
            echo "Wrong password or damaged file." >&2
            rm -rf "$work"; return 3
        fi
    fi

    # only plain files and folders inside meta/ and data/ are accepted
    listing=$(tar -tzf "$tarball" 2>/dev/null)
    if [[ -z "$listing" ]] || grep -qvE '^(meta|data)(/|$)' <<< "$listing"; then
        echo "This is not a valid CSVOIDX backup." >&2
        rm -rf "$work"; return 4
    fi
    if grep -qE '(^/|(^|/)\.\.(/|$))' <<< "$listing"; then
        echo "Unsafe paths in backup." >&2
        rm -rf "$work"; return 4
    fi
    bad=$(tar -tvzf "$tarball" 2>/dev/null | awk '$1 !~ /^[-d]/ {print "x"; exit}')
    if [[ -n "$bad" ]]; then
        echo "Backup contains links or special files. Refused." >&2
        rm -rf "$work"; return 4
    fi

    mkdir "$work/x"
    if ! tar -xzf "$tarball" -C "$work/x" --no-same-owner --no-same-permissions; then
        echo "Could not read the backup." >&2
        rm -rf "$work"; return 4
    fi
    if ! grep -qx 'VERSION=1' "$work/x/meta" 2>/dev/null; then
        echo "Unsupported or invalid backup (no VERSION=1)." >&2
        rm -rf "$work"; return 4
    fi
    printf '%s\n' "$work"
}

bk_meta() {
    grep -m1 "^$2=" "$1/x/meta" 2>/dev/null | cut -d= -f2-
}

bk_first_line() {
    head -n1 -- "$1" 2>/dev/null | tr -d '\r' | cut -c1-80
}

# bk_restore WORKDIR   (WORKDIR from bk_open)
bk_restore() {
    local work="$1" x="$1/x" u uid sh hash exp f name ext val tok port mode
    local created=0 updated=0 skipped=0 files=0
    declare -A ok

    mkdir -p /var/lib/csvoidx-manager /var/lib/csvoidx/{bandwidth,tokens,torrent}
    touch "$REGISTRY"
    chmod 700 /var/lib/csvoidx/bandwidth /var/lib/csvoidx/tokens /var/lib/csvoidx/torrent

    echo "[1/5] Users"
    while IFS=$'\t' read -r u uid sh hash exp; do
        [[ "$u" =~ $BK_USER_RE && "$u" != "root" && "$u" != "nobody" ]] || { skipped=$((skipped + 1)); continue; }
        [[ "$uid" =~ ^[0-9]{4,9}$ ]] && (( uid >= 1000 )) || { skipped=$((skipped + 1)); continue; }
        [[ "$hash" =~ $BK_HASH_RE ]] || { echo "  skip $u (bad password data)"; skipped=$((skipped + 1)); continue; }
        [[ -z "$exp" || "$exp" =~ ^[0-9]{1,6}$ ]] || { skipped=$((skipped + 1)); continue; }
        grep -qxF -- "$sh" /etc/shells 2>/dev/null || sh=/bin/bash

        if id "$u" &>/dev/null; then
            if (( $(id -u "$u") < 1000 )) || ! is_managed_user "$u"; then
                echo "  skip $u (already exists and is not managed by CSVOIDX)"
                skipped=$((skipped + 1)); continue
            fi
            updated=$((updated + 1))
        else
            if [[ -z "$(getent passwd "$uid")" ]] && useradd -m -s "$sh" -u "$uid" "$u" 2>/dev/null; then
                :
            elif ! useradd -m -s "$sh" "$u" 2>/dev/null; then
                echo "  FAILED to create $u"; skipped=$((skipped + 1)); continue
            fi
            created=$((created + 1))
        fi

        usermod -p "$hash" "$u" || { echo "  FAILED password for $u"; continue; }
        if [[ -n "$exp" ]]; then
            chage -E "$(date -u -d "1970-01-01 +$exp days" +%F)" "$u"
        else
            chage -E -1 "$u"
        fi
        register_user "$u"
        ok["$u"]=1
    done < "$x/data/users.tsv"
    echo "  created: $created, updated: $updated, skipped: $skipped"

    echo "[2/5] Limits and usage"
    for f in "$x"/data/bandwidth/*; do
        [[ -f "$f" && ! -L "$f" ]] || continue
        name=${f##*/}; ext=${name##*.}; name=${name%.*}
        [[ -n "${ok[$name]:-}" ]] || continue
        val=$(bk_first_line "$f")
        case "$ext" in
            limit|used|devices) [[ "$val" =~ ^[0-9]{1,18}$ ]] || continue ;;
            disabled) val=${val//[^0-9: -]/} ;;
            *) continue ;;
        esac
        printf '%s\n' "$val" > "/var/lib/csvoidx/bandwidth/$name.$ext"
        chmod 600 "/var/lib/csvoidx/bandwidth/$name.$ext"
        files=$((files + 1))
    done
    for f in "$x"/data/tokens/*; do
        [[ -f "$f" && ! -L "$f" ]] || continue
        name=${f##*/}
        [[ -n "${ok[$name]:-}" ]] || continue
        tok=$(bk_first_line "$f")
        [[ "$tok" =~ ^[0-9a-f]{24}$ ]] || continue
        printf '%s\n' "$tok" > "/var/lib/csvoidx/tokens/$name"
        chmod 600 "/var/lib/csvoidx/tokens/$name"
    done
    echo "  limit files restored: $files (usage links keep the same address)"

    echo "[3/5] Torrent block"
    for f in "$x"/data/torrent/*; do
        [[ -f "$f" && ! -L "$f" ]] || continue
        name=${f##*/}
        [[ -n "${ok[$name]:-}" ]] || continue
        mode=$(bk_first_line "$f")
        [[ "$mode" == "standard" || "$mode" == "strict" ]] || continue
        printf '%s\n' "$mode" > "/var/lib/csvoidx/torrent/$name"
        chmod 600 "/var/lib/csvoidx/torrent/$name"
    done
    [[ -x /opt/csvoidx-manager/torrent-apply.sh ]] && bash /opt/csvoidx-manager/torrent-apply.sh >/dev/null 2>&1

    if [[ "${CSVOIDX_NO_PORTS:-0}" == "1" ]]; then
        echo "[4/5] Proxy ports: skipped"
        echo "[5/5] SSH ports: skipped"
        rm -rf "$work"
        return 0
    fi

    echo "[4/5] Proxy ports"
    source /opt/csvoidx-manager/modules/http-proxy-manager.sh
    for f in "$x"/data/proxy/*; do
        [[ -f "$f" && ! -L "$f" ]] || continue
        port=${f##*/}
        [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && (( port <= 65535 )) || continue
        mode=$(bk_first_line "$f")
        [[ "$mode" == "http" || "$mode" == "tls" ]] || continue
        activate_port "$port" "$mode" <<< "yes"
    done

    echo "[5/5] Extra SSH ports"
    source /opt/csvoidx-manager/modules/ssh-extra-port.sh
    while IFS= read -r port; do
        [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && (( port <= 65535 )) || continue
        add_ssh_port <<< "$port"
    done < "$x/data/ssh-ports.txt"

    rm -rf "$work"
}

# ---------- Telegram ----------
TG_CONF="/etc/csvoidx/telegram.conf"
TG_PY="/opt/csvoidx-manager/telegram.py"

tg_get() {
    grep -m1 "^$1=" "$TG_CONF" 2>/dev/null | cut -d= -f2-
}

tg_configured() {
    [[ -n "$(tg_get TOKEN)" && -n "$(tg_get CHAT)" ]]
}

# tg_run TOKEN CHAT args...
tg_run() {
    local token="$1" chat="$2"; shift 2
    CSVOIDX_TG_TOKEN="$token" CSVOIDX_TG_CHAT="$chat" python3 -I "$TG_PY" "$@"
}

tg_send_file() {
    tg_run "$(tg_get TOKEN)" "$(tg_get CHAT)" send "$1" "CSVOIDX backup $(date '+%Y-%m-%d %H:%M')"
}
