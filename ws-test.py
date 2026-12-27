import asyncio
from websockets.asyncio.server import serve

async def handler(ws):
    async for message in ws:
        await ws.send(message)

async def main():
    async with serve(handler, "127.0.0.1", 8765):
        print("CSVOIDX WebSocket Test Server Active", flush=True)
        await asyncio.Future()

asyncio.run(main())
