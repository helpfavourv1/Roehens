"""Checks whether public camera streams answer, from wherever this runs.

Reads one address per line from the STREAM_URLS environment variable. RTSP
addresses get a DESCRIBE; MJPEG addresses are read for a few seconds and the
JPEG frames counted; anything else is fetched once as a still picture. Prints
one line per address. Used by the manual probe_streams workflow, because the
development sandbox cannot reach the internet.
"""
import os
import re
import socket
import sys
import time
import urllib.request
from urllib.parse import urlsplit


def rtsp(url):
    parts = urlsplit(url)
    host, port = parts.hostname, parts.port or 554
    started = time.time()
    try:
        sock = socket.create_connection((host, port), timeout=8)
    except Exception as error:
        return f"DEAD connect failed: {type(error).__name__}"
    try:
        request = (
            f"DESCRIBE {url} RTSP/1.0\r\nCSeq: 1\r\n"
            "User-Agent: probe\r\nAccept: application/sdp\r\n\r\n"
        )
        sock.sendall(request.encode())
        sock.settimeout(8)
        data = b""
        while len(data) < 8192:
            chunk = sock.recv(4096)
            if not chunk:
                break
            data += chunk
            if b"\r\n\r\n" in data and b"Content-Length" not in data:
                break
            if b"a=control" in data or b"m=video" in data:
                break
        text = data.decode("latin1", "replace")
        status = text.split("\r\n", 1)[0] if text else "no answer"
        codecs = re.findall(r"a=rtpmap:\d+ ([A-Za-z0-9\-]+)/", text)
        size = re.findall(r"a=x-dimensions:(\d+),(\d+)", text)
        took = int((time.time() - started) * 1000)
        if status.startswith("RTSP/1.0 200"):
            return f"OK {status} codecs={codecs} {size} in {took} ms"
        return f"ANSWERS but {status} in {took} ms"
    except Exception as error:
        return f"DEAD {type(error).__name__}: {error}"
    finally:
        sock.close()


def http_get(url, seconds):
    request = urllib.request.Request(url, headers={"User-Agent": "probe"})
    started = time.time()
    response = urllib.request.urlopen(request, timeout=10)
    kind = response.headers.get("Content-Type", "")
    body = b""
    while time.time() - started < seconds and len(body) < 20_000_000:
        chunk = response.read(16384)
        if not chunk:
            break
        body += chunk
    return kind, body, int((time.time() - started) * 1000)


def mjpeg(url):
    try:
        kind, body, took = http_get(url, int(os.environ.get("PROBE_SECONDS") or 5))
    except Exception as error:
        return f"DEAD {type(error).__name__}: {error}"
    frames = body.count(b"\xff\xd8\xff")
    ok = frames >= 1
    return (
        f"{'OK' if ok else 'ANSWERS but no JPEG'} type={kind.split(';')[0]} "
        f"frames={frames} in {took} ms bytes={len(body)}"
    )


def still(url):
    try:
        kind, body, took = http_get(url, 3)
    except Exception as error:
        return f"DEAD {type(error).__name__}: {error}"
    ok = body[:3] == b"\xff\xd8\xff"
    return (
        f"{'OK' if ok else 'ANSWERS but not a JPEG'} type={kind.split(';')[0]} "
        f"bytes={len(body)} in {took} ms"
    )


def main():
    for line in os.environ.get("STREAM_URLS", "").splitlines():
        url = line.strip()
        if not url:
            continue
        if url.startswith("rtsp://"):
            result = rtsp(url)
        elif re.search(r"mjpe?g|video\.cgi|mjpg", url, re.I):
            result = mjpeg(url)
        else:
            result = still(url)
        line = f"PROBE {url} -> {result}"
        print(line, flush=True)
        # Also an annotation, so the result can be read through the API.
        print(f"::notice title=probe::{line}", flush=True)


if __name__ == "__main__":
    sys.exit(main())
