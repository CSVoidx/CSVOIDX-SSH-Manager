#!/usr/bin/env bash
# Menu 18 (backup) and menu 19 (restore).

source /opt/csvoidx-manager/modules/backup-lib.sh

BK_TIMER_UNITS="/etc/systemd/system"

bk_ask_pass() {
    local p1 p2
    read -rsp "Backup password (recommended, empty = no password): " p1; echo >&2
    if [[ -n "$p1" ]]; then
        read -rsp "Repeat password: " p2; echo >&2
        [[ "$p1" == "$p2" ]] || { echo "Passwords do not match." >&2; return 1; }
        if (( ${#p1} < 6 )); then echo "Use at least 6 characters." >&2; return 1; fi
    fi
    printf '%s' "$p1"
}

bk_latest() {
    ls -1t "$BK_DIR"/csvoidx-backup-*.tar.gz* 2>/dev/null | head -n1
}

bk_list() {
    local f n=0
    echo "Backups in $BK_DIR:"
    for f in $(ls -1t "$BK_DIR"/csvoidx-backup-*.tar.gz* 2>/dev/null); do
        printf "  %s  (%s)\n" "${f##*/}" "$(du -h "$f" | cut -f1)"
        n=$((n + 1))
    done
    (( n )) || echo "  none yet"
}

bk_download_help() {
    local file="$1" ip
    ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    echo
    echo "Keep this file safe: it holds your users' password hashes."
    echo "Download it to your PC:"
    echo "  - SFTP app (WinSCP / Termius / FileZilla): open  $BK_DIR"
    echo "  - or on your PC:  scp root@${ip:-VPS_IP}:$file ."
    echo "  - or send it to Telegram (menu 18 -> option 2)"
}

bk_tg_setup() {
    local token chat bot

    echo "1) In Telegram open @BotFather, send /newbot and copy the bot token."
    echo "2) Open your new bot and press Start / send it any message."
    echo
    read -rp "Bot token: " token
    [[ "$token" =~ ^[0-9]{6,12}:[A-Za-z0-9_-]{30,60}$ ]] || { echo "That does not look like a bot token."; return 1; }

    bot=$(tg_run "$token" "" test) || { echo "Telegram rejected this token."; return 1; }
    echo "Bot found: @$bot"
    read -rp "Now send any message to @$bot, then press Enter... " _
    chat=$(tg_run "$token" "" chatid) || { echo "Could not find your chat. Send a message to the bot and try again."; return 1; }
    [[ "$chat" =~ ^-?[0-9]+$ ]] || { echo "Invalid chat id."; return 1; }

    mkdir -p /etc/csvoidx
    ( umask 077; printf 'TOKEN=%s\nCHAT=%s\n' "$token" "$chat" > "$TG_CONF" )
    chmod 600 "$TG_CONF"
    echo "Saved. Chat id: $chat"
    tg_run "$token" "$chat" msg "CSVOIDX backups will arrive here." >/dev/null 2>&1 || true
}

bk_timer_on() {
    local pass
    tg_configured || { echo "Set up Telegram first (option 3)."; return 1; }
    echo "Daily backups are sent to your Telegram at 03:30 (server time)."
    pass=$(bk_ask_pass) || return 1
    if [[ -n "$pass" ]]; then
        ( umask 077; printf '%s' "$pass" > /etc/csvoidx/backup.pass )
        chmod 600 /etc/csvoidx/backup.pass
        echo "Auto backups will be password protected (remember the password!)."
    else
        rm -f /etc/csvoidx/backup.pass
        echo "Auto backups will NOT be password protected."
    fi
    cat > "$BK_TIMER_UNITS/csvoidx-backup.service" <<UNIT
[Unit]
Description=CSVOIDX daily backup to Telegram

[Service]
Type=oneshot
ExecStart=/bin/bash /opt/csvoidx-manager/backup.sh auto
UNIT
    cat > "$BK_TIMER_UNITS/csvoidx-backup.timer" <<UNIT
[Unit]
Description=CSVOIDX daily backup timer

[Timer]
OnCalendar=*-*-* 03:30:00
Persistent=true

[Install]
WantedBy=timers.target
UNIT
    systemctl daemon-reload
    systemctl enable --now csvoidx-backup.timer && echo "Daily auto backup is ON."
}

bk_timer_off() {
    systemctl disable --now csvoidx-backup.timer 2>/dev/null
    rm -f /etc/csvoidx/backup.pass
    echo "Daily auto backup is OFF."
}

backup_menu() {
    local choice file pass status ans

    while true; do
        if systemctl is-enabled --quiet csvoidx-backup.timer 2>/dev/null; then status="ON"; else status="OFF"; fi
        echo
        printf '\033[1;36m'; echo "========== CSVOIDX BACKUP =========="; printf '\033[0m'
        bk_list
        echo
        echo "[1] Create backup now"
        echo "[2] Send latest backup to Telegram"
        echo "[3] Telegram setup (bot token)"
        echo "[4] Daily auto backup to Telegram   (now: $status)"
        echo "[0] Back"
        echo
        read -rp "Select option: " choice

        case "$choice" in
            1)
                pass=$(bk_ask_pass) || continue
                if file=$(bk_create "$pass"); then
                    echo "Backup created: $file"
                    if tg_configured; then
                        read -rp "Send it to Telegram now? (yes/no): " ans
                        [[ "$ans" == "yes" ]] && tg_send_file "$file"
                    else
                        bk_download_help "$file"
                    fi
                else
                    echo "Backup failed."
                fi
                ;;
            2)
                file=$(bk_latest)
                [[ -n "$file" ]] || { echo "Create a backup first (option 1)."; continue; }
                tg_configured || { echo "Set up Telegram first (option 3)."; continue; }
                tg_send_file "$file" && echo "Sent: ${file##*/}"
                ;;
            3) bk_tg_setup ;;
            4)
                if [[ "$status" == "ON" ]]; then bk_timer_off; else bk_timer_on; fi
                ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}

# ---------- restore ----------
bk_restore_file() {
    local file="$1" pass="" work rc ans users domain now_domain

    [[ -f "$file" ]] || { echo "File not found."; return 1; }
    if bk_is_encrypted "$file"; then
        read -rsp "Backup password: " pass; echo
    fi
    work=$(bk_open "$file" "$pass"); rc=$?
    (( rc == 0 )) || return 1

    users=$(bk_meta "$work" USERS); domain=$(bk_meta "$work" DOMAIN)
    now_domain=$(tr -d '\r\n' < /etc/csvoidx/domain.conf 2>/dev/null)
    echo
    echo "Backup date : $(bk_meta "$work" DATE)"
    echo "Users       : $users"
    echo "Old domain  : ${domain:-unknown}"
    echo "This VPS    : ${now_domain:-unknown}"
    if [[ -n "$domain" && "$domain" != "$now_domain" ]]; then
        echo "NOTE: the domain is different. Usage links will use the new domain."
        echo "      Point your domain DNS to this VPS if clients use it."
    fi
    echo
    echo "Existing CSVOIDX users with the same name will get the backup's"
    echo "password, expiry and limits."
    read -rp "Type RESTORE to continue: " ans
    if [[ "$ans" != "RESTORE" ]]; then
        echo "Cancelled."
        rm -rf "$work"
        return 0
    fi
    echo
    bk_restore "$work"
    systemctl restart csvoidx-accounting 2>/dev/null
    echo
    echo "RESTORE FINISHED. Check with menu 7 (users) and menu 10 (bandwidth)."
}

restore_menu() {
    local choice f path token tmp dest ans info n i
    local -a found

    while true; do
        found=()
        for f in $(ls -1t "$BK_DIR"/csvoidx-backup-*.tar.gz* /root/csvoidx-backup-*.tar.gz* 2>/dev/null | sort -u); do
            found+=("$f")
        done
        echo
        printf '\033[1;36m'; echo "========== CSVOIDX RESTORE =========="; printf '\033[0m'
        echo "Use this on a NEW VPS after installing CSVOIDX."
        echo
        if (( ${#found[@]} )); then
            echo "Backups found on this VPS:"
            i=0
            for f in "${found[@]}"; do i=$((i + 1)); printf "  %d) %s\n" "$i" "$f"; done
        else
            echo "No backup file found on this VPS yet."
        fi
        echo
        echo "[1] Restore from a file on this VPS"
        echo "[2] Download backup from Telegram"
        echo "[3] How to get the file onto this VPS"
        echo "[0] Back"
        echo
        read -rp "Select option: " choice

        case "$choice" in
            1)
                read -rp "Number from the list, or full file path: " path
                if [[ "$path" =~ ^[0-9]+$ ]] && (( path >= 1 && path <= ${#found[@]} )); then
                    path="${found[$((path - 1))]}"
                fi
                bk_restore_file "$path"
                ;;
            2)
                echo "On your phone/PC, send the csvoidx-backup file to YOUR bot (the same bot you set up)."
                read -rp "Bot token: " token
                [[ "$token" =~ ^[0-9]{6,12}:[A-Za-z0-9_-]{30,60}$ ]] || { echo "That does not look like a bot token."; continue; }
                read -rp "Press Enter after you sent the file to the bot... " _
                mkdir -p "$BK_DIR"; chmod 700 "$BK_DIR"
                tmp=$(mktemp -d)
                if info=$(tg_run "$token" "" fetch "$tmp/dl" 2>"$tmp/info"); then
                    echo "Found: $info"
                    echo "Sent by: $(python3 -I -c 'import json,sys;d=json.loads(sys.stdin.read());print(d.get("from_name"),"id",d.get("from_id"))' < "$tmp/info" 2>/dev/null)"
                    read -rp "Is this your own Telegram account? (yes/no): " ans
                    if [[ "$ans" == "yes" ]]; then
                        dest="$BK_DIR/$info"
                        mv -- "$tmp/dl" "$dest" && chmod 600 "$dest"
                        rm -rf "$tmp"
                        bk_restore_file "$dest"
                    else
                        echo "Cancelled. Nothing was restored."
                        rm -rf "$tmp"
                    fi
                else
                    cat "$tmp/info" 2>/dev/null
                    rm -rf "$tmp"
                fi
                ;;
            3)
                echo
                echo "Upload the csvoidx-backup-....tar.gz (or .enc) file to /root on this VPS:"
                echo "  - SFTP app (WinSCP / Termius / FileZilla): drag it into /root"
                echo "  - or on your PC:  scp csvoidx-backup-*.tar.gz* root@THIS_VPS_IP:/root/"
                echo "Then choose option 1."
                ;;
            0) return 0 ;;
            *) echo "Invalid option." ;;
        esac
    done
}
