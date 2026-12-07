#!/usr/bin/env python3
"""Pack PNG icon representations into a macOS ICNS resource."""
import pathlib
import struct
import sys

source = pathlib.Path(sys.argv[1])
destination = pathlib.Path(sys.argv[2])
representations = [
    ("icp4", 16), ("icp5", 32), ("icp6", 64),
    ("ic07", 128), ("ic08", 256), ("ic09", 512), ("ic10", 1024),
]
chunks = []
for kind, size in representations:
    image = (source / f"{size}.png").read_bytes()
    chunks.append(kind.encode("ascii") + struct.pack(">I", len(image) + 8) + image)
payload = b"".join(chunks)
destination.write_bytes(b"icns" + struct.pack(">I", len(payload) + 8) + payload)
