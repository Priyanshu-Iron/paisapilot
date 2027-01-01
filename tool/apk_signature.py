#!/usr/bin/env python3
"""Carries a finished signature from a signed APK to the same APK where it is still unsigned.

A release is signed on the maintainer's computer, and the key never leaves it. A signature is not
a key: it is part of every published APK and fits only the one file it was made for. With it, a
check on GitHub can put the signed file together again from the unsigned one it built, and try
that exact file on an emulator before anybody else gets it.

  apk_signature.py take UNSIGNED.apk SIGNED.apk SIGNATURE
  apk_signature.py give UNSIGNED.apk SIGNATURE OUT.apk

The signature is everything the signing wrote: three small files in META-INF, a block before the
list of files, that list, and the few bytes in front of each file that keep it in place. `take`
refuses if the contents of any file changed. `give` checks nothing, so compare the SHA-256 of
OUT.apk with the signed file's. It has to be the same.
"""

import base64
import gzip
import json
import struct
import sys

# Signing adds about 20 kB to an APK of ours, before compression. Much more means that it changed
# the files themselves.
MOST = 512 * 1024


def files(apk: bytes) -> tuple[dict[str, tuple[int, int]], list[tuple[int, int]]]:
    """Where each file's stored bytes are, by name, and the same places in the order they lie."""
    end = apk.rfind(b"PK\x05\x06", max(0, len(apk) - 65557))
    if end < 0:
        sys.exit("Not a ZIP file.")
    count, _, at = struct.unpack_from("<HII", apk, end + 10)
    if at == 0xFFFFFFFF:
        sys.exit("ZIP64 is not supported.")
    found = {}
    for _ in range(count):
        if apk[at : at + 4] != b"PK\x01\x02":
            sys.exit("The list of files is damaged.")
        (size,) = struct.unpack_from("<I", apk, at + 20)
        name_length, extra, comment = struct.unpack_from("<HHH", apk, at + 28)
        (header,) = struct.unpack_from("<I", apk, at + 42)
        name = apk[at + 46 : at + 46 + name_length].decode()
        own_name, own_extra = struct.unpack_from("<HH", apk, header + 26)
        found[name] = (header + 30 + own_name + own_extra, size)
        at += 46 + name_length + extra + comment
    return found, sorted(found.values())


def take(unsigned: bytes, signed: bytes) -> bytes:
    before, _ = files(unsigned)
    after, places = files(signed)
    by_place = {place: name for name, place in after.items()}
    parts: list[list] = []
    new = bytearray()
    added = 0

    def flush() -> None:
        nonlocal added
        if new:
            added += len(bytes(new).rstrip(b"\0"))
            parts.append(["new", base64.b64encode(bytes(new)).decode()])
            new.clear()

    at = 0
    for start, size in places:
        # Signing may write each file's header again, to keep the file where Android wants it.
        new += signed[at:start]
        old = before.get(by_place[(start, size)])
        if old and old[1] == size and unsigned[old[0] : old[0] + size] == signed[start : start + size]:
            flush()
            parts.append(["same", old[0], size])
        else:
            new += signed[start : start + size]
        at = start + size
    new += signed[at:]
    flush()
    if added > MOST:
        sys.exit(f"Signing added {added} bytes, which is more than a signature.")
    return gzip.compress(json.dumps(parts).encode(), 9, mtime=0)


def give(unsigned: bytes, signature: bytes) -> bytes:
    out = bytearray()
    for part in json.loads(gzip.decompress(signature)):
        if part[0] == "same":
            out += unsigned[part[1] : part[1] + part[2]]
        else:
            out += base64.b64decode(part[1])
    return bytes(out)


def main() -> None:
    def read(path: str) -> bytes:
        with open(path, "rb") as file:
            return file.read()

    if len(sys.argv) != 5 or sys.argv[1] not in ("take", "give"):
        sys.exit(__doc__)
    unsigned = read(sys.argv[2])
    if sys.argv[1] == "take":
        signed = read(sys.argv[3])
        signature = take(unsigned, signed)
        if give(unsigned, signature) != signed:
            sys.exit("The signature doesn't give the signed file back.")
        result = signature
    else:
        result = give(unsigned, read(sys.argv[3]))
    with open(sys.argv[4], "wb") as file:
        file.write(result)
    print(f"{len(result)} bytes")


if __name__ == "__main__":
    main()
