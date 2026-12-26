"""Commands for the gateway's owner. Run them on your own computer.

    python -m paisapilot_gateway.admin new-code phone --days 14
    python -m paisapilot_gateway.admin prepare-budget
    python -m paisapilot_gateway.admin prepare-trials
    python -m paisapilot_gateway.admin show-budget

The last three use the store named in PAISAPILOT_QUOTA.
"""

import argparse
import os
import re
import sqlite3
import sys
from collections.abc import Sequence
from datetime import datetime, timedelta

import psycopg

from .access import entry_for, new_code
from .quota import INDIA, NotPrepared, store_from

MAX_DAYS = 90


def _name(text: str) -> str:
    if not re.fullmatch(r"[a-z0-9-]{1,20}", text):
        raise argparse.ArgumentTypeError("use 1 to 20 lowercase letters, digits or hyphens")
    return text


def _days(text: str) -> int:
    if not text.isdecimal() or not 0 < int(text) <= MAX_DAYS:
        raise argparse.ArgumentTypeError(f"use 1 to {MAX_DAYS}")
    return int(text)


def _new_code(name: str, days: int, extra: set[str]) -> int:
    code = new_code()
    expires = datetime.now(INDIA).date() + timedelta(days=days)
    entry = entry_for(name, code, expires, {"text"} | extra)
    print(f"Access code, shown only now. Enter it in the app and don't share it:\n\n  {code}\n")
    print(
        f"Add this to PAISAPILOT_ACCESS on the gateway, after a comma if it has others:\n\n{entry}"
    )
    return 0


def _budget(command: str) -> int:
    store = store_from(os.environ.get("PAISAPILOT_QUOTA", "").strip())
    if store is None:
        print("PAISAPILOT_QUOTA is not set.")
        return 1
    try:
        if command != "show-budget":
            made = store.create() if command == "prepare-budget" else store.create_trials()
            print(
                "Prepared. It counts from here." if made else "It was already prepared. No change."
            )
        else:
            for (scope, period), amount in sorted(store.read().items()):
                print(f"{scope} {period}: {amount}{' paise' if scope == 'budget' else ''}")
    except (NotPrepared, OSError, sqlite3.Error, psycopg.Error) as error:
        # Never the message, which could name the database's address.
        print(f"The store can't be used ({type(error).__name__}).")
        return 1
    return 0


def main(arguments: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m paisapilot_gateway.admin")
    commands = parser.add_subparsers(dest="command", required=True)
    code = commands.add_parser("new-code", help="make an access code for one person or device")
    code.add_argument("name", type=_name)
    code.add_argument("--days", type=_days, required=True, help=f"1 to {MAX_DAYS}")
    code.add_argument("--voice", action="store_true", help="also allow the voice samples")
    code.add_argument("--capture", action="store_true", help="also allow screenshots and recaps")
    commands.add_parser("prepare-budget", help="start counting. Keeps what was already spent")
    commands.add_parser("prepare-trials", help="allow counting free trials. Needs a budget first")
    commands.add_parser("show-budget", help="print the counters")
    chosen = parser.parse_args(arguments)
    if chosen.command == "new-code":
        extra = {scope for scope in ("voice", "capture") if getattr(chosen, scope)}
        return _new_code(chosen.name, chosen.days, extra)
    return _budget(chosen.command)


if __name__ == "__main__":
    sys.exit(main())
