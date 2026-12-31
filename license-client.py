#!/usr/bin/env python3
"""CSVOIDX license client (runs on the customer's VPS).

  license-client.py check    ask the license server, refresh the saved token (daily timer)
  license-client.py status   print the license state from the saved token (offline)
  license-client.py info     human readable status
  license-client.py update   download and install a newer release if one exists

status exit code: 0 = commands allowed (ACTIVE or GRACE), 1 = blocked.
No /etc/csvoidx/license.conf means an owner install without a license: always allowed.
"""
import base64
import hashlib
import json
import os
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.error
import urllib.request

LIC_DIR = os.environ.get("CSVOIDX_LIC_DIR", "/etc/csvoidx")
CONF = os.path.join(LIC_DIR, "license.conf")
PUB = os.path.join(LIC_DIR, "license-pub.pem")
TOKEN = os.path.join(LIC_DIR, "license.token")
STATE = os.path.join(LIC_DIR, "license.state")      # revoked / expired / seen=<ts>
PAYSHA = os.path.join(LIC_DIR, "payload.sha")
DAY = 86400


def read_conf():
    conf = {}
    try:
        with open(CONF) as f:
            for line in f:
                if "=" in line:
                    k, v = line.strip().split("=", 1)
                    conf[k] = v
    except OSError:
        return None
    return conf if conf.get("URL") and conf.get("KEY") else None


def machine_id():
    fake = os.environ.get("CSVOIDX_FAKE_MACHINE")
    if fake:
        return fake

    def rd(p):
        try:
            with open(p) as f:
                return "".join(f.read().split()).lower()
        except OSError:
            return ""
    raw = "csvoidx|%s|%s" % (rd("/etc/machine-id"), rd("/sys/class/dmi/id/product_uuid"))
    return hashlib.sha256(raw.encode()).hexdigest()[:32]


def b64u_dec(s):
    return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))


def verify_token(text):
    """Returns the payload dict if the signature is valid, else None."""
    try:
        body_b64, sig_b64 = text.strip().split(".")
        body, sig = b64u_dec(body_b64), b64u_dec(sig_b64)
        with tempfile.TemporaryDirectory() as t:
            m, s = os.path.join(t, "m"), os.path.join(t, "s")
            open(m, "wb").write(body)
            open(s, "wb").write(sig)
            r = subprocess.run(["openssl", "pkeyutl", "-verify", "-pubin", "-inkey", PUB, "-rawin",
                                "-in", m, "-sigfile", s], capture_output=True)
        if r.returncode != 0:
            return None
        return json.loads(body)
    except Exception:
        return None


def read_state():
    st = {}
    try:
        with open(STATE) as f:
            for line in f:
                if "=" in line:
                    k, v = line.strip().split("=", 1)
                    st[k] = v
    except OSError:
        pass
    return st


def write_state(st):
    tmp = STATE + ".tmp"
    with open(tmp, "w") as f:
        for k, v in st.items():
            f.write("%s=%s\n" % (k, v))
    os.chmod(tmp, 0o600)
    os.replace(tmp, STATE)


def compute(now=None):
    """Returns (state, info dict). States: OWNER ACTIVE GRACE UNVERIFIED EXPIRED REVOKED INVALID."""
    now = int(now if now is not None else time.time())
    conf = read_conf()
    if conf is None:
        return "OWNER", {}
    st = read_state()
    if st.get("revoked"):
        return "REVOKED", {}
    try:
        text = open(TOKEN).read()
    except OSError:
        return "INVALID", {}
    p = verify_token(text)
    if not p or p.get("m") != machine_id():
        return "INVALID", {}
    seen = int(st.get("seen", "0") or 0)
    info = {"exp": p["exp"], "days_left": (p["exp"] - now) // DAY, "max": p.get("max"), "chk": p["chk"]}
    grace = int(p.get("grace", 3)) * DAY
    if st.get("expired") and now > p["exp"]:
        return "EXPIRED", info
    if now > p["exp"] + grace:
        return "EXPIRED", info
    # the clock was moved back more than a day: do not trust it
    if seen and now < seen - DAY:
        return "UNVERIFIED", info
    if now > p["chk"]:
        return "UNVERIFIED", info
    if now > p["exp"]:
        return "GRACE", info
    return "ACTIVE", info


def touch_seen():
    st = read_state()
    now = int(time.time())
    if now > int(st.get("seen", "0") or 0):
        st["seen"] = str(now)
        try:
            write_state(st)
        except OSError:
            pass


def post(conf, path, body, timeout=30):
    req = urllib.request.Request(conf["URL"].rstrip("/") + path, data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json"})
    return urllib.request.urlopen(req, timeout=timeout)


def body_for(conf):
    import socket
    return {"key": conf["KEY"], "machine": machine_id(), "host": socket.gethostname()}


def server_check(conf):
    """Returns (ok, http_code, response dict). code 0 = network error."""
    try:
        with post(conf, "/v1/check", body_for(conf)) as r:
            return True, r.status, json.loads(r.read())
    except urllib.error.HTTPError as e:
        try:
            data = json.loads(e.read())
        except Exception:
            data = {}
        return False, e.code, data
    except Exception:
        return False, 0, {}


def cmd_check():
    conf = read_conf()
    if conf is None:
        print("No license configured (owner install).")
        return 0
    ok, code, data = server_check(conf)
    st = read_state()
    if ok:
        tok = data.get("token", "")
        if not verify_token(tok):
            print("Server sent an invalid token; keeping the old one.")
            return 1
        with open(TOKEN + ".tmp", "w") as f:
            f.write(tok)
        os.chmod(TOKEN + ".tmp", 0o600)
        os.replace(TOKEN + ".tmp", TOKEN)
        st.pop("revoked", None)
        st.pop("expired", None)
        st["seen"] = str(max(int(time.time()), int(st.get("seen", "0") or 0)))
        write_state(st)
        print("License OK, %s day(s) left." % data.get("days_left"))
        return 0
    if code == 403:
        st["revoked"] = "1"
        write_state(st)
        print("License is invalid or was revoked.")
        return 1
    if code == 402:
        st["expired"] = "1"
        write_state(st)
        print("License expired.")
        return 1
    print("Could not reach the license server (%s); keeping the saved license." % (code or "offline"))
    return 2


def cmd_status():
    state, info = compute()
    touch_seen() if state in ("ACTIVE", "GRACE") else None
    print("%s %s %s" % (state, info.get("days_left", "-"), info.get("max", "-")))
    return 0 if state in ("OWNER", "ACTIVE", "GRACE") else 1


def cmd_info():
    state, info = compute()
    texts = {
        "OWNER": "Owner install (no license).",
        "ACTIVE": "Active, %s day(s) left, up to %s VPS." % (info.get("days_left"), info.get("max")),
        "GRACE": "Expired - grace period. Renew now, creating users stops soon.",
        "UNVERIFIED": "Could not reach the license server for too long (or the clock is wrong). Check the internet, then run: license check.",
        "EXPIRED": "License expired. Contact the seller to renew.",
        "REVOKED": "License revoked. Contact the seller.",
        "INVALID": "License data is missing or damaged. Re-run the installer command.",
    }
    print(texts[state])
    if info.get("exp"):
        print("Expires: " + time.strftime("%Y-%m-%d", time.gmtime(info["exp"])) + " (UTC)")
    return 0


def cmd_update():
    conf = read_conf()
    if conf is None:
        print("No license configured; nothing to update.")
        return 0
    ok, code, data = server_check(conf)
    if not ok:
        print("Update refused: %s" % (data.get("message") or "license server not reachable"))
        return 1
    new = (data.get("payload") or {}).get("sha256", "")
    try:
        cur = open(PAYSHA).read().strip()
    except OSError:
        cur = ""
    if not new:
        print("No release published.")
        return 1
    cmd_check()
    if new == cur:
        print("Already up to date.")
        return 0
    with tempfile.TemporaryDirectory() as t:
        pkg = os.path.join(t, "p.tar.gz")
        try:
            with post(conf, "/v1/payload", body_for(conf), timeout=300) as r, open(pkg, "wb") as f:
                while True:
                    c = r.read(65536)
                    if not c:
                        break
                    f.write(c)
        except Exception as e:
            print("Download failed: %s" % e)
            return 1
        if hashlib.sha256(open(pkg, "rb").read()).hexdigest() != new:
            print("Checksum mismatch, update cancelled.")
            return 1
        src = os.path.join(t, "src")
        os.mkdir(src)
        with tarfile.open(pkg) as tf:
            for m in tf.getmembers():
                n = os.path.normpath(m.name)
                if n.startswith("/") or n.startswith("..") or m.issym() or m.islnk():
                    print("Unsafe release file, update cancelled.")
                    return 1
            tf.extractall(src)
        if not os.path.exists(os.path.join(src, "install.sh")):
            print("Release is broken, update cancelled.")
            return 1
        r = subprocess.run(["bash", "./install.sh"], cwd=src)
        if r.returncode != 0:
            print("Installer failed (exit %d)." % r.returncode)
            return 1
    with open(PAYSHA, "w") as f:
        f.write(new + "\n")
    print("Updated.")
    return 0


def main():
    cmds = {"check": cmd_check, "status": cmd_status, "info": cmd_info, "update": cmd_update}
    if len(sys.argv) != 2 or sys.argv[1] not in cmds:
        print(__doc__)
        return 64
    return cmds[sys.argv[1]]()


if __name__ == "__main__":
    sys.exit(main())
