#!/usr/bin/env bash
# Menu 17: scheduled automatic reboot (systemd timer).

RB_UNITS="${CSVOIDX_UNIT_DIR:-/etc/systemd/system}"
RB_FLAG="/etc/csvoidx/reboot.backup"
RB_SCRIPT="/opt/csvoidx-manager/reboot-task.sh"

rb_enabled() {
    systemctl is-enabled --quiet csvoidx-reboot.timer 2>/dev/null
}

rb_install() {   # rb_install "<OnCalendar value>"
    local cal="$1"
    if command -v systemd-analyze >/dev/null 2>&1 && ! systemd-analyze calendar "$cal" >/dev/null 2>&1; then
        echo "That schedule is not valid."
        return 1
    fi
    cat > "$RB_UNITS/csvoidx-reboot.service" <<UNIT
[Unit]
Description=CSVOIDX scheduled reboot

[Service]
Type=oneshot
ExecStart=/bin/bash $RB_SCRIPT
UNIT
    cat > "$RB_UNITS/csvoidx-reboot.timer" <<UNIT
[Unit]
Description=CSVOIDX scheduled reboot timer

[Timer]
OnCalendar=$cal
Persistent=false
AccuracySec=10s

[Install]
WantedBy=timers.target
UNIT
    systemctl daemon-reload
    systemctl enable csvoidx-reboot.timer >/dev/null 2>&1
    systemctl restart csvoidx-reboot.timer
    echo "Auto-reboot set: $cal"
    systemctl list-timers csvoidx-reboot.timer --no-pager 2>/dev/null | head -n 3
}

rb_status() {
    echo
    echo "Server time : $(date '+%Y-%m-%d %H:%M:%S %Z')"
    if rb_enabled; then
        echo "Auto-reboot : ENABLED  ($(grep -m1 '^OnCalendar=' "$RB_UNITS/csvoidx-reboot.timer" 2>/dev/null | cut -d= -f2-))"
        systemctl list-timers csvoidx-reboot.timer --no-pager 2>/dev/null | head -n 3
    else
        echo "Auto-reboot : DISABLED"
    fi
    if [[ -f "$RB_FLAG" ]]; then echo "Backup first: YES (sent before the reboot)"; else echo "Backup first: no"; fi
}

rb_ask_time() {
    local t
    read -rp "Time in SERVER time, 24h HH:MM (e.g. 04:00): " t
    if [[ "$t" =~ ^([01]?[0-9]|2[0-3]):([0-5][0-9])$ ]]; then
        printf '%02d:%s\n' "$((10#${BASH_REMATCH[1]}))" "${BASH_REMATCH[2]}"
        return 0
    fi
    echo "Invalid time." >&2
    return 1
}

auto_reboot_menu() {
    local opt t day n
    while true; do
        rb_status
        echo
        echo "========== AUTO-REBOOT TASK =========="
        echo " [1] Reboot every day at a time"
        echo " [2] Reboot once a week"
        echo " [3] Reboot every N hours"
        echo " [4] Disable auto-reboot"
        echo " [5] Send a backup to Telegram before rebooting (on/off)"
        echo " [6] Reboot the server NOW"
        echo " [0] Back"
        read -rp "Select option: " opt
        case "$opt" in
            1)
                t=$(rb_ask_time) || continue
                rb_install "*-*-* $t:00"
                ;;
            2)
                read -rp "Day (Mon Tue Wed Thu Fri Sat Sun): " day
                [[ "$day" =~ ^(Mon|Tue|Wed|Thu|Fri|Sat|Sun)$ ]] || { echo "Invalid day."; continue; }
                t=$(rb_ask_time) || continue
                rb_install "$day *-*-* $t:00"
                ;;
            3)
                read -rp "Every how many hours (1-23): " n
                [[ "$n" =~ ^[0-9]{1,2}$ ]] && (( 10#$n >= 1 && 10#$n <= 23 )) || { echo "Invalid number."; continue; }
                rb_install "*-*-* 00/$((10#$n)):00:00"
                ;;
            4)
                systemctl disable --now csvoidx-reboot.timer >/dev/null 2>&1
                rm -f -- "${RB_UNITS:?}/csvoidx-reboot.timer" "${RB_UNITS:?}/csvoidx-reboot.service"
                systemctl daemon-reload
                echo "Auto-reboot disabled."
                ;;
            5)
                if [[ -f "$RB_FLAG" ]]; then
                    rm -f -- "${RB_FLAG:?}"
                    echo "Backup before reboot: OFF"
                else
                    mkdir -p /etc/csvoidx
                    : > "$RB_FLAG"
                    echo "Backup before reboot: ON (needs Telegram setup in menu 18 to be sent)"
                fi
                ;;
            6)
                read -rp "Type REBOOT to restart the server now: " t
                if [[ "$t" == "REBOOT" ]]; then
                    echo "Rebooting in 3 seconds..."
                    sleep 3
                    sync
                    systemctl reboot
                else
                    echo "Cancelled."
                fi
                ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
