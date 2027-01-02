#!/usr/bin/env python3
"""Stands between the simulator and the internet, so that what an app wants to load can stay away: network.sh.

build/network says what may pass: „on" everything, „off" and „none" nothing but what the Mac itself needs. It prints every
host that an app asks for.
"""
import asyncio
import pathlib
import re
import time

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


async def main():
    await asyncio.start_server(tunnel, "127.0.0.1", 8899)
    log("ready")
    await watch()


asyncio.run(main())
