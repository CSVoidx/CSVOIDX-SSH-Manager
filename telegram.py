#!/usr/bin/env python3
"""Tiny Telegram Bot API helper for CSVOIDX backups (standard library only).

Token / chat come from the environment (never from the command line):
  CSVOIDX_TG_TOKEN, CSVOIDX_TG_CHAT, CSVOIDX_TG_API (optional, for tests)

  telegram.py chatid           print the chat id of the newest message sent to the bot
  telegram.py send FILE [CAP]  send FILE to CSVOIDX_TG_CHAT
  telegram.py msg TEXT         send a text message
  telegram.py fetch DEST       download the newest csvoidx-backup file sent to the bot
  telegram.py test             check the token (prints the bot username)
"""
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid

API = os.environ.get("CSVOIDX_TG_API", "https://api.telegram.org").rstrip("/")
TOKEN = os.environ.get("CSVOIDX_TG_TOKEN", "")
CHAT = os.environ.get("CSVOIDX_TG_CHAT", "")
NAME_RE = re.compile(r"^csvoidx-backup-[0-9-]+\.tar\.gz(\.enc)?$")
MAX_DOWNLOAD = 20 * 1024 * 1024


def die(msg, code=1):
    print(msg, file=sys.stderr)
    sys.exit(code)


def call(method, fields=None, files=None):
    url = f"{API}/bot{TOKEN}/{method}"
    if files:
        boundary = uuid.uuid4().hex
        body = b""
        for k, v in (fields or {}).items():
            body += (f"--{boundary}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n").encode()
        for k, (fname, data) in files.items():
            body += (f"--{boundary}\r\nContent-Disposition: form-data; name=\"{k}\"; "
                     f"filename=\"{fname}\"\r\nContent-Type: application/octet-stream\r\n\r\n").encode()
            body += data + b"\r\n"
        body += f"--{boundary}--\r\n".encode()
        req = urllib.request.Request(url, data=body, headers={
            "Content-Type": f"multipart/form-data; boundary={boundary}"})
    else:
        data = urllib.parse.urlencode(fields or {}).encode()
        req = urllib.request.Request(url, data=data)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            res = json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        try:
            res = json.loads(e.read().decode())
        except ValueError:
            die(f"Telegram error: HTTP {e.code}")
    except (urllib.error.URLError, OSError) as e:
        die(f"Network error: {e}")
    if not res.get("ok"):
        die(f"Telegram error: {res.get('description', 'unknown')}")
    return res["result"]


def updates():
    return call("getUpdates", {"timeout": 0, "allowed_updates": json.dumps(["message"])})


def main():
    if len(sys.argv) < 2 or not TOKEN:
        die("usage: CSVOIDX_TG_TOKEN=... telegram.py chatid|send|fetch|test", 2)
    cmd = sys.argv[1]

    if cmd == "test":
        print(call("getMe").get("username", ""))
    elif cmd == "chatid":
        msgs = [u["message"] for u in updates() if "message" in u]
        if not msgs:
            die("No message found. Send any message to your bot first.")
        print(msgs[-1]["chat"]["id"])
    elif cmd == "msg":
        if len(sys.argv) < 3 or not CHAT:
            die("msg needs TEXT and CSVOIDX_TG_CHAT", 2)
        call("sendMessage", {"chat_id": CHAT, "text": sys.argv[2]})
        print("sent")
    elif cmd == "send":
        if len(sys.argv) < 3 or not CHAT:
            die("send needs FILE and CSVOIDX_TG_CHAT", 2)
        path = sys.argv[2]
        cap = sys.argv[3] if len(sys.argv) > 3 else ""
        with open(path, "rb") as f:
            data = f.read()
        call("sendDocument", {"chat_id": CHAT, "caption": cap},
             {"document": (os.path.basename(path), data)})
        print("sent")
    elif cmd == "fetch":
        if len(sys.argv) < 3:
            die("fetch needs DEST", 2)
        found = None
        for u in updates():
            m = u.get("message") or {}
            d = m.get("document")
            if d and NAME_RE.match(d.get("file_name", "")):
                found = (m, d)
        if not found:
            die("No backup file found. Send the csvoidx-backup file to your bot, then try again.")
        m, d = found
        if d.get("file_size", 0) > MAX_DOWNLOAD:
            die("Backup is larger than 20 MB (Telegram bot limit).")
        info = call("getFile", {"file_id": d["file_id"]})
        frm = m.get("from", {})
        print(json.dumps({"name": d["file_name"], "date": m.get("date"),
                          "from_id": frm.get("id"), "from_name": frm.get("username") or frm.get("first_name", "")}),
              file=sys.stderr)
        url = f"{API}/file/bot{TOKEN}/{info['file_path']}"
        try:
            with urllib.request.urlopen(url, timeout=120) as r, open(sys.argv[2], "wb") as out:
                out.write(r.read(MAX_DOWNLOAD + 1))
        except (urllib.error.URLError, OSError) as e:
            die(f"Download failed: {e}")
        print(d["file_name"])
    else:
        die("unknown command", 2)


if __name__ == "__main__":
    main()
