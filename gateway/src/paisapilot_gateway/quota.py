"""The spending cap. It is charged before each call to Sarvam, and is the only thing stored.

The store holds counters: paise reserved in total and by day, and how often each code was used.
The gateway never creates it. A person prepares it once with `admin prepare-budget`, so a store
that is missing, wiped, expired or unreachable means no billed calls, not a new budget.
"""

import asyncio
import logging
import os
import sqlite3
from collections.abc import Callable
from contextlib import closing
from dataclasses import dataclass
from datetime import UTC, date, datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Protocol

import psycopg

from .sarvam import ClassifierError

INDIA = timezone(timedelta(hours=5, minutes=30))

# Reserved for each call and never handed back. Each is above the listed price of the longest
# possible request and answer, which a test works out.
COST_PAISE = {"classify": 5, "strategy": 100, "transcribe": 25, "speak": 150}

# A mistyped budget can't go above ₹100.
MAX_TOTAL_PAISE = 10_000

_log = logging.getLogger("paisapilot.gateway")


@dataclass(frozen=True)
class Limits:
    total_paise: int = 2000
    daily_paise: int = 500
    calls_per_day: int = 40
    calls_per_minute: int = 6

    @classmethod
    def checked(cls, total_paise: int, daily_paise: int) -> "Limits":
        if not 0 < total_paise <= MAX_TOTAL_PAISE:
            raise ValueError(f"PAISAPILOT_TOTAL_PAISE must be 1 to {MAX_TOTAL_PAISE}")
        if not 0 < daily_paise <= total_paise:
            raise ValueError("PAISAPILOT_DAILY_PAISE must be 1 to the total")
        return cls(total_paise, daily_paise)


@dataclass(frozen=True)
class Charge:
    scope: str
    period: str
    amount: int
    cap: int


class CapReached(Exception):
    def __init__(self, scope: str) -> None:
        super().__init__(scope)
        self.scope = scope


class NotPrepared(Exception):
    """The store has no total, so there is no telling what was spent."""


class Store(Protocol):
    def create(self) -> bool: ...
    def read(self) -> dict[tuple[str, str], int]: ...
    def take(self, charges: list[Charge], today: str) -> None: ...


_CREATE = """
CREATE TABLE IF NOT EXISTS gateway_usage (
    scope TEXT NOT NULL,
    period TEXT NOT NULL,
    amount BIGINT NOT NULL,
    PRIMARY KEY (scope, period)
)"""
_START = (
    "INSERT INTO gateway_usage (scope, period, amount) VALUES ('budget', 'total', 0) "
    "ON CONFLICT (scope, period) DO NOTHING"
)
_READ = "SELECT scope, period, amount FROM gateway_usage"

type Run = Callable[..., Any]


def _take(run: Run, charges: list[Charge], today: str) -> None:
    """All of the charges or none. The caller holds a transaction and undoes it on an exception.

    The total comes first. Changing its row makes every other call wait for this one.
    """
    total, *others = charges
    if not run(
        "UPDATE gateway_usage SET amount = amount + ? "
        "WHERE scope = ? AND period = ? AND amount + ? <= ?",
        (total.amount, total.scope, total.period, total.amount, total.cap),
    ).rowcount:
        known = run(
            "SELECT amount FROM gateway_usage WHERE scope = ? AND period = ?",
            (total.scope, total.period),
        ).fetchone()
        raise CapReached(total.scope) if known else NotPrepared
    for charge in others:
        if charge.amount > charge.cap:
            raise CapReached(charge.scope)
        if not run(
            "INSERT INTO gateway_usage (scope, period, amount) VALUES (?, ?, ?) "
            "ON CONFLICT (scope, period) DO UPDATE "
            "SET amount = gateway_usage.amount + excluded.amount "
            "WHERE gateway_usage.amount + excluded.amount <= ?",
            (charge.scope, charge.period, charge.amount, charge.cap),
        ).rowcount:
            raise CapReached(charge.scope)
    # Yesterday's stay, in case another call or gateway is still on that side of midnight.
    yesterday = (date.fromisoformat(today) - timedelta(days=1)).isoformat()
    run(
        "DELETE FROM gateway_usage WHERE period <> 'total' AND substr(period, 1, 10) < ?",
        (yesterday,),
    )


def _counters(rows: list[tuple[str, str, int]]) -> dict[tuple[str, str], int]:
    counters = {(scope, period): amount for scope, period, amount in rows}
    if ("budget", "total") not in counters:
        raise NotPrepared
    return counters


class SqliteStore:
    """A file on a disk that survives restarts, such as your own computer's."""

    def __init__(self, path: str | Path) -> None:
        self.path = Path(path)

    def _open(self, mode: str):
        # "rw" fails if the file isn't there, where the default would make an empty one.
        return closing(
            sqlite3.connect(
                f"{self.path.resolve().as_uri()}?mode={mode}",
                uri=True,
                timeout=5,
                isolation_level=None,
            )
        )

    def create(self) -> bool:
        with self._open("rwc") as connection:
            connection.execute(_CREATE)
            return connection.execute(_START).rowcount > 0

    def read(self) -> dict[tuple[str, str], int]:
        with self._open("ro") as connection:
            return _counters(connection.execute(_READ).fetchall())

    def take(self, charges: list[Charge], today: str) -> None:
        with self._open("rw") as connection:
            connection.execute("BEGIN IMMEDIATE")
            # Closing without this commit undoes everything.
            _take(connection.execute, charges, today)
            connection.execute("COMMIT")


class PostgresStore:
    def __init__(self, url: str) -> None:
        self.url = url

    def _open(self) -> psycopg.Connection:
        return psycopg.connect(
            self.url,
            connect_timeout=5,
            # A dropped connection must not hold a thread for as long as TCP would wait.
            tcp_user_timeout=10_000,
            keepalives_idle=5,
            keepalives_interval=5,
            keepalives_count=2,
            options="-c statement_timeout=5000 -c lock_timeout=5000",
        )

    def create(self) -> bool:
        with self._open() as connection:
            connection.execute(_CREATE)
            return connection.execute(_START).rowcount > 0

    def read(self) -> dict[tuple[str, str], int]:
        with self._open() as connection:
            return _counters(connection.execute(_READ).fetchall())

    def take(self, charges: list[Charge], today: str) -> None:
        with self._open() as connection:

            def run(sql: str, values: tuple) -> psycopg.Cursor:
                return connection.execute(sql.replace("?", "%s"), values)

            _take(run, charges, today)


def store_from(address: str) -> Store | None:
    """Reads PAISAPILOT_QUOTA. Never repeats it, because it can hold a password."""
    if not address:
        return None
    if address.startswith(("postgresql://", "postgres://")):
        return PostgresStore(address)
    if address.startswith("sqlite:"):
        if os.environ.get("RENDER"):
            raise ValueError(
                "PAISAPILOT_QUOTA must be a Postgres address on Render, which wipes its disk"
            )
        return SqliteStore(address.removeprefix("sqlite:"))
    raise ValueError("PAISAPILOT_QUOTA must start with sqlite: or postgresql://")


class Quota:
    def __init__(
        self,
        store: Store,
        limits: Limits,
        clock: Callable[[], datetime] = lambda: datetime.now(UTC),
        timeout: float = 12,
    ) -> None:
        self._store = store
        self._limits = limits
        self._clock = clock
        self._timeout = timeout

    async def reserve(self, operation: str, who: str) -> None:
        """Pays for one call in advance, or raises. Only a caller who got past this may go on."""
        now = self._clock().astimezone(INDIA)
        today = now.date().isoformat()
        cost, limits = COST_PAISE[operation], self._limits
        await self._use(
            self._store.take,
            [
                Charge("budget", "total", cost, limits.total_paise),
                Charge("budget", today, cost, limits.daily_paise),
                Charge(f"calls:{who}", today, 1, limits.calls_per_day),
                Charge(f"calls:{who}", now.strftime("%Y-%m-%dT%H:%M"), 1, limits.calls_per_minute),
            ],
            today,
        )

    async def check(self) -> None:
        """Raises unless there is room for at least the cheapest call. Changes nothing."""
        today = self._clock().astimezone(INDIA).date().isoformat()
        used = await self._use(self._store.read)
        room = min(
            self._limits.total_paise - used[("budget", "total")],
            self._limits.daily_paise - used.get(("budget", today), 0),
        )
        if room < min(COST_PAISE.values()):
            raise ClassifierError("budget_reached")

    async def _use(self, work: Callable[..., Any], *values: Any) -> Any:
        try:
            # If this gives up while the store is still working, the charge may stand. The call
            # isn't made, so the mistake is on the safe side.
            async with asyncio.timeout(self._timeout):
                return await asyncio.to_thread(work, *values)
        except CapReached as reached:
            code = "budget_reached" if reached.scope == "budget" else "rate_limited"
            raise ClassifierError(code) from None
        except (NotPrepared, OSError, TimeoutError, sqlite3.Error, psycopg.Error) as error:
            # The message could name the database's address, so only the kind is logged.
            _log.error("quota store failed: %s", type(error).__name__)
            raise ClassifierError("quota_unavailable") from None
