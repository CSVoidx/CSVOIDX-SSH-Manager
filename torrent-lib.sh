#!/usr/bin/env bash
# Helpers for the per-user torrent block (rules are built by torrent-apply.sh).

TORRENT_DIR="/var/lib/csvoidx/torrent"
TORRENT_APPLY="/opt/csvoidx-manager/torrent-apply.sh"

torrent_mode() {
    local m
    m=$(tr -d '\r\n' < "$TORRENT_DIR/$1" 2>/dev/null)
    [[ "$m" == "strict" || "$m" == "standard" ]] && printf '%s\n' "$m"
}

torrent_apply() {
    bash "$TORRENT_APPLY"
}

# torrent_set user standard|strict
torrent_set() {
    mkdir -p "$TORRENT_DIR" && chmod 700 "$TORRENT_DIR"
    printf '%s\n' "$2" > "$TORRENT_DIR/$1"
    chmod 600 "$TORRENT_DIR/$1"
    torrent_apply
}

torrent_clear() {
    rm -f -- "$TORRENT_DIR/$1"
    torrent_apply
}

torrent_label() {
    case "$(torrent_mode "$1")" in
        strict)   echo "BLOCKED (strict)" ;;
        standard) echo "BLOCKED (standard)" ;;
        *)        echo "allowed" ;;
    esac
}
