import asyncio
import os
from websockets.asyncio.server import serve

SSH_HOST = "127.0.0.1"
SSH_PORT = int(os.environ.get("SSH_PORT", "22"))

async def handler(ws):
    reader, writer = await asyncio.open_connection(
        SSH_HOST, SSH_PORT
    )

    async def ws_to_ssh():
        try:
            async for data in ws:
                if isinstance(data, bytes):
                    writer.write(data)
                    await writer.drain()
        finally:
            writer.close()

    async def ssh_to_ws():
        try:
            while data := await reader.read(16384):
                await ws.send(data)
        finally:
            await ws.close()

    try:
        await asyncio.gather(
            ws_to_ssh(),
            ssh_to_ws()
        )
    finally:
        writer.close()
        await writer.wait_closed()

async def main():
    async with serve(
        handler,
        "127.0.0.1",
        8766,
        max_size=1048576,
        max_queue=16,
        open_timeout=10,
        ping_interval=20,
        ping_timeout=20
    ):
        print("CSVOIDX SSH WebSocket Bridge ACTIVE", flush=True)
        await asyncio.Future()

asyncio.run(main())
