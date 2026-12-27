#!/usr/bin/env bash
# Deletes trial accounts whose time is over. Run every minute by csvoidx-trial.timer.
#   trial-reaper.sh                 delete expired trials
#   trial-reaper.sh install-timer   create and start the timer

BASE="${CSVOIDX_BASE:-/opt/csvoidx-manager}"
TRIAL_DIR="${CSVOIDX_TRIAL_DIR:-/var/lib/csvoidx/trials}"

install_timer() {
    cat > /etc/systemd/system/csvoidx-trial.service <<UNIT
[Unit]
Description=CSVOIDX delete expired trial accounts

[Service]
Type=oneshot
ExecStart=/bin/bash $BASE/trial-reaper.sh
UNIT
    cat > /etc/systemd/system/csvoidx-trial.timer <<UNIT
[Unit]
Description=CSVOIDX trial account cleanup (every minute)

[Timer]
OnBootSec=1min
OnUnitActiveSec=1min
AccuracySec=10s

[Install]
WantedBy=timers.target
UNIT
    systemctl daemon-reload
    systemctl enable --now csvoidx-trial.timer
}

if [[ "${1:-}" == "install-timer" ]]; then
    install_timer
    exit $?
fi

[[ $EUID -eq 0 ]] || exit 1
source "$BASE/modules/user-create-lib.sh"

now=$(date +%s)
for f in "$TRIAL_DIR"/*; do
    [[ -f "$f" ]] || continue
    user=${f##*/}
    [[ "$user" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || continue
    end=$(cat "$f" 2>/dev/null)
    [[ "$end" =~ ^[0-9]+$ ]] || continue
    (( now >= end )) || continue
    if ! id "$user" &>/dev/null; then
        rm -f -- "$f"            # account is already gone
        continue
    fi
    if csvoidx_purge_user "$user"; then
        rm -f -- "$f"
        echo "trial $user deleted"
    else
        echo "trial $user: could not delete" >&2
    fi
done
exit 0
