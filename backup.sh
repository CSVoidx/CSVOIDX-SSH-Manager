#!/usr/bin/env bash
# CLI used by the daily timer:  backup.sh auto
source /opt/csvoidx-manager/modules/backup-lib.sh

case "${1:-}" in
    auto)
        pass=""
        [[ -s /etc/csvoidx/backup.pass ]] && pass=$(cat /etc/csvoidx/backup.pass)
        file=$(bk_create "$pass") || { echo "backup failed"; exit 1; }
        tg_configured && tg_send_file "$file"
        # keep the newest 7 backups
        ls -1t "$BK_DIR"/csvoidx-backup-*.tar.gz* 2>/dev/null | tail -n +8 | xargs -r rm -f --
        echo "backup done: $file"
        ;;
    *)
        echo "usage: backup.sh auto"
        exit 2
        ;;
esac
