#!/usr/bin/env python3
"""Checks what an APK declares before anybody installs it: package, version, permissions,
components and signer. Reads the file only. Nothing is installed and no device is used.

The manifest inside an APK is the merged one, with everything its dependencies add.

  check_apk.py APK --package ID --version 0.6.0+17 --same-as OLD.apk --unsigned
  check_apk.py APK --package ID --version 0.6.0+17 --same-as OLD.apk --signer SHA256
  check_apk.py APK --package ID.devicetest --qa

Needs ANDROID_HOME, or BUILD_TOOLS for the folder that has aapt2 and apksigner.
"""

import argparse
import glob
import os
import re
import subprocess
import sys
import zipfile

ANDROID = "http://schemas.android.com/apk/res/android:"
# Anything that could read, send or be told about text messages.
MESSAGES = re.compile(r"SMS|MMS|WAP_PUSH|CELL_BROADCAST")
COMPONENTS = ("activity", "activity-alias", "service", "receiver", "provider")


def tools() -> str:
    folder = os.environ.get("BUILD_TOOLS")
    if folder:
        return folder
    found = sorted(glob.glob(os.path.join(os.environ["ANDROID_HOME"], "build-tools", "*", "aapt2")))
    if not found:
        sys.exit("No aapt2 under ANDROID_HOME/build-tools.")
    return os.path.dirname(found[-1])


def run(*command: str, check: bool = True) -> subprocess.CompletedProcess:
    done = subprocess.run(command, capture_output=True, text=True)
    if check and done.returncode != 0:
        sys.exit(f"{' '.join(command)} failed:\n{done.stdout}{done.stderr}")
    return done


class Apk:
    def __init__(self, path: str):
        self.path = path
        aapt2 = os.path.join(tools(), "aapt2")
        badging = run(aapt2, "dump", "badging", path).stdout
        first = re.search(
            r"^package: name='([^']*)' versionCode='([^']*)' versionName='([^']*)'", badging, re.M
        )
        if not first:
            sys.exit(f"{path}: no package line.")
        self.package, self.code, self.name = first.groups()
        self.permissions = set(re.findall(r"^uses-permission(?:-sdk-\d+)?: name='([^']*)'", badging, re.M))
        self.debuggable = "application-debuggable" in badging
        self.test_only = "testOnly='-1'" in badging
        self.min_sdk = int(re.search(r"^(?:sdkVersion|minSdkVersion):'(\d+)'", badging, re.M)[1])
        self.target_sdk = int(re.search(r"^targetSdkVersion:'(\d+)'", badging, re.M)[1])
        abis = re.search(r"^native-code: (.*)$", badging, re.M)
        self.abis = set(re.findall(r"'([^']*)'", abis[1])) if abis else set()

        # Elements with their names, in the order of the file: ("service", ".capture.AlertListener").
        tree = run(aapt2, "dump", "xmltree", "--file", "AndroidManifest.xml", path).stdout
        self.components: set[tuple[str, str]] = set()
        self.actions: set[str] = set()
        self.declared: set[str] = set()
        element = None
        for line in tree.splitlines():
            found = re.match(r"\s*E: (\S+)", line)
            if found:
                element = found[1]
                continue
            named = re.match(r"\s*A: " + re.escape(ANDROID) + r'name\(0x01010003\)="([^"]*)"', line)
            if not named or element is None:
                continue
            if element in COMPONENTS:
                self.components.add((element, named[1]))
            elif element == "action":
                self.actions.add(named[1])
            elif element == "permission":
                self.declared.add(named[1])
            element = None

    def signer(self) -> str | None:
        """The SHA-256 of the one certificate that signed it, or None if nothing valid did."""
        done = run(os.path.join(tools(), "apksigner"), "verify", "--print-certs", self.path, check=False)
        found = re.findall(r"certificate SHA-256 digest: ([0-9a-f]{64})", done.stdout)
        if done.returncode != 0:
            return None
        if len(found) != 1:
            sys.exit(f"{self.path}: expected one signer, found {len(found)}.")
        return found[0]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("apk")
    parser.add_argument("--package", required=True)
    parser.add_argument("--version", help="as in pubspec.yaml, such as 0.6.0+17")
    parser.add_argument("--same-as", help="a released APK that this one has to declare the same as")
    parser.add_argument("--qa", action="store_true", help="the separate test app")
    parser.add_argument("--unsigned", action="store_true")
    parser.add_argument("--signer", help="SHA-256 of the only certificate allowed to have signed it")
    args = parser.parse_args()

    apk = Apk(args.apk)
    wrong: list[str] = []

    def need(ok: bool, what: str) -> None:
        if not ok:
            wrong.append(what)

    print(f"{os.path.basename(args.apk)}: {apk.package} {apk.name}+{apk.code}")
    print(f"  Android {apk.min_sdk} or later, made for {apk.target_sdk}, {', '.join(sorted(apk.abis)) or 'no native code'}")
    print("  permissions: " + (", ".join(sorted(apk.permissions)) or "none"))

    need(apk.package == args.package, f"the package is {apk.package}, not {args.package}")
    if args.version:
        need(f"{apk.name}+{apk.code}" == args.version, f"the version is {apk.name}+{apk.code}, not {args.version}")
    for name in sorted(apk.permissions | apk.actions | apk.declared | {n for _, n in apk.components}):
        need(not MESSAGES.search(name), f"{name} has to do with text messages")
    need(not apk.test_only, "it is marked testOnly")

    if args.qa:
        own = f"{apk.package}.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
        extra = apk.permissions - {"android.permission.INTERNET", own}
        need(apk.package.endswith(".devicetest"), "the test app must have its own package")
        need(not extra, f"the test app asks for {sorted(extra)}")
        for action in sorted(apk.actions):
            need("NotificationListener" not in action, f"the test app can be given alerts: {action}")
            need(not action.startswith("android.intent.action.SEND"), f"the test app takes shares: {action}")
        need(
            not any("AlertListener" in name for _, name in apk.components),
            "the test app has the alert listener",
        )
    else:
        need(not apk.debuggable, "a release must not be debuggable")

    if args.same_as:
        old = Apk(args.same_as)
        print(f"  compared with {os.path.basename(args.same_as)}: {old.package} {old.name}+{old.code}")
        need(old.package == apk.package, f"{old.package} is another app")
        need(int(apk.code) > int(old.code), f"version code {apk.code} doesn't come after {old.code}")
        need(apk.min_sdk <= old.min_sdk, f"needs Android {apk.min_sdk}, and that one {old.min_sdk}")
        need(apk.target_sdk >= old.target_sdk, f"made for {apk.target_sdk}, and that one {old.target_sdk}")
        need(old.abis <= apk.abis, f"no longer has {sorted(old.abis - apk.abis)}")
        for what, now, before in [
            ("permissions", apk.permissions, old.permissions),
            ("declared permissions", apk.declared, old.declared),
            ("components", apk.components, old.components),
            ("actions", apk.actions, old.actions),
        ]:
            added, gone = sorted(now - before), sorted(before - now)
            need(not added, f"new {what}: {added}")
            need(not gone, f"{what} that are gone: {gone}")
            if not added and not gone:
                print(f"  same {what} ({len(now)})")

    if args.unsigned or args.signer:
        signer = apk.signer()
        with zipfile.ZipFile(args.apk) as files:
            v1 = [n for n in files.namelist() if re.fullmatch(r"META-INF/[^/]+\.(RSA|DSA|EC)", n)]
        if args.unsigned:
            need(signer is None and not v1, f"it is signed, by {signer or v1}")
            print("  unsigned" if signer is None and not v1 else "  signed")
        else:
            need(signer == args.signer, f"signed by {signer}, not {args.signer}")
            print(f"  signed by {signer}")

    if wrong:
        for what in wrong:
            print(f"WRONG: {what}", file=sys.stderr)
        sys.exit(1)
    print("  ok")


if __name__ == "__main__":
    main()
