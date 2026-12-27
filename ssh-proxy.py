#!/usr/bin/env python3
"""HTTP payload -> SSH proxy. Forwards ONLY to the local SSH server."""
import asyncio
import base64
import hashlib
import os
import re
import ssl
import sys

SSH_HOST = "127.0.0.1"
SSH_PORT = int(os.environ.get("SSH_PORT", "22"))
MAX_HEADER = 16384
HANDSHAKE_TIMEOUT = 15
MAX_CLIENTS = 500
PORT_DIR = "/etc/csvoidx/proxy"
TLS_DIR = "/etc/csvoidx/tls"
USAGE_HOST, USAGE_PORT = "127.0.0.1", 8767
USAGE_RE = re.compile(rb"^GET (/usage/[0-9a-f]{24}(?:\.json)?)(?:\?\S*)? HTTP/1\.[01]\r\n")
active = 0


class UsageRequest(Exception):
    """A plain browser request for the usage page (not an SSH payload)."""


async def serve_usage(path, writer):
    reader2, writer2 = await asyncio.open_connection(USAGE_HOST, USAGE_PORT)
    try:
        writer2.write(b"GET " + path + b" HTTP/1.0\r\nHost: usage\r\n\r\n")
        await writer2.drain()
        await pipe(reader2, writer)
    finally:
        writer2.close()


async def read_request(reader):
    """Return (reply, leftover) for the client's first packet(s)."""
    data = b""
    while True:
        chunk = await reader.read(4096)
        if not chunk:
            raise ConnectionError("closed")
        data += chunk
        if data.startswith(b"SSH-"):
            return b"", data
        end = data.find(b"\r\n\r\n")
        if end != -1:
            break
        if len(data) > MAX_HEADER:
            raise ConnectionError("header too large")
    m = USAGE_RE.match(data)
    if m and not re.search(rb"(?im)^Upgrade:", data[:end]):
        raise UsageRequest(m.group(1))
    if data.startswith(b"CONNECT "):
        reply = b"HTTP/1.1 200 Connection Established\r\n\r\n"
    else:
        reply = (b"HTTP/1.1 101 Switching Protocols\r\n"
                 b"Upgrade: websocket\r\nConnection: Upgrade\r\n")
        key = re.search(rb"(?im)^Sec-WebSocket-Key:[ \t]*(\S+)", data[:end])
        if key:
            digest = hashlib.sha1(
                key.group(1) + b"258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest()
            reply += b"Sec-WebSocket-Accept: " + base64.b64encode(digest) + b"\r\n"
        reply += b"\r\n"
    return reply, data[end + 4:]


async def skip_to_ssh(reader, data):
    """Drop extra payload requests until the SSH banner starts."""
    while True:
        start = data.find(b"SSH-")
        if start != -1:
            return data[start:]
        if len(data) > MAX_HEADER:
            raise ConnectionError("no SSH banner")
        chunk = await reader.read(4096)
        if not chunk:
            raise ConnectionError("closed")
        data += chunk


async def pipe(reader, writer):
    try:
        while data := await reader.read(16384):
            writer.write(data)
            await writer.drain()
    except (ConnectionError, OSError):
        pass
    finally:
        writer.close()


async def handle(reader, writer):
    global active
    if active >= MAX_CLIENTS:
        writer.close()
        return
    active += 1
    ssh_writer = None
    downstream = None
    try:
        reply, data = await asyncio.wait_for(read_request(reader), HANDSHAKE_TIMEOUT)
        ssh_reader, ssh_writer = await asyncio.open_connection(SSH_HOST, SSH_PORT)
        writer.write(reply)
        await writer.drain()
        downstream = asyncio.create_task(pipe(ssh_reader, writer))
        data = await asyncio.wait_for(skip_to_ssh(reader, data), HANDSHAKE_TIMEOUT)
        ssh_writer.write(data)
        await asyncio.gather(pipe(reader, ssh_writer), downstream)
    except UsageRequest as req:
        try:
            await serve_usage(req.args[0], writer)
        except (ConnectionError, OSError):
            pass
    except (ConnectionError, OSError, asyncio.TimeoutError):
        pass
    finally:
        active -= 1
        if downstream:
            downstream.cancel()
        if ssh_writer:
            ssh_writer.close()
        writer.close()


async def main():
    port = int(sys.argv[1])
    try:
        with open(f"{PORT_DIR}/{port}") as file:
            mode = file.read().strip()
    except FileNotFoundError:
        mode = "http"
    options = {}
    if mode == "tls":
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(f"{TLS_DIR}/cert.pem", f"{TLS_DIR}/key.pem")
        options = {"ssl": context, "ssl_handshake_timeout": HANDSHAKE_TIMEOUT}
    server = await asyncio.start_server(handle, "0.0.0.0", port, **options)
    print(f"CSVOIDX SSH proxy on port {port} ({mode}) -> {SSH_HOST}:{SSH_PORT}", flush=True)
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    asyncio.run(main())
