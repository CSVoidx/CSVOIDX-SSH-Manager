#!/usr/bin/env python3
"""deSEC (desec.io) helper for CSVOIDX - free dedyn.io domains. Standard library only.

The token comes from the environment, never from the command line:
  CSVOIDX_DESEC_TOKEN   API token (desec.io -> Token Management)
  CSVOIDX_DESEC_API     optional, API base (tests)
  CSVOIDX_DESEC_IPURL   optional, "what is my IP" URL (tests)
  CSVOIDX_DESEC_CONF    optional, config file used by `auto` (default /etc/csvoidx/desec.conf)

  desec.py test                check the token
  desec.py myip                print this server's public IPv4
  desec.py ensure NAME         create NAME (a *.dedyn.io domain) when it is not in the account yet
  desec.py setip NAME IP       point NAME and *.NAME to IP (A records)
  desec.py auto                update the saved domain when this server's IP changed

Exit codes: 0 ok, 1 error, 2 token rejected, 3 name not available / limit reached
"""
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

API = os.environ.get("CSVOIDX_DESEC_API", "https://desec.io/api/v1").rstrip("/")
TOKEN = os.environ.get("CSVOIDX_DESEC_TOKEN", "")
IP_URLS = [u for u in (os.environ.get("CSVOIDX_DESEC_IPURL"),) if u] or [
    "https://checkipv4.dedyn.io/",
    "https://api.ipify.org",
]
CONF = os.environ.get("CSVOIDX_DESEC_CONF", "/etc/csvoidx/desec.conf")
STATE = os.environ.get("CSVOIDX_DESEC_STATE", "/var/lib/csvoidx/desec.ip")
NAME_RE = re.compile(r"^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.dedyn\.io$")
IP_RE = re.compile(r"^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$")
TTL = 3600  # lowest TTL deSEC allows for dedyn.io


def die(msg, code=1):
    print(msg, file=sys.stderr)
    sys.exit(code)


def call(method, path, body=None, token=None):
    """Returns (status, parsed_json_or_text)."""
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("Authorization", "Token " + (token or TOKEN))
    req.add_header("Accept", "application/json")
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read().decode("utf-8", "replace")
            status = r.status
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace")
        status = e.code
    except (urllib.error.URLError, OSError) as e:
        die("Network error: %s" % getattr(e, "reason", e))
    try:
        return status, json.loads(raw) if raw else None
    except ValueError:
        return status, raw


def need_token():
    if not TOKEN:
        die("No token given.", 2)


def valid_ip(ip):
    m = IP_RE.match(ip or "")
    return bool(m) and all(int(x) <= 255 for x in m.groups())


def public_ip():
    for url in IP_URLS:
        try:
            with urllib.request.urlopen(url, timeout=15) as r:
                ip = r.read().decode().strip()
            if valid_ip(ip):
                return ip
        except (urllib.error.URLError, OSError):
            continue
    die("Could not find the public IP of this server.")


def check_auth(status):
    if status in (401, 403):
        die("deSEC rejected the token (create a new one in Token Management).", 2)


def cmd_test():
    need_token()
    status, data = call("GET", "/domains/")
    check_auth(status)
    if status != 200:
        die("Unexpected answer from deSEC (HTTP %s)." % status)
    names = [d.get("name", "") for d in data] if isinstance(data, list) else []
    print("Token OK. Domains in this account: %s" % (", ".join(names) if names else "none"))


def cmd_ensure(name):
    need_token()
    if not NAME_RE.match(name):
        die("Name must look like  yourname.dedyn.io  (letters, numbers, -).")
    status, data = call("GET", "/domains/%s/" % urllib.parse.quote(name, safe=""))
    check_auth(status)
    if status == 200:
        print("exists")
        return
    if status != 404:
        die("Unexpected answer from deSEC (HTTP %s)." % status)
    status, data = call("POST", "/domains/", {"name": name})
    check_auth(status)
    if status == 201:
        print("created")
        return
    detail = json.dumps(data) if not isinstance(data, str) else data
    if status in (400, 409):
        die("That name is not available (already taken?). Try another. (%s)" % detail[:200], 3)
    if status == 403:
        die("deSEC refused: domain limit of this account reached or token not allowed to create domains. (%s)" % detail[:200], 3)
    die("Could not create the domain (HTTP %s): %s" % (status, detail[:200]))


def upsert_a(name, subname, ip):
    base = "/domains/%s/rrsets/" % urllib.parse.quote(name, safe="")
    sub = "@" if subname == "" else subname
    one = base + urllib.parse.quote(sub, safe="@*") + "/A/"
    status, data = call("PATCH", one, {"ttl": TTL, "records": [ip]})
    check_auth(status)
    if status == 200:
        return
    if status == 404:
        status, data = call("POST", base, {"subname": subname, "type": "A", "ttl": TTL, "records": [ip]})
        check_auth(status)
        if status in (200, 201):
            return
    detail = json.dumps(data) if not isinstance(data, str) else data
    die("Could not set the A record %r (HTTP %s): %s" % (subname or "@", status, detail[:200]))


def cmd_setip(name, ip):
    need_token()
    if not NAME_RE.match(name):
        die("Invalid domain name.")
    if not valid_ip(ip):
        die("Invalid IPv4 address.")
    upsert_a(name, "", ip)
    upsert_a(name, "*", ip)
    print("%s and *.%s now point to %s" % (name, name, ip))


def read_conf():
    conf = {}
    try:
        with open(CONF) as f:
            for line in f:
                if "=" in line:
                    k, v = line.rstrip("\n").split("=", 1)
                    conf[k.strip()] = v.strip()
    except OSError:
        pass
    return conf


def cmd_auto():
    global TOKEN
    conf = read_conf()
    TOKEN = conf.get("TOKEN", "")
    name = conf.get("DOMAIN", "")
    if not TOKEN or not name:
        die("deSEC is not configured.")
    ip = public_ip()
    try:
        with open(STATE) as f:
            last = f.read().strip()
    except OSError:
        last = ""
    if ip == last:
        print("IP unchanged (%s)" % ip)
        return
    cmd_setip(name, ip)
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    with open(STATE, "w") as f:
        f.write(ip + "\n")


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        sys.exit(2)
    cmd = argv[1]
    if cmd == "test":
        cmd_test()
    elif cmd == "myip":
        print(public_ip())
    elif cmd == "ensure" and len(argv) == 3:
        cmd_ensure(argv[2].lower())
    elif cmd == "setip" and len(argv) == 4:
        cmd_setip(argv[2].lower(), argv[3])
    elif cmd == "auto":
        cmd_auto()
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main(sys.argv)
