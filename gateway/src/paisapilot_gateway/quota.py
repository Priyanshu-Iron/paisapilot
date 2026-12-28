"""The spending cap. It is charged before each call to Sarvam, and is the only thing stored.

The store holds counters: paise reserved in total and by day, how much of that went on the open
samples, how often each code was used, and how many calls each free trial has made. The gateway
never creates it. A person prepares it once with `admin prepare-budget` and `admin
prepare-trials`, so a store that is missing, wiped, expired or unreachable means no billed calls
and no new trials, not a new budget.
"""

import asyncio
import logging
import os
import sqlite3
from collections.abc import Callable, Iterator
from contextlib import AbstractContextManager, closing, contextmanager
from dataclasses import dataclass
from datetime import UTC, date, datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Protocol

import psycopg

from .errors import ClassifierError

INDIA = timezone(timedelta(hours=5, minutes=30))

# Reserved for each call and never handed back. Each is above the listed price of the longest
# possible request and answer, which a test works out.
COST_PAISE = {
    "classify": 5,
    "strategy": 100,
    "insights": 100,
    "coach": 100,
    "transcribe": 25,
    "speak": 150,
    # For each page.
    "extract": 120,
    "dictate": 30,
    "tts": 120,
    "decide": 12,
}

# A mistyped budget can't go above ₹300.
MAX_TOTAL_PAISE = 30_000

# The part of it that people without a code may use up, on the made-up samples only.
SAMPLE_TOTAL_PAISE = 10_000
SAMPLE_DAILY_PAISE = 3_000

# What one free trial gets, for good. A call counts once it is paid for, answered or not.
TRIAL_CALLS = 10
TRIAL_DAYS = 30
MAX_TRIALS = 200

_log = logging.getLogger("paisapilot.gateway")


@dataclass(frozen=True)
class Limits:
    total_paise: int = 2000
    daily_paise: int = 500
    calls_per_day: int = 40
    calls_per_minute: int = 6
    # How many free trials may ever be given out. None are unless the owner turns them on.
    trials: int = 0
    trials_per_day: int = 10
    trials_per_minute: int = 3
    # Nothing, unless the owner opens the samples to everyone.
    sample_total_paise: int = 0
    sample_daily_paise: int = 0

    @classmethod
    def checked(
        cls, total_paise: int, daily_paise: int, trials: int = 0, samples: bool = False
    ) -> "Limits":
        if not 0 < total_paise <= MAX_TOTAL_PAISE:
            raise ValueError(f"PAISAPILOT_TOTAL_PAISE must be 1 to {MAX_TOTAL_PAISE}")
        if not 0 < daily_paise <= total_paise:
            raise ValueError("PAISAPILOT_DAILY_PAISE must be 1 to the total")
        if not 0 <= trials <= MAX_TRIALS:
            raise ValueError(f"PAISAPILOT_TRIALS must be 1 to {MAX_TRIALS}")
        opened = (SAMPLE_TOTAL_PAISE, SAMPLE_DAILY_PAISE) if samples else (0, 0)
        return cls(
            total_paise,
            daily_paise,
            trials=trials,
            sample_total_paise=opened[0],
            sample_daily_paise=opened[1],
        )


@dataclass(frozen=True)
class Charge:
    scope: str
    period: str
    amount: int
    cap: int


class CapReached(Exception):
    def __init__(self, charge: Charge) -> None:
        super().__init__(charge.scope)
        self.charge = charge


class NotPrepared(Exception):
    """The store has no total, so there is no telling what was spent."""


class TrialOver(Exception):
    """A trial that can't be used again. [code] says why."""

    def __init__(self, code: str) -> None:
        super().__init__(code)
        self.code = code


class Store(Protocol):
    def create(self) -> bool: ...
    def create_trials(self) -> bool: ...
    def read(self) -> dict[tuple[str, str], int]: ...
    def take(self, charges: list[Charge], today: str, trial: str | None = None) -> int | None: ...
    def issue(self, charges: list[Charge], today: str, trial: str, expires: str) -> None: ...
    def trial_uses(self, trial: str) -> tuple[int, str] | None: ...


_CREATE = """
CREATE TABLE IF NOT EXISTS gateway_usage (
    scope TEXT NOT NULL,
    period TEXT NOT NULL,
    amount BIGINT NOT NULL,
    PRIMARY KEY (scope, period)
)"""
_CREATE_TRIALS = """
CREATE TABLE IF NOT EXISTS gateway_trials (
    digest TEXT NOT NULL PRIMARY KEY,
    expires TEXT NOT NULL,
    used BIGINT NOT NULL
)"""
_START = (
    "INSERT INTO gateway_usage (scope, period, amount) VALUES ('budget', 'total', 0) "
    "ON CONFLICT (scope, period) DO NOTHING"
)
# Trials that were already given out still count, even if only their total was lost.
_START_TRIALS = (
    "INSERT INTO gateway_usage (scope, period, amount) "
    "SELECT 'trials', 'total', COUNT(*) FROM gateway_trials WHERE true "
    "ON CONFLICT (scope, period) DO NOTHING"
)
_READ = "SELECT scope, period, amount FROM gateway_usage"
_USES = "SELECT used, expires FROM gateway_trials WHERE digest = ?"

type Run = Callable[..., Any]


def _charge(run: Run, charge: Charge) -> None:
    """Adds to one counter, or raises. A total has to be there already."""
    key = (charge.scope, charge.period)
    if charge.period == "total":
        if run(
            "UPDATE gateway_usage SET amount = amount + ? "
            "WHERE scope = ? AND period = ? AND amount + ? <= ?",
            (charge.amount, *key, charge.amount, charge.cap),
        ).rowcount:
            return
        known = run(
            "SELECT amount FROM gateway_usage WHERE scope = ? AND period = ?", key
        ).fetchone()
        raise CapReached(charge) if known else NotPrepared
    if (
        charge.amount > charge.cap
        or not run(
            "INSERT INTO gateway_usage (scope, period, amount) VALUES (?, ?, ?) "
            "ON CONFLICT (scope, period) DO UPDATE "
            "SET amount = gateway_usage.amount + excluded.amount "
            "WHERE gateway_usage.amount + excluded.amount <= ?",
            (*key, charge.amount, charge.cap),
        ).rowcount
    ):
        raise CapReached(charge)


def _take(run: Run, charges: list[Charge], today: str) -> None:
    """All of the charges or none. The caller holds a transaction and undoes it on an exception.

    The budget's total comes first. Changing its row makes every other call wait for this one.
    """
    for charge in charges:
        _charge(run, charge)
    # Yesterday's stay, in case another call or gateway is still on that side of midnight.
    yesterday = (date.fromisoformat(today) - timedelta(days=1)).isoformat()
    run(
        "DELETE FROM gateway_usage "
        "WHERE period NOT IN ('total', 'ever') AND substr(period, 1, 10) < ?",
        (yesterday,),
    )


def _uses_left(found: tuple[int, str] | None, today: str) -> int:
    if found is None or found[1] < today:
        raise TrialOver("trial_ended")
    if found[0] >= TRIAL_CALLS:
        raise TrialOver("trial_used")
    return TRIAL_CALLS - found[0]


def _counters(rows: list[tuple[str, str, int]]) -> dict[tuple[str, str], int]:
    counters = {(scope, period): amount for scope, period, amount in rows}
    if ("budget", "total") not in counters:
        raise NotPrepared
    return counters


class _SqlStore:
    """What both stores do. Leaving [_transaction] by an exception undoes everything in it."""

    def _transaction(self, mode: str) -> AbstractContextManager[Run]:
        raise NotImplementedError

    def create(self) -> bool:
        with self._transaction("rwc") as run:
            run(_CREATE)
            return run(_START).rowcount > 0

    def create_trials(self) -> bool:
        with self._transaction("rw") as run:
            _counters(run(_READ).fetchall())
            run(_CREATE_TRIALS)
            return run(_START_TRIALS).rowcount > 0

    def read(self) -> dict[tuple[str, str], int]:
        with self._transaction("ro") as run:
            return _counters(run(_READ).fetchall())

    def take(self, charges: list[Charge], today: str, trial: str | None = None) -> int | None:
        """Pays for one call. Returns how many a [trial] has left after it."""
        with self._transaction("rw") as run:
            if trial is None:
                _take(run, charges, today)
                return None
            # First without a lock, so a finished trial hears that rather than about the budget.
            _uses_left(run(_USES, (trial,)).fetchone(), today)
            _take(run, charges, today)
            # Again now that no other call can be in here.
            left = _uses_left(run(_USES, (trial,)).fetchone(), today)
            if not run(
                "UPDATE gateway_trials SET used = used + 1 WHERE digest = ? AND used < ?",
                (trial, TRIAL_CALLS),
            ).rowcount:
                raise TrialOver("trial_used")
            return left - 1

    def issue(self, charges: list[Charge], today: str, trial: str, expires: str) -> None:
        with self._transaction("rw") as run:
            _take(run, charges, today)
            run(
                "INSERT INTO gateway_trials (digest, expires, used) VALUES (?, ?, 0)",
                (trial, expires),
            )

    def trial_uses(self, trial: str) -> tuple[int, str] | None:
        with self._transaction("ro") as run:
            # A wiped store must not look like a trial that has ended.
            if ("trials", "total") not in _counters(run(_READ).fetchall()):
                raise NotPrepared
            return run(_USES, (trial,)).fetchone()


class SqliteStore(_SqlStore):
    """A file on a disk that survives restarts, such as your own computer's."""

    def __init__(self, path: str | Path) -> None:
        self.path = Path(path)

    @contextmanager
    def _transaction(self, mode: str) -> Iterator[Run]:
        # "rw" fails if the file isn't there, where the default would make an empty one.
        with closing(
            sqlite3.connect(
                f"{self.path.resolve().as_uri()}?mode={mode}",
                uri=True,
                timeout=5,
                isolation_level=None,
            )
        ) as connection:
            connection.execute("BEGIN" if mode == "ro" else "BEGIN IMMEDIATE")
            # Closing without this commit undoes everything.
            yield connection.execute
            connection.execute("COMMIT")


class PostgresStore(_SqlStore):
    def __init__(self, url: str) -> None:
        self.url = url

    @contextmanager
    def _transaction(self, mode: str) -> Iterator[Run]:
        with psycopg.connect(
            self.url,
            connect_timeout=5,
            # A dropped connection must not hold a thread for as long as TCP would wait.
            tcp_user_timeout=10_000,
            keepalives_idle=5,
            keepalives_interval=5,
            keepalives_count=2,
            options="-c statement_timeout=5000 -c lock_timeout=5000",
        ) as connection:

            def run(sql: str, values: tuple = ()) -> psycopg.Cursor:
                return connection.execute(sql.replace("?", "%s"), values)

            yield run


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
        self.limits = limits
        self._clock = clock
        self._timeout = timeout

    async def reserve(
        self,
        operation: str,
        who: str,
        trial: str | None = None,
        units: int = 1,
        samples: bool = False,
    ) -> int | None:
        """Pays for one call in advance, or raises. Only a caller who got past this may go on.

        [trial] is the digest of a trial's token. Returns how many calls it has left. [units] is
        the number of pages, for a call that is priced by the page. [samples] is for someone
        without a code, who also has to stay within the samples' own part of the budget.
        """
        now = self._clock().astimezone(INDIA)
        today = now.date().isoformat()
        cost, limits = COST_PAISE[operation] * units, self.limits
        # "ever" starts by itself, unlike "total". If it is lost, the whole budget still holds.
        opened = [
            Charge("samples", "ever", cost, limits.sample_total_paise),
            Charge("samples", today, cost, limits.sample_daily_paise),
        ]
        return await self._use(
            self._store.take,
            [
                Charge("budget", "total", cost, limits.total_paise),
                Charge("budget", today, cost, limits.daily_paise),
                *(opened if samples else []),
                Charge(f"calls:{who}", today, 1, limits.calls_per_day),
                Charge(f"calls:{who}", now.strftime("%Y-%m-%dT%H:%M"), 1, limits.calls_per_minute),
            ],
            today,
            trial,
        )

    async def issue_trial(self, digest: str) -> date:
        """Records a new trial and returns its last day. Refuses while no call could be paid for."""
        now = self._clock().astimezone(INDIA)
        today = now.date().isoformat()
        expires = now.date() + timedelta(days=TRIAL_DAYS)
        limits, cheapest = self.limits, min(COST_PAISE.values())
        await self._use(
            self._store.issue,
            [
                # Charges nothing. It checks for room, and makes other calls wait for this one.
                Charge("budget", "total", 0, limits.total_paise - cheapest),
                Charge("budget", today, 0, limits.daily_paise - cheapest),
                Charge("trials", "total", 1, limits.trials),
                Charge("trials", today, 1, limits.trials_per_day),
                Charge("trials", now.strftime("%Y-%m-%dT%H:%M"), 1, limits.trials_per_minute),
            ],
            today,
            digest,
            expires.isoformat(),
        )
        return expires

    async def trial(self, digest: str) -> tuple[int, date] | None:
        """How many calls a trial has left and its last day, or None if there is no such trial."""
        found = await self._use(self._store.trial_uses, digest)
        return found and (max(0, TRIAL_CALLS - found[0]), date.fromisoformat(found[1]))

    async def check(self) -> None:
        """Raises unless there is room for at least the cheapest call. Changes nothing."""
        today = self._clock().astimezone(INDIA).date().isoformat()
        used = await self._use(self._store.read)
        room = min(
            self.limits.total_paise - used[("budget", "total")],
            self.limits.daily_paise - used.get(("budget", today), 0),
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
            match reached.charge:
                case Charge(scope="budget"):
                    code = "budget_reached"
                case Charge(scope="trials", period="total"):
                    code = "trials_gone"
                case Charge(scope="samples"):
                    code = "samples_used"
                case _:
                    code = "rate_limited"
            raise ClassifierError(code) from None
        except TrialOver as over:
            raise ClassifierError(over.code) from None
        except (NotPrepared, OSError, TimeoutError, sqlite3.Error, psycopg.Error) as error:
            # The message could name the database's address, so only the kind is logged.
            _log.error("quota store failed: %s", type(error).__name__)
            raise ClassifierError("quota_unavailable") from None
