"""How often one address may use the costly routes. Lives in memory only.

Addresses are kept as hashes with a salt made at each start, so neither the store nor a copy of
this process's settings could say who called. A restart forgets them all.
"""

import hashlib
import hmac
import secrets
from collections.abc import Callable, Mapping
from datetime import UTC, datetime, timedelta

PER_HOUR = {"extract": 10, "dictate": 20}
_HOUR = timedelta(hours=1)


class IpLimit:
    def __init__(
        self,
        per_hour: Mapping[str, int] = PER_HOUR,
        clock: Callable[[], datetime] = lambda: datetime.now(UTC),
    ) -> None:
        self._per_hour = per_hour
        self._clock = clock
        self._salt = secrets.token_bytes(32)
        self._times: dict[bytes, list[datetime]] = {}

    @property
    def size(self) -> int:
        return len(self._times)

    def allow(self, operation: str, address: str) -> bool:
        """Counts one attempt, unless this address has had its share in the last hour."""
        most = self._per_hour.get(operation)
        if most is None:
            return True
        now = self._clock()
        self._times = {
            key: recent
            for key, times in self._times.items()
            if (recent := [at for at in times if now - at < _HOUR])
        }
        key = hmac.digest(self._salt, f"{operation} {address}".encode(), hashlib.sha256)
        times = self._times.setdefault(key, [])
        if len(times) >= most:
            return False
        times.append(now)
        return True
