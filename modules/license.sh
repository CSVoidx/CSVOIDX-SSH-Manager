#!/usr/bin/env bash
# License gate and menu. Without /etc/csvoidx/license.conf (owner install) everything is allowed.

LICENSE_CLIENT=/opt/csvoidx-manager/license-client.py

license_state() {
    python3 -I "$LICENSE_CLIENT" status 2>/dev/null | awk '{print $1}'
}

# Shown in the main menu header.
license_line() {
    [[ -f /etc/csvoidx/license.conf ]] || return 0
    local out state days max
    out=$(python3 -I "$LICENSE_CLIENT" status 2>/dev/null) || true
    read -r state days max <<<"$out"
    case "$state" in
        ACTIVE)     echo -e "License: ${GREEN}ACTIVE${RESET} - ${days} day(s) left, ${max} VPS allowed" ;;
        GRACE)      echo -e "License: ${YELLOW}EXPIRED (grace period)${RESET} - renew now" ;;
        UNVERIFIED) echo -e "License: ${YELLOW}NOT VERIFIED${RESET} - check internet (menu 24)" ;;
        EXPIRED)    echo -e "License: ${RED}EXPIRED${RESET} - contact the seller" ;;
        REVOKED)    echo -e "License: ${RED}REVOKED${RESET} - contact the seller" ;;
        *)          echo -e "License: ${RED}INVALID${RESET} - re-run the installer command" ;;
    esac
}

# Used before create / renew / trial / bulk. Existing users are never touched.
license_require() {
    [[ -f /etc/csvoidx/license.conf ]] && ! python3 -I "$LICENSE_CLIENT" status >/dev/null 2>&1 || return 0
    echo
    echo -e "${RED}[BLOCKED]${RESET} $(python3 -I "$LICENSE_CLIENT" info 2>/dev/null | head -1)"
    echo "Your existing users keep working. Fix the license (menu 24) to create or renew users."
    return 1
}

license_menu() {
    echo
    if [[ ! -f /etc/csvoidx/license.conf ]]; then
        echo "No license on this server (owner install)."
        return
    fi
    python3 -I "$LICENSE_CLIENT" info
    echo
    echo " [1] Check license now"
    echo " [2] Update script to the latest version"
    echo " [0] Back"
    read -rp "Select: " c
    case "$c" in
        1) python3 -I "$LICENSE_CLIENT" check ;;
        2) python3 -I "$LICENSE_CLIENT" update ;;
    esac
}
