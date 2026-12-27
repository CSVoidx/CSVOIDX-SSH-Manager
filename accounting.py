#!/usr/bin/env python3
"""CSVOIDX bandwidth accounting.

Every few seconds:
  * reads the established SSH client connections with `ss` (bytes both ways),
  * adds the traffic to /var/lib/csvoidx/bandwidth/<user>.used (bytes),
  * publishes how many connections each user has online (.online),
  * disables (locks + kicks) users that reached their GB limit,
  * publishes a read-only snapshot per user for the public usage page
    (/var/lib/csvoidx/usage/<token>.json, served by usage-server.py).
"""
import glob
import json
import os
import pwd
import re
import secrets
import signal
import subprocess
import sys
import time

BW = os.environ.get("CSVOIDX_BW_DIR", "/var/lib/csvoidx/bandwidth")
DROPIN = os.environ.get("CSVOIDX_DROPIN_DIR", "/etc/systemd/system/ssh.socket.d")
INTERVAL = float(os.environ.get("CSVOIDX_INTERVAL", "5"))
GIB = 1024 ** 3
TOK = os.environ.get("CSVOIDX_TOKEN_DIR", "/var/lib/csvoidx/tokens")
USAGE = os.environ.get("CSVOIDX_USAGE_DIR", "/var/lib/csvoidx/usage")
SHADOW = os.environ.get("CSVOIDX_SHADOW", "/etc/shadow")
STATE = os.path.join(BW, ".state.json")
ONLINE = os.path.join(BW, ".online")
USER_RE = re.compile(r"^[a-z_][a-z0-9_-]{0,31}$")

_ports = {"t": 0.0, "v": {22}}


def log(msg):
    print(msg, flush=True)


def write_atomic(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(text)
    os.chmod(tmp, 0o600)
    os.replace(tmp, path)


def read_int(path, default=0):
    try:
        with open(path) as f:
            return int(f.read().strip())
    except (OSError, ValueError):
        return default


def ssh_ports():
    """Ports the SSH server listens on (cached for a minute)."""
    if time.time() - _ports["t"] < 60:
        return _ports["v"]
    ports = set()
    env = os.environ.get("CSVOIDX_SSH_PORTS")
    if env:
        ports |= {int(p) for p in env.split(",") if p.strip().isdigit()}
    try:
        out = subprocess.run(["sshd", "-T"], capture_output=True, text=True, timeout=10).stdout
        ports |= {int(m) for m in re.findall(r"(?m)^port (\d+)$", out)}
    except (OSError, subprocess.SubprocessError):
        pass
    for conf in glob.glob(os.path.join(DROPIN, "csvoidx-*.conf")):
        try:
            with open(conf) as f:
                ports |= {int(m) for m in re.findall(r"ListenStream=.*?:(\d+)\s*$", f.read(), re.M)}
        except OSError:
            pass
    try:
        out = subprocess.run(["ss", "-tlnpH"], capture_output=True, text=True, timeout=10).stdout
        for line in out.splitlines():
            if '"sshd' in line:
                m = re.search(r":(\d+)\s", line)
                if m:
                    ports.add(int(m.group(1)))
    except (OSError, subprocess.SubprocessError):
        pass
    _ports["v"] = ports or {22}
    _ports["t"] = time.time()
    return _ports["v"]


def uid_of(pid):
    try:
        with open(f"/proc/{pid}/status") as f:
            for line in f:
                if line.startswith("Uid:"):
                    return int(line.split()[1])
    except (OSError, ValueError, IndexError):
        pass
    return None


def user_of(pids):
    """(username, pid of the user-owned sshd process) or (None, None)."""
    for pid in pids:
        uid = uid_of(pid)
        if uid is not None and uid >= 1000:
            try:
                return pwd.getpwuid(uid).pw_name, pid
            except KeyError:
                return None, None
    return None, None


def start_time(pid):
    """Process start time in clock ticks (older connections have smaller values)."""
    try:
        with open(f"/proc/{pid}/stat") as f:
            return int(f.read().rsplit(")", 1)[1].split()[19])
    except (OSError, ValueError, IndexError):
        return 0


def client_connections():
    """[(key, user, total_bytes, pid)] for established client connections of SSH users."""
    out = subprocess.run(["ss", "-tinpH", "state", "established"],
                         capture_output=True, text=True, timeout=15, check=True).stdout
    ports = ssh_ports()
    result, head = [], None
    for line in out.splitlines():
        if not line.strip():
            continue
        if line[0] not in " \t":
            head = line.split()
            if len(head) >= 4 and '"sshd' in line:
                head = (head[-3] if len(head) >= 5 else head[2], head[-2] if len(head) >= 5 else head[3],
                        re.findall(r"pid=(\d+)", line))
            else:
                head = None
            continue
        if head is None:
            continue
        local, peer, pids = head
        head = None
        try:
            lport = int(local.rsplit(":", 1)[1])
        except (IndexError, ValueError):
            continue
        if lport not in ports:
            continue
        acked = re.search(r"bytes_acked:(\d+)", line)
        recv = re.search(r"bytes_received:(\d+)", line)
        user, upid = user_of(pids)
        if not user:
            continue
        total = (int(acked.group(1)) if acked else 0) + (int(recv.group(1)) if recv else 0)
        result.append((f"{local}|{peer}", user, total, upid))
    return result


def is_locked(user):
    out = subprocess.run(["passwd", "-S", user], capture_output=True, text=True).stdout.split()
    return len(out) > 1 and out[1] == "L"


def enforce(user, online):
    flag = os.path.join(BW, f"{user}.disabled")
    changed = False
    if not is_locked(user):
        if subprocess.run(["passwd", "-l", user], capture_output=True).returncode == 0:
            changed = True
    if not os.path.exists(flag):
        write_atomic(flag, time.strftime("%Y-%m-%d %H:%M:%S") + "\n")
        changed = True
    if online.get(user):
        subprocess.run(["pkill", "-KILL", "-u", user], capture_output=True)
        changed = True
    if changed:
        log(f"LIMIT REACHED: {user} disabled and sessions closed")


TOKEN_RE = re.compile(r"^[0-9a-f]{24}$")


def shadow_info():
    """{user: (password_field, expire_day)} from the shadow file."""
    info = {}
    try:
        with open(SHADOW) as f:
            for line in f:
                p = line.rstrip("\n").split(":")
                if len(p) >= 8:
                    exp = int(p[7]) if p[7].isdigit() else None
                    info[p[0]] = (p[1], exp)
    except OSError:
        pass
    return info


def get_token(user):
    path = os.path.join(TOK, user)
    try:
        with open(path) as f:
            tok = f.read().strip()
        if TOKEN_RE.match(tok):
            return tok
    except OSError:
        pass
    tok = secrets.token_hex(12)
    write_atomic(path, tok + "\n")
    return tok


def publish(online):
    """Write one public JSON snapshot per managed user, drop stale ones."""
    os.makedirs(TOK, exist_ok=True)
    os.chmod(TOK, 0o700)
    os.makedirs(USAGE, exist_ok=True)
    os.chmod(USAGE, 0o755)
    shadow = shadow_info()
    today = int(time.time() // 86400)
    keep = set()
    for path in glob.glob(os.path.join(BW, "*.limit")):
        user = os.path.basename(path)[:-6]
        if not USER_RE.match(user) or user not in shadow:
            continue
        pw, exp = shadow[user]
        disabled = os.path.exists(os.path.join(BW, f"{user}.disabled"))
        if disabled:
            status = "LIMIT_REACHED"
        elif exp is not None and exp < today:
            status = "EXPIRED"
        elif pw.startswith("!") or pw.startswith("*"):
            status = "LOCKED"
        else:
            status = "ACTIVE"
        tok = get_token(user)
        keep.add(tok + ".json")
        snap = {
            "username": user,
            "limit": read_int(path) * GIB,
            "used": read_int(os.path.join(BW, f"{user}.used")),
            "online": online.get(user, 0),
            "devices": read_int(os.path.join(BW, f"{user}.devices")),
            "status": status,
            "expire": int(exp * 86400) if exp is not None else None,
            "updated": int(time.time()),
        }
        out = os.path.join(USAGE, tok + ".json")
        write_atomic(out, json.dumps(snap))
        os.chmod(out, 0o644)
    for path in glob.glob(os.path.join(USAGE, "*.json")):
        if os.path.basename(path) not in keep:
            os.remove(path)


def limit_devices(by_user, online):
    """Keep only the oldest N connections of users that have a device limit."""
    for user, conns in by_user.items():
        limit = read_int(os.path.join(BW, f"{user}.devices"))
        if limit <= 0 or len(conns) <= limit:
            continue
        conns.sort()
        for _, pid in conns[limit:]:
            try:
                os.kill(int(pid), signal.SIGKILL)
            except (OSError, ValueError):
                pass
        online[user] = limit
        log(f"DEVICE LIMIT: {user} has {len(conns)} connections, limit {limit}; "
            f"closed {len(conns) - limit} newest")


APPLY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "torrent-apply.sh")
TORRENT_DIR = os.environ.get("CSVOIDX_TORRENT_DIR", "/var/lib/csvoidx/torrent")
_guard = {"t": 0.0}


def torrent_guard():
    """Re-apply the torrent rules if something removed them (firewall reload)."""
    if time.time() - _guard["t"] < 60:
        return
    _guard["t"] = time.time()
    try:
        if not os.listdir(TORRENT_DIR):
            return
    except OSError:
        return
    check = subprocess.run(["iptables", "-w", "-C", "OUTPUT", "-j", "CSVOIDX_TORRENT"],
                           capture_output=True)
    if check.returncode != 0:
        subprocess.run(["bash", APPLY], capture_output=True)
        log("torrent rules were missing and have been re-applied")


def cycle(last):
    try:
        conns = client_connections()
    except Exception as exc:
        log(f"cannot read connections (ss): {exc}")
        try:
            publish({})
        except Exception as exc2:
            log(f"usage publish failed: {exc2}")
        return last
    now = {}
    online = {}
    added = {}
    by_user = {}
    for key, user, total, upid in conns:
        if not os.path.exists(os.path.join(BW, f"{user}.limit")):
            continue
        online[user] = online.get(user, 0) + 1
        by_user.setdefault(user, []).append((start_time(upid), upid))
        prev = last.get(key)
        delta = total - prev if prev is not None and total >= prev else total
        added[user] = added.get(user, 0) + delta
        now[key] = total

    for user, delta in added.items():
        if delta:
            path = os.path.join(BW, f"{user}.used")
            write_atomic(path, f"{read_int(path) + delta}\n")

    for path in glob.glob(os.path.join(BW, "*.limit")):
        user = os.path.basename(path)[:-6]
        if not USER_RE.match(user):
            continue
        limit_gb = read_int(path)
        if limit_gb > 0 and read_int(os.path.join(BW, f"{user}.used")) >= limit_gb * GIB:
            enforce(user, online)

    limit_devices(by_user, online)

    write_atomic(ONLINE, "".join(f"{u} {c}\n" for u, c in sorted(online.items())))
    try:
        publish(online)
    except Exception as exc:
        log(f"usage publish failed: {exc}")
    try:
        torrent_guard()
    except Exception as exc:
        log(f"torrent guard failed: {exc}")
    return now


def main():
    os.makedirs(BW, exist_ok=True)
    os.chmod(BW, 0o700)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        with open(STATE) as f:
            last = json.load(f)
    except (OSError, ValueError):
        last = {}
    log(f"CSVOIDX accounting started (interval {INTERVAL}s)")
    failed = False
    while True:
        try:
            last = cycle(last)
            write_atomic(STATE, json.dumps(last))
            failed = False
        except Exception as exc:  # keep the service alive
            if not failed:
                log(f"accounting cycle failed: {exc}")
            failed = True
        time.sleep(INTERVAL)


if __name__ == "__main__":
    main()
