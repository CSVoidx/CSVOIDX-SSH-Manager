#!/usr/bin/env bash
# Menu 16: the text every client sees before login (HTTP Injector, NetMod, ...).

BANNER_FILE="${CSVOIDX_BANNER_FILE:-/etc/ssh/csvoidx-banner.txt}"
BANNER_DROPIN="${CSVOIDX_BANNER_DROPIN:-/etc/ssh/sshd_config.d/00-csvoidx-banner.conf}"

banner_enabled() {
    [[ -f "$BANNER_DROPIN" ]]
}

banner_reload() {
    # ssh.socket starts a new sshd per connection, so new logins read the file at once.
    systemctl reload ssh >/dev/null 2>&1 || systemctl reload sshd >/dev/null 2>&1 || true
}

# banner_apply  - install the drop-in, test the config, roll back on error
banner_apply() {
    mkdir -p "$(dirname "$BANNER_DROPIN")"
    chmod 644 "$BANNER_FILE"
    printf 'Banner %s\n' "$BANNER_FILE" > "$BANNER_DROPIN"
    chmod 644 "$BANNER_DROPIN"
    if command -v sshd >/dev/null 2>&1 && ! sshd -t 2>/dev/null; then
        rm -f -- "${BANNER_DROPIN:?}"
        echo "SSH config test failed, banner NOT enabled (nothing was changed)."
        return 1
    fi
    banner_reload
    echo "Banner enabled. New connections will show it."
}

banner_save_text() {   # reads text from stdin into the banner file
    local tmp
    tmp=$(mktemp) || return 1
    head -c 4000 > "$tmp"
    install -m 644 "$tmp" "$BANNER_FILE"
    rm -f -- "${tmp:?}"
}

banner_template() {
    local brand contact line1 line2
    read -rp "Your brand / name (e.g. CS MASTER VPN): " brand
    brand=${brand:-CSVOIDX SSH}
    read -rp "Contact line (e.g. Telegram @yourname, empty = none): " contact

    case "$1" in
        simple)
            {
                echo "================================"
                echo "  $brand"
                [[ -n "$contact" ]] && echo "  Contact: $contact"
                echo "  No torrent, no spam, no illegal use."
                echo "================================"
            } | banner_save_text
            ;;
        premium)
            {
                echo "╔══════════════════════════════╗"
                printf '║ %-28s ║\n' "${brand:0:28}"
                echo "╠══════════════════════════════╣"
                printf '║ %-28s ║\n' "!! NO TORRENT / P2P"
                printf '║ %-28s ║\n' "!! NO SHARING ACCOUNTS"
                printf '║ %-28s ║\n' "!! NO ILLEGAL ACTIVITY"
                echo "╠══════════════════════════════╣"
                [[ -n "$contact" ]] && printf '║ %-28s ║\n' "${contact:0:28}"
                echo "╚══════════════════════════════╝"
            } | banner_save_text
            ;;
        html)
            {
                echo "<br><font color=\"#00e5ff\"><b>$brand</b></font>"
                echo "<br><font color=\"#ff5252\">No torrent / No sharing / No illegal use</font>"
                [[ -n "$contact" ]] && echo "<br><font color=\"#69f0ae\">Contact: $contact</font>"
                echo "<br>"
            } | banner_save_text
            ;;
    esac
}

banner_custom() {
    local tmp line n=0
    tmp=$(mktemp) || return 1
    echo "Type your banner text. Finish with a line containing only END"
    echo "(HTML like <font color=\"red\">text</font> works in HTTP Injector)."
    while IFS= read -r line; do
        [[ "$line" == "END" ]] && break
        printf '%s\n' "$line" >> "$tmp"
        n=$((n + 1))
        (( n >= 40 )) && { echo "Maximum 40 lines reached."; break; }
    done
    if (( n == 0 )); then
        rm -f -- "${tmp:?}"
        echo "Empty text, nothing changed."
        return 1
    fi
    banner_save_text < "$tmp"
    rm -f -- "${tmp:?}"
}

banner_preview() {
    echo
    echo "---------- current banner ----------"
    if [[ -f "$BANNER_FILE" ]]; then cat "$BANNER_FILE"; else echo "(no banner text saved yet)"; fi
    echo "------------------------------------"
    if banner_enabled; then echo "Status: ENABLED"; else echo "Status: DISABLED"; fi
}

banner_disable() {
    if banner_enabled; then
        rm -f -- "${BANNER_DROPIN:?}"
        banner_reload
        echo "Banner disabled (the text file is kept)."
    else
        echo "Banner is already disabled."
    fi
}

ssh_banner_menu() {
    local opt
    while true; do
        banner_preview
        echo
        echo "========== SSH BANNER =========="
        echo " [1] Template: simple text"
        echo " [2] Template: premium box"
        echo " [3] Template: colored (HTML, for HTTP Injector)"
        echo " [4] Write my own text"
        echo " [5] Enable banner"
        echo " [6] Disable banner"
        echo " [0] Back"
        read -rp "Select option: " opt
        case "$opt" in
            1) banner_template simple && banner_apply ;;
            2) banner_template premium && banner_apply ;;
            3) banner_template html && banner_apply ;;
            4) banner_custom && banner_apply ;;
            5)
                if [[ -s "$BANNER_FILE" ]]; then banner_apply; else echo "Save some text first (options 1-4)."; fi
                ;;
            6) banner_disable ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
