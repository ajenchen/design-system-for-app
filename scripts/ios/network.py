#!/usr/bin/env python3
"""Stands between the simulator and the internet, so that what an app wants to load can stay away: network.sh.

build/network says what may pass: „on" everything, „off" and „none" nothing but what the Mac itself needs. It prints every
host that an app asks for. Port 8898 has a page with pictures: some that are not there, one that never answers, and one
that is there.
"""
import asyncio
import pathlib
import re
import struct
import time
import zlib

own = re.compile(r"github|actions|azure|windows\.net|visualstudio|microsoft|localhost|^127\.")
state = pathlib.Path("build/network")
tunnels = {}


def says():
    try:
        return state.read_text().strip() or "on"
    except OSError:
        return "on"


def passes(host, word):
    return word == "on" or own.search(host) is not None


def log(*words):
    print(f"{time.time():.1f}", *words, flush=True)


async def copy(reader, writer, host, count):
    try:
        while data := await reader.read(65536):
            count[0] += len(data)
            writer.write(data)
            await writer.drain()
    except OSError:
        pass
    finally:
        writer.close()


async def tunnel(reader, writer):
    host = "?"
    try:
        head = await reader.readuntil(b"\r\n\r\n")
        method, target, _ = head.split(b"\r\n")[0].decode().split(" ", 2)
        if method == "CONNECT":
            host, port = target.rsplit(":", 1)
        else:
            host, _, port = re.sub(r"^http://", "", target).split("/")[0].partition(":")
        if not passes(host, says()):
            log("stopped", host)
            return writer.close()
        there, onward = await asyncio.open_connection(host, int(port or 80))
        if method == "CONNECT":
            writer.write(b"HTTP/1.1 200 OK\r\n\r\n")
        else:
            onward.write(re.sub(rb" http://[^/ ]+/?", b" /", head, count=1))
        log("passed", host)
        count = [0]
        tunnels[writer] = (host, onward)
        await asyncio.gather(copy(reader, onward, host, count), copy(there, writer, host, count))
        log("closed", host, count[0])
    except (OSError, ValueError, asyncio.IncompleteReadError) as error:
        log("failed", host, error)
        writer.close()
    finally:
        tunnels.pop(writer, None)


async def watch():
    last = "on"
    while True:
        await asyncio.sleep(0.05)
        word = says()
        if word == last:
            continue
        last = word
        log("state", word)
        for writer, (host, onward) in list(tunnels.items()):
            if not passes(host, word):
                writer.transport.abort()
                onward.transport.abort()


def picture(width=800, height=600):
    rows = b"".join(
        b"\0" + b"".join(bytes((120 + x // 8, 160 - y // 8, 214 - x // 16)) for x in range(width)) for y in range(height)
    )
    parts = [(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)), (b"IDAT", zlib.compress(rows)), (b"IEND", b"")]
    return b"\x89PNG\r\n\x1a\n" + b"".join(
        struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data)) for kind, data in parts
    )


page = """<!doctype html><meta charset=utf-8><meta name=viewport content="width=device-width"><title>工作坊</title>
<style>body{font:-apple-system-body;margin:16px}img{display:block;margin:4px 0 16px}</style>
沒有照片，寫了說明<img src=/none-1.png alt=木工坊的工作桌 width=360 height=200>
沒有照片，沒寫說明<img src=/none-2.png width=360 height=120>
小的<img src=/none-3.png width=60 height=60>
一直沒有回應<img src=/slow.png alt=攝影棚 width=360 height=120>
有照片<img src=/there.png alt=湖邊 width=180 height=135>"""


async def serve(reader, writer):
    try:
        path = (await reader.readuntil(b"\r\n\r\n")).split(b" ")[1].decode()
        if path == "/slow.png":
            return await asyncio.sleep(3600)
        known = {"/": ("text/html", page.encode()), "/there.png": ("image/png", picture())}
        kind, body = known.get(path, ("text/plain", b"nothing"))
        code = "200 OK" if path in known else "404 Not Found"
        writer.write(f"HTTP/1.1 {code}\r\nContent-Type: {kind}\r\nContent-Length: {len(body)}\r\nConnection: close\r\n\r\n".encode() + body)
        await writer.drain()
    except (OSError, asyncio.IncompleteReadError):
        pass
    finally:
        writer.close()


async def main():
    await asyncio.start_server(tunnel, "127.0.0.1", 8899)
    await asyncio.start_server(serve, "127.0.0.1", 8898)
    log("ready")
    await watch()


asyncio.run(main())
