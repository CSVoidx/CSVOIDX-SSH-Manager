#!/usr/bin/env bash
# Rebuilds the per-user torrent block rules from /var/lib/csvoidx/torrent/<user>
# (file content: standard | strict). Only listed users are affected.
# Traffic of an SSH user leaves the server from that user's own sshd process,
# so the firewall can match it by user id (-m owner).
set -u

DIR="${CSVOIDX_TORRENT_DIR:-/var/lib/csvoidx/torrent}"
CHAIN="CSVOIDX_TORRENT"
TOOLS="${CSVOIDX_IPT_CMDS:-iptables ip6tables}"

# BitTorrent protocol / tracker / DHT signatures seen in clear text
BT_STRINGS=("BitTorrent protocol" "info_hash" "peer_id=" "get_peers" "find_node"
            "announce_peer" "announce.php?passkey=" "/announce?" ".torrent" "magnet:?xt="
            "d1:ad2:id20:" "d1:rd2:id20:")
# Tracker / torrent site names inside DNS lookups
DNS_STRINGS=("torrent" "tracker" "bittorrent" "piratebay" "1337x")
STRICT_TCP="53,80,443,853,8080,8443"
STRICT_UDP="53,443"

for m in xt_owner xt_string xt_conntrack xt_multiport; do modprobe -q "$m" 2>/dev/null; done

string_supported() {
    local ipt="$1" ok=1
    "$ipt" -w -N CSVOIDX_TEST 2>/dev/null
    "$ipt" -w -F CSVOIDX_TEST 2>/dev/null
    "$ipt" -w -A CSVOIDX_TEST -m owner --uid-owner 0 -p tcp -m string --string "x" --algo bm -j DROP 2>/dev/null && ok=0
    "$ipt" -w -F CSVOIDX_TEST 2>/dev/null
    "$ipt" -w -X CSVOIDX_TEST 2>/dev/null
    return $ok
}

add_rules() {
    local ipt="$1" uid="$2" mode="$3" s
    for s in "${BT_STRINGS[@]}"; do
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -p tcp -m string --string "$s" --algo bm \
            -j REJECT --reject-with tcp-reset
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -p udp -m string --string "$s" --algo bm -j DROP
    done
    for s in "${DNS_STRINGS[@]}"; do
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -p udp --dport 53 -m string --string "$s" --algo bm -j DROP
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -p tcp --dport 53 -m string --string "$s" --algo bm \
            -j REJECT --reject-with tcp-reset
    done
    if [[ "$mode" == "strict" ]]; then
        # Only web + DNS ports may be opened by this user, everything else is refused.
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -o lo -j RETURN
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -p tcp -m conntrack --ctstate NEW \
            -m multiport --dports "$STRICT_TCP" -j RETURN
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -p tcp -m conntrack --ctstate NEW \
            -j REJECT --reject-with tcp-reset
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -p udp -m conntrack --ctstate NEW \
            -m multiport --dports "$STRICT_UDP" -j RETURN
        "$ipt" -w -A "$CHAIN" -m owner --uid-owner "$uid" -p udp -m conntrack --ctstate NEW -j DROP
    fi
}

apply_tool() {
    local ipt="$1" f user uid mode count=0 rc=0
    command -v "$ipt" >/dev/null 2>&1 || return 0

    "$ipt" -w -N "$CHAIN" 2>/dev/null
    "$ipt" -w -F "$CHAIN"

    for f in "$DIR"/*; do
        [[ -f "$f" ]] || continue
        user=${f##*/}
        [[ "$user" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || continue
        if ! uid=$(id -u "$user" 2>/dev/null); then
            rm -f -- "$f"          # user was deleted
            continue
        fi
        (( uid >= 1000 )) || continue
        mode=$(tr -d '\r\n' < "$f")
        [[ "$mode" == "strict" ]] || mode="standard"
        add_rules "$ipt" "$uid" "$mode"
        count=$((count + 1))
    done

    if (( count > 0 )); then
        "$ipt" -w -C OUTPUT -j "$CHAIN" 2>/dev/null || "$ipt" -w -I OUTPUT 1 -j "$CHAIN"
    else
        while "$ipt" -w -D OUTPUT -j "$CHAIN" 2>/dev/null; do :; done
        "$ipt" -w -F "$CHAIN" 2>/dev/null
        "$ipt" -w -X "$CHAIN" 2>/dev/null
    fi
    return $rc
}

mkdir -p "$DIR"
rc=0
for tool in $TOOLS; do
    command -v "$tool" >/dev/null 2>&1 || continue
    if [[ "$tool" == "${TOOLS%% *}" ]] && ! string_supported "$tool"; then
        echo "WARNING: this VPS kernel does not support the firewall string match."
        echo "         Standard torrent blocking cannot work here; use the Strict mode."
        rc=3
    fi
    apply_tool "$tool"
done
exit $rc
