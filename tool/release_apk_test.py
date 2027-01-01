#!/usr/bin/env python3
"""Tries a release APK on an emulator the way a person would: by tapping through it.

  release_apk_test.py --new NEW.apk [--old OLD.apk] [--shots FOLDER]

Without --old: installs NEW on its own, goes through setup offline, adds one made-up expense,
stops the app and opens it again. The expense has to be there.

With --old: does all of that in OLD, then installs NEW over it without removing anything. Android
accepts that only if both are signed with the same key. NEW has to say once what is new, and the
expense has to be there before and after another stop.

Runs only on an emulator that doesn't have PaisaPilot, and removes what it installed. It reads
the screen the way a screen reader does, so it needs nothing built into the app. Needs adb on
PATH, or ANDROID_HOME.
"""

import argparse
import html
import os
import re
import subprocess
import sys
import time

APP = "io.github.priyanshuiron.paisapilot"
SHOP = "FernQA"
AMOUNT = "45"


def find_adb() -> str:
    home = os.environ.get("ANDROID_HOME")
    path = os.path.join(home, "platform-tools", "adb") if home else ""
    return path if os.path.exists(path) else "adb"


ADB = find_adb()
DEVICE = ""
SHOTS = ""


def adb(*args: str, check: bool = True, binary: bool = False):
    done = subprocess.run([ADB, "-s", DEVICE, *args], capture_output=True)
    if check and done.returncode != 0:
        fail(f"adb {' '.join(args)}: {done.stdout.decode(errors='replace')}{done.stderr.decode(errors='replace')}")
    return done.stdout if binary else done.stdout.decode(errors="replace").replace("\r", "")


def shot(name: str) -> None:
    if SHOTS:
        with open(os.path.join(SHOTS, f"emulator-{name}.png"), "wb") as file:
            file.write(adb("exec-out", "screencap", "-p", check=False, binary=True))


def fail(why: str) -> None:
    print(f"FAILED: {why}", file=sys.stderr)
    try:
        print("On the screen: " + " | ".join(label for label, _, _ in screen()), file=sys.stderr)
        shot("failed")
    except Exception as error:  # The reason above matters more than this one.
        print(f"(and the screen couldn't be read: {error})", file=sys.stderr)
    sys.exit(1)


NODE = re.compile(r"<node [^>]*>")


def screen() -> list[tuple[str, str, tuple[int, int]]]:
    """What is on the screen: each thing's words, its kind, and the middle of it."""
    dump = subprocess.run(
        [ADB, "-s", DEVICE, "exec-out", "uiautomator", "dump", "/dev/tty"], capture_output=True
    ).stdout.decode(errors="replace")
    found = []
    for node in NODE.findall(dump):
        def value(name: str) -> str:
            got = re.search(f' {name}="([^"]*)"', node)
            return html.unescape(got[1]) if got else ""

        box = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
        words = " ".join(part for part in (value("text"), value("content-desc"), value("hint")) if part)
        if box and (words or value("class").endswith("EditText")):
            left, top, right, bottom = map(int, box.groups())
            found.append((words, value("class"), ((left + right) // 2, (top + bottom) // 2)))
    return found


def look(words: str, seconds: float = 30):
    """Waits for something that says [words], and gives back where it is."""
    until = time.time() + seconds
    while True:
        things = screen()
        exact = [t for t in things if t[0].strip() == words]
        partly = [t for t in things if words in t[0]]
        for candidates in (exact, partly):
            if candidates:
                # The shortest is the thing itself, and not a page that contains it.
                return min(candidates, key=lambda t: len(t[0]))
        if time.time() > until:
            fail(f"“{words}” never came")
        time.sleep(1)


def gone(words: str, seconds: float = 15) -> None:
    until = time.time() + seconds
    while any(words in label for label, _, _ in screen()):
        if time.time() > until:
            fail(f"“{words}” is still there")
        time.sleep(1)


def tap(words: str, seconds: float = 30) -> None:
    _, _, (x, y) = look(words, seconds)
    adb("shell", "input", "tap", str(x), str(y))
    time.sleep(1.5)


def fields() -> list[tuple[int, int]]:
    return [middle for _, kind, middle in screen() if kind.endswith("EditText")]


def write(field: int, text: str) -> None:
    until = time.time() + 20
    while len(fields()) <= field:
        if time.time() > until:
            fail(f"field {field + 1} never came")
        time.sleep(1)
    x, y = fields()[field]
    adb("shell", "input", "tap", str(x), str(y))
    time.sleep(1)
    adb("shell", "input", "text", text)
    time.sleep(1)


def hide_keyboard() -> None:
    if "mInputShown=true" in adb("shell", "dumpsys", "input_method"):
        adb("shell", "input", "keyevent", "4")
        time.sleep(1)


def package() -> dict[str, str]:
    text = adb("shell", "dumpsys", "package", APP)
    return {
        key: (re.search(rf"^\s*{key}=(\S+)", text, re.M) or ["", ""])[1]
        for key in ("versionCode", "versionName", "firstInstallTime", "lastUpdateTime")
    }


def start() -> None:
    adb("shell", "am", "start", "-W", "-n", f"{APP}/.MainActivity")
    time.sleep(3)


def stop() -> None:
    adb("shell", "am", "force-stop", APP)
    time.sleep(1)


def alive() -> None:
    if not adb("shell", "pidof", APP, check=False).strip():
        fail("the app isn't running")
    crashes = adb("logcat", "-d", "-b", "crash")
    if APP in crashes:
        print(crashes[-4000:], file=sys.stderr)
        fail("the app crashed")


def has_expense(name: str) -> None:
    tap("Transactions")
    look(SHOP)
    look(f"₹{AMOUNT}")
    shot(name)


def install(path: str, over: bool = False) -> None:
    out = adb("install", *(["-r"] if over else []), path)
    if "Success" not in out:
        fail(f"installing {path}: {out}")


def main() -> None:
    global DEVICE, SHOTS
    parser = argparse.ArgumentParser()
    parser.add_argument("--new", required=True)
    parser.add_argument("--old")
    parser.add_argument("--shots", default="")
    args = parser.parse_args()
    SHOTS = args.shots

    listed = subprocess.run([ADB, "devices"], capture_output=True, text=True).stdout
    emulators = re.findall(r"^(emulator-\d+)\s+device$", listed, re.M)
    DEVICE = os.environ.get("ANDROID_SERIAL") or (emulators[0] if emulators else "")
    if not DEVICE.startswith("emulator-"):
        sys.exit("No emulator. This never runs on a phone.")
    if adb("shell", "pm", "list", "packages", "-u", APP).strip():
        sys.exit("PaisaPilot is on this emulator already. Use a clean one.")

    try:
        adb("logcat", "-c", check=False)
        first = args.old or args.new
        install(first)
        was = package()
        print(f"installed {os.path.basename(first)}: {was['versionName']} ({was['versionCode']})")

        start()
        for step in ("Get started", "Use manual entry", "Continue", "Skip for now"):
            tap(step)
        tap("Add expense")
        write(0, AMOUNT)
        write(1, SHOP)
        hide_keyboard()
        tap("Save expense")
        gone("Save expense")
        has_expense("1-added")
        alive()

        stop()
        start()
        has_expense("2-after-a-stop")
        alive()
        print("one made-up expense was added, and was there after a stop")

        if args.old:
            stop()
            install(args.new, over=True)
            now = package()
            print(f"updated to {os.path.basename(args.new)}: {now['versionName']} ({now['versionCode']})")
            if now["firstInstallTime"] != was["firstInstallTime"]:
                fail("the app was installed afresh, not updated")
            if int(now["versionCode"]) <= int(was["versionCode"]):
                fail(f"version code {now['versionCode']} after {was['versionCode']}")
            on_device = adb("shell", "pm", "path", APP).strip().removeprefix("package:")
            print("the file on the emulator: " + adb("shell", "sha256sum", on_device).split()[0])

            start()
            look(f"New in v{now['versionName']}")
            shot("3-whats-new")
            tap("Got it")
            gone("New in v")
            has_expense("4-after-the-update")
            alive()

            stop()
            start()
            look("Add expense")
            if any("New in v" in label for label, _, _ in screen()):
                fail("What's new came a second time")
            has_expense("5-after-another-stop")
            alive()
            print("the update kept the expense, and said once what is new")
    finally:
        adb("uninstall", APP, check=False)
    print("Passed.")


if __name__ == "__main__":
    main()
