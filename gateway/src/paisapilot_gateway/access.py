"""Who may use the gateway.

Each person or device gets its own access code. The gateway's settings hold only a SHA-256 of
it, so reading them doesn't let anyone in. Codes are random, which is why a fast hash is enough.
Every code expires, and removing its entry ends it at once.

A free trial works the same way, except that the gateway makes the token itself and keeps its hash
beside the usage counters. Nothing says who asked for it.
"""

import hashlib
import hmac
import re
import secrets
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import date
from typing import Self

# No 0, 1, l or o. Seven groups of four give about 138 random bits.
_LETTERS = "23456789abcdefghijkmnpqrstuvwxyz"
CODE_SHAPE = rf"[{_LETTERS}]{{4}}(?:-[{_LETTERS}]{{4}}){{6}}"
# "voice" covers the bundled samples. "capture" covers what a person shares or says.
SCOPES = frozenset({"text", "voice", "capture"})
TRIAL_PREFIX = "trial-"
_TRIAL = re.compile(rf"(?i:bearer) ({TRIAL_PREFIX}{CODE_SHAPE})", re.ASCII)

_ENTRY = re.compile(r"([a-z0-9-]{1,20})\|(\d{4}-\d{2}-\d{2})\|([a-z+]+)\|([0-9a-f]{64})", re.ASCII)


def new_code() -> str:
    return "-".join("".join(secrets.choice(_LETTERS) for _ in range(4)) for _ in range(7))


def _digest(code: str) -> str:
    return hashlib.sha256(code.encode()).hexdigest()


def new_trial() -> tuple[str, str]:
    """A token for the phone, and the digest to store instead of it."""
    token = TRIAL_PREFIX + new_code()
    return token, _digest(token)


def trial_in(header: str) -> str | None:
    """The digest of the trial token in an Authorization header, or None if it has none."""
    found = _TRIAL.fullmatch(header)
    return _digest(found[1]) if found else None


def entry_for(name: str, code: str, expires: date, scopes: Iterable[str]) -> str:
    """The line for PAISAPILOT_ACCESS. It doesn't contain the code."""
    return f"{name}|{expires.isoformat()}|{'+'.join(sorted(scopes))}|{_digest(code)}"


@dataclass(frozen=True)
class Pass:
    """A code that was accepted. [name] is chosen by the owner and labels its counters."""

    name: str
    expires: date
    scopes: frozenset[str]
    digest: str
    is_trial: bool = False
    is_open: bool = False

    @classmethod
    def for_samples(cls) -> Self:
        """For everyone without a code. The space keeps its counters apart from any owner's code."""
        return cls("open samples", date.max, frozenset(), "", is_open=True)

    @classmethod
    def for_trial(cls, digest: str, expires: date) -> Self:
        return cls(
            f"{TRIAL_PREFIX}{digest[:14]}", expires, frozenset({"text", "capture"}), digest, True
        )


class Access:
    def __init__(self, passes: Iterable[Pass]) -> None:
        self._passes = tuple(passes)

    def __bool__(self) -> bool:
        return bool(self._passes)

    @classmethod
    def parse(cls, text: str) -> Self:
        """Raises ValueError, without repeating the setting, if any entry is unclear."""
        passes = []
        for entry in filter(None, (part.strip() for part in text.split(","))):
            read = _ENTRY.fullmatch(entry)
            scopes = frozenset(read[3].split("+")) if read else frozenset()
            try:
                if read is None or not scopes <= SCOPES:
                    raise ValueError
                expires = date.fromisoformat(read[2])
            except ValueError:
                raise ValueError("PAISAPILOT_ACCESS has an entry that can't be read") from None
            passes.append(Pass(read[1], expires, scopes, read[4]))
        if len({p.name for p in passes}) != len(passes):
            raise ValueError("PAISAPILOT_ACCESS uses a name twice") from None
        return cls(passes)

    def check(self, header: str, today: date) -> Pass | None:
        """Compares with every entry, so the time taken says nothing about which one is close."""
        scheme, _, code = header.partition(" ")
        given = _digest(code)
        found = None
        for known in self._passes:
            if hmac.compare_digest(known.digest, given):
                found = known
        if scheme.lower() != "bearer" or found is None or today > found.expires:
            return None
        return found
