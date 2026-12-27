#!/usr/bin/env python3
"""CSVOIDX usage page.

Serves a read-only page per SSH user at /usage/<secret-token> (nginx proxies
/usage/ here). It only reads the snapshots written by accounting.py, so it
needs no privileges and knows nothing about passwords.
"""
import json
import os
import re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

USAGE = os.environ.get("CSVOIDX_USAGE_DIR", "/var/lib/csvoidx/usage")
HOST = os.environ.get("CSVOIDX_USAGE_HOST", "127.0.0.1")
PORT = int(os.environ.get("CSVOIDX_USAGE_PORT", "8767"))
TELEGRAM = "https://t.me/CSVOIDX_Labs"
PATH_RE = re.compile(r"^/usage/([0-9a-f]{24})(\.json)?$")

PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title>CSVOIDX Usage</title>
<style>
:root{--bg:#07090d;--card:#0e131b;--line:#1b2431;--tx:#e8eef7;--mut:#7d8ba0;--acc:#22f0a8;--acc2:#7c5cff;--bad:#ff4d6d;--warn:#ffb020}
*{box-sizing:border-box}body{margin:0;background:radial-gradient(900px 500px at 80% -10%,#1a1140 0,transparent 60%),var(--bg);color:var(--tx);font:16px/1.4 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;min-height:100vh;display:flex;justify-content:center;padding:20px 16px}
.w{width:100%;max-width:440px}.brand{letter-spacing:.2em;font-size:12px;color:var(--acc);font-weight:700;text-align:center;margin:8px 0 18px}
.card{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:20px}
.top{display:flex;justify-content:space-between;align-items:center;gap:10px}.u{font-size:22px;font-weight:700;word-break:break-all}
.b{font-size:11px;font-weight:700;padding:5px 10px;border-radius:99px;letter-spacing:.06em;white-space:nowrap}
.ACTIVE{background:#0c2a22;color:var(--acc)}.LOCKED,.EXPIRED,.LIMIT_REACHED{background:#331019;color:var(--bad)}
.big{font-size:34px;font-weight:800;margin:20px 0 2px}.big small{font-size:16px;color:var(--mut);font-weight:600}
.bar{height:10px;border-radius:9px;background:#161e2b;overflow:hidden;margin:12px 0 6px}.bar i{display:block;height:100%;width:0;background:linear-gradient(90deg,var(--acc2),var(--acc));transition:width .6s}
.row{display:flex;justify-content:space-between;color:var(--mut);font-size:13px}
.g{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:16px}.t{background:#0a0f16;border:1px solid var(--line);border-radius:14px;padding:12px}
.t span{display:block;font-size:11px;color:var(--mut);letter-spacing:.06em;text-transform:uppercase}.t b{font-size:18px}
.msg{margin-top:14px;font-size:13px;color:var(--bad)}.f{text-align:center;margin-top:18px;font-size:12px;color:var(--mut)}.f a{color:var(--acc);text-decoration:none}
</style></head><body><div class="w"><div class="brand">CSVOIDX &middot; USAGE</div>
<div class="card"><div class="top"><div class="u" id="u">&hellip;</div><div class="b" id="s"></div></div>
<div class="big" id="used">&hellip;</div><div class="bar"><i id="p"></i></div>
<div class="row"><span id="of"></span><span id="pc"></span></div>
<div class="g"><div class="t"><span>Left</span><b id="left">-</b></div><div class="t"><span>Online devices</span><b id="on">-</b></div>
<div class="t"><span>Expires</span><b id="ex">-</b></div><div class="t"><span>Days left</span><b id="dl">-</b></div></div>
<div class="msg" id="m"></div></div>
<div class="f">Updated <span id="up">-</span> &middot; refreshes automatically<br><a href="__TG__">Telegram: CSVOIDX_Labs</a></div></div>
<script>
const $=i=>document.getElementById(i);
function h(b){const g=1073741824;if(b>=g)return(b/g).toFixed(2)+" GB";if(b>=1048576)return(b/1048576).toFixed(1)+" MB";return Math.floor(b/1024)+" KB"}
const T={ACTIVE:"ACTIVE",LOCKED:"LOCKED",EXPIRED:"EXPIRED",LIMIT_REACHED:"LIMIT REACHED"};
async function load(){try{const r=await fetch(location.pathname+".json",{cache:"no-store"});if(!r.ok)throw 0;const d=await r.json();
$("u").textContent=d.username;$("s").textContent=T[d.status]||d.status;$("s").className="b "+d.status;
$("used").innerHTML=h(d.used)+" <small>used</small>";
const un=d.limit===0;$("of").textContent=un?"Unlimited plan":"of "+h(d.limit);
const pc=un?0:Math.min(100,d.used/d.limit*100);$("p").style.width=(un?100:pc)+"%";$("pc").textContent=un?"":pc.toFixed(1)+"%";
$("left").textContent=un?"Unlimited":h(Math.max(0,d.limit-d.used));$("on").textContent=d.online+(d.devices>0?" / "+d.devices:"");
if(d.expire){const dt=new Date(d.expire*1000);$("ex").textContent=dt.toISOString().slice(0,10);const n=Math.ceil((d.expire-Date.now()/1000)/86400);$("dl").textContent=n>0?n:0}else{$("ex").textContent="Never";$("dl").textContent="-"}
$("m").textContent={LIMIT_REACHED:"Data limit reached. Contact your provider to renew.",EXPIRED:"This account has expired. Contact your provider to renew.",LOCKED:"This account is locked. Contact your provider."}[d.status]||"";
$("up").textContent=new Date(d.updated*1000).toLocaleTimeString()}catch(e){$("m").textContent="Usage link is invalid or no longer active."}}
load();setInterval(load,8000);
</script></body></html>""".replace("__TG__", TELEGRAM)


class Handler(BaseHTTPRequestHandler):
    server_version = "csvoidx"
    sys_version = ""

    def log_message(self, *args):
        pass

    def send(self, code, body, ctype, extra=None):
        data = body if isinstance(body, bytes) else body.encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Robots-Tag", "noindex")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(data)

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        m = PATH_RE.match(self.path.split("?", 1)[0])
        if not m:
            return self.send(404, "Not found\n", "text/plain")
        try:
            with open(os.path.join(USAGE, m.group(1) + ".json")) as f:
                raw = f.read()
            snap = json.loads(raw)
        except (OSError, ValueError):
            return self.send(404, "Not found\n", "text/plain")
        info = f"upload=0; download={snap['used']}; total={snap['limit']}"
        if snap.get("expire"):
            info += f"; expire={snap['expire']}"
        hdr = {"Subscription-Userinfo": info}
        if m.group(2):
            return self.send(200, raw, "application/json", hdr)
        self.send(200, PAGE, "text/html; charset=utf-8", hdr)


if __name__ == "__main__":
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()
