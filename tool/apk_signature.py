#!/usr/bin/env python3
"""Carries a finished signature from a signed APK to the same APK where it is still unsigned.

A release is signed on the maintainer's computer, and the key never leaves it. A signature is not
a key: it is part of every published APK and fits only the one file it was made for. With it, a
check on GitHub can put the signed file together again from the unsigned one it built, and try
that exact file on an emulator before anybody else gets it.

  apk_signature.py take UNSIGNED.apk SIGNED.apk SIGNATURE
  apk_signature.py give UNSIGNED.apk SIGNATURE OUT.apk

The signature is everything the signing added: three small files in META-INF, a block before the
list of files, and that list. `take` refuses if the signing changed anything else. `give` checks
nothing, so compare the SHA-256 of OUT.apk with the signed file's. It has to be the same.
"""

import base64
import difflib
import gzip
import json
import sys

# Signing adds about 20 kB to an APK of ours. Much more means that it rewrote the files too.
MOST = 512 * 1024


def take(unsigned: bytes, signed: bytes) -> bytes:
    same = 0
    limit = min(len(unsigned), len(signed))
    step = 1 << 20
    while same < limit and unsigned[same : same + step] == signed[same : same + step]:
        same += step
    same = min(same, limit)
    while same < limit and unsigned[same] == signed[same]:
        same += 1
    old, new = unsigned[same:], signed[same:]
    if len(new) > MOST or len(old) > MOST:
        sys.exit(f"The files differ from byte {same} on, which is more than a signature.")
    parts: list[list] = [["same", 0, same]]
    at = 0
    matcher = difflib.SequenceMatcher(None, old, new, autojunk=False)
    for block in matcher.get_matching_blocks():
        if block.size < 32:
            continue
        if block.b > at:
            parts.append(["new", base64.b64encode(new[at : block.b]).decode()])
        parts.append(["same", same + block.a, block.size])
        at = block.b + block.size
    if at < len(new):
        parts.append(["new", base64.b64encode(new[at:]).decode()])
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
