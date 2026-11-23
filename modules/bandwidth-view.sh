#!/usr/bin/env bash

view_user_bandwidth() {
    local dir="/var/lib/csvoidx/bandwidth"
    local file username limit

    echo
    printf '\033[1;36m'
    echo "=============================================="
    echo "          CSVOIDX USER BANDWIDTH"
    echo "=============================================="
    printf '\033[0m'

    printf "%-20s %-18s\n" "USERNAME" "BANDWIDTH LIMIT"
    echo "----------------------------------------------"

    if [[ ! -d "$dir" ]]; then
        echo "No bandwidth records found."
        return
    fi

    local found=0

    for file in "$dir"/*.limit; do
        [[ -f "$file" ]] || continue

        username=$(basename "$file" .limit)
        limit=$(cat "$file")

        if [[ "$limit" == "0" ]]; then
            limit="UNLIMITED"
        else
            limit="${limit} GB"
        fi

        printf "%-20s %-18s\n" "$username" "$limit"
        found=1
    done

    if [[ "$found" == "0" ]]; then
        echo "No bandwidth records found."
    fi
}
